function F = cc_flywheel(v_exit, P, model, S)
%CC_FLYWHEEL  Flywheel inertia/speed sizing for a required exit velocity.
%
%   F = CC_FLYWHEEL(v_exit, P, model, S)
%     model : 'friction' (honest Coulomb-clutch case) | 'positive' (goal)
%     S     : shuttle struct from CC_SHUTTLE
%
%   THE SLIP CEILING
%   A Coulomb friction drive accelerating a mass from REST behaves like an
%   inelastic coupling between an effective flywheel mass M = I/r^2 and the
%   moving mass m. Its efficiency depends only on the design droop:
%
%       eta_slip = (1 - droop) / (2 - droop)   <=  1/2
%
%   i.e. even an infinitely large flywheel caps at 50%. This is the single
%   most important number in the whole design (see engineering/05, /08).
%
%   Sizing: at release the surfaces are speed-matched, so
%       w1 = v_exit/r,   w0 = w1/(1-droop),
%       I  = dE / (0.5*(w0^2 - w1^2)),   m_disk = 2*I/r^2  (solid disk)
%
%   See also CC_SHUTTLE, CC_TRACTION, CC_MOTOR_BATTERY.

    if nargin < 3 || isempty(model), model = P.drive_model; end
    if nargin < 4 || isempty(S),     S = cc_shuttle(v_exit, P); end

    d = P.droop;
    r = P.r_fw;

    F.model    = model;
    F.E_useful = S.KE_move + S.W_fric;

    if strcmpi(model, 'friction')
        F.eta = (1-d)/(2-d);          % Coulomb slip ceiling
    else
        F.eta = P.eta_drive_ideal;    % positive / CVT-coupled
    end

    F.dE_fw     = F.E_useful / F.eta;
    F.slip_loss = F.dE_fw - F.E_useful;

    F.w1 = v_exit / r;                % surface-matched at release
    F.w0 = F.w1 / (1-d);              % pre-spin speed

    F.I_total = F.dE_fw / (0.5*(F.w0^2 - F.w1^2));
    F.I_each  = F.I_total / P.n_fw;

    F.m_disk_each  = 2*F.I_each / r^2;        % solid disk: I = 0.5*m*r^2
    F.m_disk_total = F.m_disk_each * P.n_fw;

    F.rpm0     = F.w0*60/(2*pi);
    F.rpm1     = F.w1*60/(2*pi);
    F.E_stored = 0.5*F.I_total*F.w0^2;
    F.v_surf0  = F.w0 * r;                    % rim speed (containment check)

    % effective flywheel mass referred to the rim - the quantity that
    % actually sets lock-up behaviour in CC_TRACTION
    F.M_eff = F.I_total / r^2;
end
