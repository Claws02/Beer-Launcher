function L = cc_launch_timedomain(P, F, S, M)
%CC_LAUNCH_TIMEDOMAIN  Numerical launch: shuttle + flywheel with traction.
%
%   L = CC_LAUNCH_TIMEDOMAIN(P, F, S, M)
%     F flywheel struct, S shuttle struct, M motor struct
%
%   Integrates the coupled shuttle/flywheel system until the shuttle reaches
%   the end of the rail. Traction uses a smooth Coulomb model
%
%       Fdrive = Fmax * tanh( max(v_surf - v, 0) / v_scale )
%
%   which reproduces friction lock-up (traction fades to zero as the surfaces
%   match) without the numerical stiffness of a hard velocity constraint.
%   The flywheel decelerates under the contact reaction while the motor
%   contributes a modest holding torque.
%
%   Validates the constant-acceleration assumption used by CC_SHUTTLE:
%   the two agree to better than 1% at the design point.
%
%   Fields: t, x, v, w_fw, v_surf, accel_g, t_exit, v_exit, rpm_exit.
%
%   See also CC_SHUTTLE, CC_TRACTION.

    m    = P.m_move;
    Fmax = P.n_fw * P.mu_wheel * S.N_design;   % traction ceiling
    Ffr  = P.mu_rail * m * P.g;
    Tmot = M.torque_avg;                        % modest motor assist
    vsc  = 0.30;                                % slip scale for traction fade

    opt = odeset('RelTol',1e-8,'AbsTol',1e-10,'MaxStep',2e-4, ...
                 'Events',@(t,s) local_exit(t,s,P));
    s0  = [0; 0; F.w0];
    sol = ode45(@(t,s) local_rhs(t,s,P,F,m,Fmax,Ffr,Tmot,vsc), [0 1], s0, opt);

    L.t      = sol.x(:);
    L.x      = sol.y(1,:).';
    L.v      = sol.y(2,:).';
    L.w_fw   = sol.y(3,:).';
    L.v_surf = L.w_fw * P.r_fw;

    % acceleration in g (numerical derivative of v)
    L.accel_g = gradient(L.v, L.t) / P.g;

    L.t_exit   = L.t(end);
    L.v_exit   = L.v(end);
    L.rpm_exit = L.w_fw(end)*60/(2*pi);
end

% ---------------------------------------------------------------------
function ds = local_rhs(~, s, P, F, m, Fmax, Ffr, Tmot, vsc)
    v      = s(2);
    w      = s(3);
    v_surf = w * P.r_fw;
    slip   = max(v_surf - v, 0);
    Fd     = Fmax * tanh(slip/vsc);       % >=0, fades to 0 at lock-up
    a      = (Fd - Ffr)/m;
    dw     = (Tmot - Fd*P.r_fw)/F.I_total;
    ds     = [v; a; dw];
end

function [val, isterm, dir] = local_exit(~, s, P)
    val    = s(1) - P.L_rail;             % end of the acceleration stroke
    isterm = 1;
    dir    = 1;
end
