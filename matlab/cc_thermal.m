function TH = cc_thermal(F, P, rates)
%CC_THERMAL  Drive-tyre heating from slip, and the resulting duty limit.
%
%   TH = CC_THERMAL(F, P, rates)
%     rates : launches per second (array, default 0.02..1.0)
%
%   Every launch dumps F.slip_loss joules into the drive contact patches.
%   Lumped steady-state model, per wheel:
%
%       dT = (E_slip * rate / n_fw) / (h_conv * A_tyre)
%
%   with A_tyre = pi * D_fw * tyre_width.
%
%   WHY IT MATTERS: polyurethane softens and mu falls as it heats, which
%   pushes the drive toward the traction cliff (CC_TRACTION) - and slipping
%   generates MORE heat. It is a self-reinforcing failure loop, so the duty
%   limit is a safety parameter, not just a comfort one.
%
%   Fields: rates, dT, A_tyre, rate_limit (rate at P.dT_limit),
%           period_limit (s between launches), dT_at_reload.
%
%   See also CC_TRACTION, CC_FAULT_STUDY.

    if nargin < 3 || isempty(rates)
        rates = linspace(0.02, 1.0, 200);
    end

    TH.A_tyre = pi * P.D_fw * P.tyre_width;
    TH.rates  = rates;
    TH.dT     = (F.slip_loss .* rates / P.n_fw) / (P.h_conv * TH.A_tyre);

    % rate at which the tyre hits the degradation threshold
    k = find(TH.dT >= P.dT_limit, 1, 'first');
    if isempty(k)
        TH.rate_limit = NaN;  TH.period_limit = NaN;
    else
        TH.rate_limit   = rates(k);
        TH.period_limit = 1/rates(k);
    end

    TH.dT_at_reload = (F.slip_loss*(1/P.t_reload)/P.n_fw)/(P.h_conv*TH.A_tyre);
end
