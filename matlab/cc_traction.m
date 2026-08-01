function T = cc_traction(mu, N, P, F, L_rail)
%CC_TRACTION  The traction cliff: exit velocity vs friction and preload.
%
%   T = CC_TRACTION(mu, N, P, F, L_rail)
%     mu     drive-surface friction coefficient   (may be an array)
%     N      per-wheel preload [N]                (may be an array)
%     F      flywheel struct from CC_FLYWHEEL
%     L_rail rail stroke [m] (default P.L_rail)
%
%   THE FAULT THIS MODEL EXISTS TO EXPOSE
%   While slipping, traction is Coulomb-constant: Fdrive = n*mu*N. Shuttle and
%   flywheel converge to the inelastic lock-up speed
%
%       v_c = M/(M+m) * v_surf0          <-- INDEPENDENT of mu
%
%   ...but only if the rail is long enough to reach it. The distance needed
%   grows as mu falls:
%
%       a      = (n*mu*N - mu_rail*m*g)/m
%       d_lock = v_c^2 / (2*a)
%
%   If d_lock <= L : LOCKED   -> v_exit = v_c        (robust, RPM-set)
%   If d_lock >  L : SLIPPING -> v_exit = sqrt(2*a*L) (falls with mu = SHORT THROW)
%
%   The boundary is the "critical mu". Below it the launcher throws short,
%   and it only ever throws SHORT, never long - which is the dangerous
%   direction (bystanders sit between the launcher and the recipient).
%
%   Outputs (element-wise over mu/N): v_exit, d_lock, locked, a,
%   window_ms (time available to verify velocity and ABORT the release
%   before the can leaves), g_load.
%
%   See also CC_CRITICAL_MU, CC_FAULT_STUDY.

    if nargin < 5 || isempty(L_rail), L_rail = P.L_rail; end

    m = P.m_move;
    M = F.M_eff;

    T.v_c = M/(M+m) * F.v_surf0;      % lock-up speed (mu-independent)

    a = (P.n_fw .* mu .* N - P.mu_rail*m*P.g) / m;
    a = max(a, 1e-9);
    T.a = a;

    T.d_lock = T.v_c^2 ./ (2*a);
    T.locked = T.d_lock <= L_rail;

    v_trac   = sqrt(2*a*L_rail);
    T.v_exit = T.locked .* T.v_c + (~T.locked) .* min(v_trac, T.v_c);

    % verification window: rail left after lock-up, expressed as time.
    % Zero when slipping - the check vanishes exactly when it is needed.
    T.window_ms = max(T.locked .* (L_rail - T.d_lock), 0) ./ max(T.v_exit,1e-9) * 1000;

    T.g_load = T.v_exit.^2 ./ (2*L_rail) / P.g;
end
