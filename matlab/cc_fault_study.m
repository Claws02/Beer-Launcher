function FS = cc_fault_study(P, R)
%CC_FAULT_STUDY  All five fault/robustness studies in one call.
%
%   FS = CC_FAULT_STUDY(P, R)    R from COOLER_CANNER_MODEL_V1
%
%   1. TRACTION CLIFF   critical mu, friction margin, and where a
%                       contaminated shot actually lands
%   2. ACCURACY         Monte Carlo error budget, 3 scenarios
%   3. THERMAL          tyre heating -> duty-cycle limit
%   4. BATTERY SAG      achievable RPM vs state of charge
%   5. BRAKE/FATIGUE    per-cycle braking energy and deceleration
%
%   Also computes the RAIL DESIGN TABLE, which is the key output: the
%   velocity-verify window (time available to measure exit velocity and
%   ABORT the release) as a function of rail length and mu. At the baseline
%   0.6 m the window exists only while nothing is wrong.
%
%   See also CC_TRACTION, CC_MONTE_CARLO, CC_THERMAL, CC_BATTERY_SAG.

    if nargin < 2 || isempty(R), R = cooler_canner_model_v1(P); end

    F = R.fw_friction;                 % faults are analysed on the honest case
    S = R.shuttle;
    FS.N_design = S.N_design;

    % ================= 1. TRACTION CLIFF =================================
    [FS.mu_crit, FS.margin_pct] = cc_critical_mu(P, F, S.N_design);
    T0 = cc_traction(P.mu_wheel, S.N_design, P, F);
    FS.v_c    = T0.v_c;
    FS.d_lock = T0.d_lock;

    % contamination scenarios -> exit velocity -> where it lands
    FS.scen_name = {'clean, dry','dusty','damp / condensation','wet + sand'};
    FS.scen_mu   = [0.85 0.60 0.45 0.30];
    FS.scen_v    = zeros(size(FS.scen_mu));
    FS.scen_land = zeros(size(FS.scen_mu));
    for i = 1:numel(FS.scen_mu)
        Ti = cc_traction(FS.scen_mu(i), S.N_design, P, F);
        FS.scen_v(i)    = Ti.v_exit;
        FS.scen_land(i) = cc_projectile(Ti.v_exit, P.launch_angle, P);
    end
    FS.scen_err = FS.scen_land - P.target_dist;

    % ---- rail design table: the verify/abort window ---------------------
    FS.rail_L  = [0.60 0.75 0.90 1.00];
    FS.rail_mu = [0.85 0.68 0.60 0.45];
    FS.rail_window = zeros(numel(FS.rail_L), numel(FS.rail_mu));
    FS.rail_g      = zeros(1, numel(FS.rail_L));
    for i = 1:numel(FS.rail_L)
        for j = 1:numel(FS.rail_mu)
            Tij = cc_traction(FS.rail_mu(j), S.N_design, P, F, FS.rail_L(i));
            FS.rail_window(i,j) = Tij.window_ms;
        end
        FS.rail_g(i) = T0.v_c^2/(2*FS.rail_L(i))/P.g;
    end

    % ================= 2. ACCURACY MONTE CARLO ===========================
    FS.mc_name = {'A - open-loop, calm', ...
                  'B - open-loop, breezy', ...
                  'C - closed-loop + wind sensing'};
    o1 = struct('sig_wind',0.5,'closed_loop',false,'wind_sensed',false);
    o2 = struct('sig_wind',2.0,'closed_loop',false,'wind_sensed',false);
    o3 = struct('sig_wind',2.0,'closed_loop',true, 'wind_sensed',true );
    FS.mc = {cc_monte_carlo(P,F,o1), cc_monte_carlo(P,F,o2), cc_monte_carlo(P,F,o3)};

    % ---- one-at-a-time sensitivity (tornado) ----------------------------
    base = cc_projectile(R.v_exit, P.launch_angle, P);
    pert = @(v,th,cda,mc,wx) local_land(v,th,cda,mc,wx,P) - base;
    FS.sens_name = {'Exit velocity +/-3%','UWB range +/-0.3 m', ...
                    'Head/tailwind +/-3 m/s','Drag CdA +/-25%', ...
                    'Elevation +/-1 deg','Can mass +/-8%'};
    FS.sens_hi = [ pert(R.v_exit*1.03, P.launch_angle,   P.CdA_axial,      P.m_can,      0), ...
                   0.30, ...
                   pert(R.v_exit,      P.launch_angle,   P.CdA_axial,      P.m_can,   3.0), ...
                   pert(R.v_exit,      P.launch_angle,   P.CdA_axial*0.75, P.m_can,      0), ...
                   pert(R.v_exit,      P.launch_angle+1, P.CdA_axial,      P.m_can,      0), ...
                   pert(R.v_exit,      P.launch_angle,   P.CdA_axial,      P.m_can*0.92, 0) ];
    FS.sens_lo = [ pert(R.v_exit*0.97, P.launch_angle,   P.CdA_axial,      P.m_can,      0), ...
                  -0.30, ...
                   pert(R.v_exit,      P.launch_angle,   P.CdA_axial,      P.m_can,  -3.0), ...
                   pert(R.v_exit,      P.launch_angle,   P.CdA_axial*1.25, P.m_can,      0), ...
                   pert(R.v_exit,      P.launch_angle-1, P.CdA_axial,      P.m_can,      0), ...
                   pert(R.v_exit,      P.launch_angle,   P.CdA_axial,      P.m_can*1.08, 0) ];

    % ================= 3. THERMAL ========================================
    FS.thermal = cc_thermal(F, P);

    % ================= 4. BATTERY SAG ====================================
    FS.battery = cc_battery_sag(F, P);
    P30 = P; P30.V_kv_design = P.V_batt_min;
    FS.battery_fixed = cc_battery_sag(F, P30);

    % ================= 5. BRAKE / FATIGUE ================================
    FS.KE_shuttle = S.KE_shuttle;
    FS.brake_stroke = linspace(0.05, 0.40, 200);
    FS.brake_decel_g = R.v_exit^2 ./ (2*FS.brake_stroke) / P.g;
    FS.brake_power_avg = S.KE_shuttle / P.t_reload;

    % dry-fire: no can loaded -> lighter shuttle exits FASTER
    Pd = P; Pd.m_move = P.m_shuttle;
    Fd = F;
    v_dry = Fd.M_eff/(Fd.M_eff + P.m_shuttle) * Fd.v_surf0;
    FS.dryfire_v  = v_dry;
    FS.dryfire_KE = 0.5*P.m_shuttle*v_dry^2;
    FS.dryfire_extra_pct = (FS.dryfire_KE/S.KE_shuttle - 1)*100;
end

% ---------------------------------------------------------------------
function L = local_land(v, th, cda, mcan, wx, P)
    Pl = P; Pl.m_can = mcan;
    L = cc_projectile(v, th, Pl, cda, wx);
end
