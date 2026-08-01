function [mu_crit, margin_pct] = cc_critical_mu(P, F, N, L_rail)
%CC_CRITICAL_MU  Lowest friction coefficient that still achieves lock-up.
%
%   [mu_crit, margin_pct] = CC_CRITICAL_MU(P, F, N, L_rail)
%
%   Below mu_crit the rail runs out before the shuttle locks to the flywheel
%   surface, so exit velocity becomes traction-limited and the shot goes
%   short. margin_pct is how far the nominal design sits above that edge:
%
%       margin = (mu_nominal - mu_crit)/mu_nominal * 100
%
%   Solved in closed form. Setting d_lock = L and rearranging:
%
%       a_req  = v_c^2/(2L)
%       mu_crit = (m*a_req + mu_rail*m*g) / (n_fw*N)
%
%   See also CC_TRACTION.

    if nargin < 3 || isempty(N),      N = [];       end
    if nargin < 4 || isempty(L_rail), L_rail = P.L_rail; end

    if isempty(N)
        S = cc_shuttle(F.v_surf0*F.M_eff/(F.M_eff+P.m_move), P);
        N = S.N_design;
    end

    m   = P.m_move;
    v_c = F.M_eff/(F.M_eff + m) * F.v_surf0;

    a_req   = v_c^2/(2*L_rail);
    mu_crit = (m*a_req + P.mu_rail*m*P.g) / (P.n_fw * N);

    margin_pct = (P.mu_wheel - mu_crit)/P.mu_wheel * 100;
end
