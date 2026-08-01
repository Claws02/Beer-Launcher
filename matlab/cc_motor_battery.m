function M = cc_motor_battery(F, P)
%CC_MOTOR_BATTERY  Recharge power, torque, battery current and endurance.
%
%   M = CC_MOTOR_BATTERY(F, P)   F from CC_FLYWHEEL
%
%   The flywheel is an ENERGY BUFFER: the motor does not supply launch power,
%   it restores the released energy over the reload window. That is why the
%   average draw (~46 W) is far below the report's 500-750 W motor rating,
%   which is peak/thermal headroom rather than steady demand.
%
%   Fields: E_restore_mech, E_elec_cycle, P_recharge_el, P_recharge_mech,
%           torque_avg, I_batt, V_sag, P_cold, I_cold, launches.
%
%   See also CC_FLYWHEEL, CC_BATTERY_SAG.

    M.E_restore_mech = F.dE_fw;
    M.E_elec_cycle   = M.E_restore_mech / (P.eta_motor * P.eta_ctrl);

    M.P_recharge_mech = M.E_restore_mech / P.t_reload;
    M.P_recharge_el   = M.E_elec_cycle   / P.t_reload + P.P_aux;

    % average torque to restore w1 -> w0 within the reload window
    M.torque_avg = F.I_total * (F.w0 - F.w1) / P.t_reload;

    M.I_batt = M.P_recharge_el / P.V_batt;
    M.V_sag  = P.V_batt - M.I_batt * P.R_int;

    % cold start: spin up from rest
    t_cold   = 6.0;
    M.P_cold = F.E_stored/(P.eta_motor*P.eta_ctrl)/t_cold;
    M.I_cold = M.P_cold / P.V_batt;

    M.launches = P.batt_Wh*3600 / M.E_elec_cycle;
end
