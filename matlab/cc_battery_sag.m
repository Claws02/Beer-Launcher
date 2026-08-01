function B = cc_battery_sag(F, P, soc)
%CC_BATTERY_SAG  Achievable flywheel speed across the battery discharge.
%
%   B = CC_BATTERY_SAG(F, P, soc)     soc in percent (default 0..100)
%
%   A 10s Li-ion pack runs P.V_batt_full (42 V) down to P.V_batt_min (30 V).
%   A PMSM's speed capability scales with bus voltage, so if the motor Kv is
%   chosen so the flywheel only just reaches its commanded RPM at the NOMINAL
%   36 V, it cannot reach that speed once the pack sags:
%
%       rpm_max(soc) = rpm_needed * V_pack(soc)/V_kv_design * 0.97
%
%   Below the crossover the launcher throws progressively shorter - the same
%   one-sided failure signature as the traction cliff, and maddening to
%   diagnose in the field because every other reading looks healthy.
%
%   FIX: set P.V_kv_design = P.V_batt_min (30 V). This is a motor-selection
%   decision - effectively free now, a re-purchase later.
%
%   Fields: soc, V_pack, rpm_max, rpm_needed, soc_fail, ok_all_charge.
%
%   See also CC_MOTOR_BATTERY, CC_FAULT_STUDY.

    if nargin < 3 || isempty(soc), soc = linspace(0,100,200); end

    B.soc    = soc;
    % typical Li-ion discharge shape between min and full
    B.V_pack = P.V_batt_min + (P.V_batt_full - P.V_batt_min) * (soc/100).^0.85;

    B.rpm_needed = F.rpm0;
    B.rpm_max    = B.rpm_needed .* (B.V_pack / P.V_kv_design) * 0.97;

    % lowest SoC at which the commanded speed is still reachable
    k = find(B.rpm_max >= B.rpm_needed, 1, 'first');
    if isempty(k)
        B.soc_fail = 100;            % never reaches speed
    else
        B.soc_fail = soc(k);
    end
    B.ok_all_charge = (B.soc_fail <= 0);
end
