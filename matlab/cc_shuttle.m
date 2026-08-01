function S = cc_shuttle(v_exit, P)
%CC_SHUTTLE  Shuttle acceleration, forces, g-load and traction demand.
%
%   S = CC_SHUTTLE(v_exit, P)
%
%   Constant-acceleration model over the rail stroke (the V1 assumption;
%   CC_LAUNCH_TIMEDOMAIN relaxes it and agrees to <1%).
%
%       a = v^2/(2L),   t = 2L/v,   n_g = a/g
%       F = m*a + mu_rail*m*g
%       N_req = F/(n_fw*mu_wheel)     per-wheel normal force
%
%   Fields: m_move, a, t_acc, g_load, F_fric, F_acc, F_total, N_req,
%           N_design (with preload margin), KE_move, KE_can, KE_shuttle,
%           W_fric, brake_decel_g.
%
%   See also CC_FLYWHEEL, CC_TRACTION, CC_LAUNCH_TIMEDOMAIN.

    m = P.m_move;

    S.m_move  = m;
    S.a       = v_exit^2 / (2*P.L_rail);
    S.t_acc   = v_exit / S.a;                 % = 2L/v
    S.g_load  = S.a / P.g;

    S.F_fric  = P.mu_rail * m * P.g;
    S.F_acc   = m * S.a;
    S.F_total = S.F_acc + S.F_fric;

    S.N_req    = S.F_total / (P.n_fw * P.mu_wheel);
    S.N_design = S.N_req * P.preload_margin;

    S.KE_move    = 0.5*m*v_exit^2;
    S.KE_can     = 0.5*P.m_can*v_exit^2;
    S.KE_shuttle = 0.5*P.m_shuttle*v_exit^2;   % dumped into the brake, per cycle
    S.W_fric     = S.F_fric * P.L_rail;

    % braking load (the per-cycle structural/fatigue duty)
    S.brake_decel_g = v_exit^2/(2*P.L_brake)/P.g;
end
