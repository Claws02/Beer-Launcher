function R = cooler_canner_model_v1(P)
%COOLER_CANNER_MODEL_V1  Analytical + numerical dynamic model of the launcher.
%
%   R = COOLER_CANNER_MODEL_V1(P) takes the parameter struct from
%   COOLER_CANNER_PARAMS and returns a results struct R that walks the full
%   engineering chain from the report (Sec. 39):
%
%     target distance -> launch velocity -> shuttle velocity ->
%     flywheel speed  -> flywheel inertia -> motor power ->
%     battery current -> battery capacity
%
%   Base MATLAB only (ode45 + fzero). Verified against the Python engine in
%   ../python/cooler_canner_sim.py (numbers match to plotting precision).

    if nargin < 1, P = cooler_canner_params(); end
    R.P = P;

    % ================================================================
    % 1. PROJECTILE  (target distance -> required launch velocity)
    % ================================================================
    CdA = P.Cd_axial * P.A_axial;            % nose-forward flight
    R.v_exit  = required_v0(P.target_dist, P.launch_angle, P, CdA);
    R.v_vac   = vacuum_v0(P.target_dist, P.launch_angle, P);
    R.v_arr   = arrival_speed(R.v_exit, P.launch_angle, P, CdA);
    R.KE_arr  = 0.5*P.m_can*R.v_arr^2;

    % ================================================================
    % 2. SHUTTLE ACCELERATION  (v -> a, time, g-load, force, traction)
    % ================================================================
    m_move   = P.m_can + P.m_shuttle;
    R.m_move = m_move;
    R.a      = R.v_exit^2 / (2*P.L_rail);    % constant-a assumption
    R.t_acc  = R.v_exit / R.a;               % = 2 L / v
    R.g_load = R.a / P.g;
    R.F_fric = P.mu_rail * m_move * P.g;
    R.F_acc  = m_move * R.a;
    R.F_tot  = R.F_acc + R.F_fric;
    R.N_req  = R.F_tot / (P.n_fw * P.mu_wheel);   % per-wheel normal force
    R.KE_move= 0.5*m_move*R.v_exit^2;
    R.KE_can = 0.5*P.m_can*R.v_exit^2;
    R.W_fric = R.F_fric * P.L_rail;

    % ================================================================
    % 3. FLYWHEEL SIZING  (friction-drive honest case + positive goal)
    % ================================================================
    R.fw_friction = flywheel_sizing(R.v_exit, P, 'friction', R);
    R.fw_positive = flywheel_sizing(R.v_exit, P, 'positive', R);
    switch lower(P.drive_model)
        case 'positive', R.fw = R.fw_positive;
        otherwise,       R.fw = R.fw_friction;
    end

    % ================================================================
    % 4. MOTOR & BATTERY
    % ================================================================
    R.mb = motor_battery(R.fw, P);

    % ================================================================
    % 5. ENERGY-BALANCE SELF-CHECK
    % ================================================================
    R.energy_residual = R.fw.E_useful + R.fw.slip_loss - R.fw.dE_fw;
end

% ====================================================================
% ---- subfunctions --------------------------------------------------
% ====================================================================
function fw = flywheel_sizing(v_exit, P, model, R)
    d = P.droop;  r = P.r_fw;
    E_useful = R.KE_move + R.W_fric;
    if strcmpi(model,'friction')
        eta = (1-d)/(2-d);        % Coulomb slip ceiling (<= 0.5)
    else
        eta = P.eta_drive_ideal;  % positive/CVT-coupled goal
    end
    dE_fw  = E_useful / eta;
    w1 = v_exit / r;              % surface-matched speed at release
    w0 = w1 / (1-d);             % pre-spin speed
    I_total = dE_fw / (0.5*(w0^2 - w1^2));
    I_each  = I_total / P.n_fw;
    m_disk_each = 2*I_each / r^2;                 % solid disk I=0.5 m r^2
    fw.model   = model;   fw.eta = eta;
    fw.E_useful= E_useful; fw.dE_fw = dE_fw;
    fw.slip_loss = dE_fw - E_useful;
    fw.I_total = I_total; fw.I_each = I_each;
    fw.m_disk_each = m_disk_each; fw.m_disk_total = m_disk_each*P.n_fw;
    fw.w0 = w0; fw.w1 = w1;
    fw.rpm0 = w0*60/(2*pi); fw.rpm1 = w1*60/(2*pi);
    fw.E_stored = 0.5*I_total*w0^2;
    fw.v_surf0  = w0*r;
end

function mb = motor_battery(fw, P)
    E_restore_mech   = fw.dE_fw;
    mb.E_elec_cycle  = E_restore_mech/(P.eta_motor*P.eta_ctrl);
    mb.P_recharge_el = mb.E_elec_cycle/P.t_reload + P.P_aux;
    mb.torque_avg    = fw.I_total*(fw.w0-fw.w1)/P.t_reload;
    mb.I_batt        = mb.P_recharge_el/P.V_batt;
    mb.V_sag         = P.V_batt - mb.I_batt*P.R_int;
    t_cold           = 6.0;
    mb.P_cold        = fw.E_stored/(P.eta_motor*P.eta_ctrl)/t_cold;
    mb.I_cold        = mb.P_cold/P.V_batt;
    mb.launches      = P.batt_Wh*3600/mb.E_elec_cycle;
end

% ---- projectile helpers -------------------------------------------
function [t,x,y,spd] = drag_traj(v0, theta_deg, P, CdA)
    th = deg2rad(theta_deg);
    k  = 0.5*P.rho_air*CdA/P.m_can;
    odef = @(t,s) [ s(3);
                    s(4);
                   -k*hypot(s(3),s(4))*s(3);
                   -P.g - k*hypot(s(3),s(4))*s(4) ];
    ev = @(t,s) deal(s(2)+3, 1, -1);   % stop 3 m below muzzle
    opt = odeset('RelTol',1e-6,'AbsTol',1e-8,'Events',ev,'MaxStep',0.01);
    s0 = [0; P.h_launch; v0*cos(th); v0*sin(th)];
    sol = ode45(odef, [0 6], s0, opt);
    t = sol.x(:); x = sol.y(1,:).'; y = sol.y(2,:).';
    spd = hypot(sol.y(3,:), sol.y(4,:)).';
end

function R = range_at_target_height(v0, theta_deg, P, CdA)
    [~,x,y,~] = drag_traj(v0, theta_deg, P, CdA);
    ht = P.h_target;  [~,apex] = max(y);  R = NaN;
    for i = apex:numel(y)-1
        if (y(i)-ht)*(y(i+1)-ht) <= 0 && y(i+1) <= y(i)
            f = (y(i)-ht)/(y(i)-y(i+1)+1e-12);
            R = x(i) + f*(x(i+1)-x(i));  return
        end
    end
end

function v = vacuum_v0(Rt, theta_deg, P)
    th = deg2rad(theta_deg);  dh = P.h_target - P.h_launch;
    denom = 2*cos(th)^2*(Rt*tan(th) - dh);
    if denom <= 0, v = NaN; else, v = sqrt(P.g*Rt^2/denom); end
end

function v = required_v0(Rt, theta_deg, P, CdA)
    f  = @(v) range_at_target_height(v, theta_deg, P, CdA) - Rt;
    vg = vacuum_v0(Rt, theta_deg, P);
    if ~isfinite(vg), vg = sqrt(Rt*P.g); end
    lo = 0.6*vg;  hi = 1.15*vg;
    for k=1:12, fl=f(lo); if isfinite(fl)&&fl<0, break; end; lo=lo*0.8; end
    for k=1:12, fh=f(hi); if isfinite(fh)&&fh>0, break; end; hi=hi*1.25; end
    try, v = fzero(f, [lo hi]); catch, v = NaN; end
end

function s = arrival_speed(v0, theta_deg, P, CdA)
    [~,~,y,spd] = drag_traj(v0, theta_deg, P, CdA);
    ht = P.h_target; [~,apex] = max(y); s = spd(end);
    for i = apex:numel(y)-1
        if (y(i)-ht)*(y(i+1)-ht) <= 0 && y(i+1) <= y(i)
            f = (y(i)-ht)/(y(i)-y(i+1)+1e-12);
            s = spd(i) + f*(spd(i+1)-spd(i));  return
        end
    end
end
