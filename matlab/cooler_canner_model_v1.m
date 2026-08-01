function R = cooler_canner_model_v1(P)
%COOLER_CANNER_MODEL_V1  The full Cooler Canner engineering chain.
%
%   R = COOLER_CANNER_MODEL_V1(P)
%
%   Walks the chain the Preliminary Engineering Report asks for (Sec. 39):
%
%     target distance -> required trajectory -> can launch velocity
%     -> shuttle velocity -> flywheel speed -> flywheel inertia
%     -> motor torque -> motor power -> battery current -> battery capacity
%
%   Returns a results struct:
%     R.v_exit      required launch / shuttle exit velocity   [m/s]
%     R.v_vac       drag-free reference                       [m/s]
%     R.v_arr       arrival speed at the recipient            [m/s]
%     R.shuttle     CC_SHUTTLE struct
%     R.fw_friction CC_FLYWHEEL struct, Coulomb-clutch case
%     R.fw_positive CC_FLYWHEEL struct, positive/CVT drive
%     R.fw          whichever P.drive_model selects
%     R.motor       CC_MOTOR_BATTERY struct
%     R.energy_residual  self-check, must be ~0
%
%   Base MATLAB only. Verified against the Python engine - see CC_VERIFY.
%
%   See also COOLER_CANNER_PARAMS, RUN_COOLER_CANNER_V1, CC_FAULT_STUDY.

    if nargin < 1 || isempty(P), P = cooler_canner_params(); end
    R.P = P;

    % ---- 1. projectile: distance -> required launch velocity -----------
    [R.v_exit, R.v_vac] = cc_required_velocity(P.target_dist, P.launch_angle, P);
    [~, T]   = cc_projectile(R.v_exit, P.launch_angle, P);
    R.v_arr  = T.v_arrival;
    R.t_flight = T.t_flight;
    R.KE_arr = 0.5*P.m_can*R.v_arr^2;
    R.traj   = T;

    % ---- 2. shuttle ----------------------------------------------------
    R.shuttle = cc_shuttle(R.v_exit, P);

    % ---- 3. flywheel (both drive models, always) ------------------------
    R.fw_friction = cc_flywheel(R.v_exit, P, 'friction', R.shuttle);
    R.fw_positive = cc_flywheel(R.v_exit, P, 'positive', R.shuttle);
    if strcmpi(P.drive_model, 'positive')
        R.fw = R.fw_positive;
    else
        R.fw = R.fw_friction;
    end

    % ---- 4. motor & battery ---------------------------------------------
    R.motor          = cc_motor_battery(R.fw, P);
    R.motor_friction = cc_motor_battery(R.fw_friction, P);
    R.motor_positive = cc_motor_battery(R.fw_positive, P);

    % ---- 5. energy-balance self-check ------------------------------------
    % useful + slip losses must equal what the flywheel released
    R.energy_residual = R.fw.E_useful + R.fw.slip_loss - R.fw.dE_fw;
    R.wall_to_can_eff = R.shuttle.KE_can / R.fw.dE_fw * 100;
end
