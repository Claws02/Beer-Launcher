function P = cooler_canner_params()
%COOLER_CANNER_PARAMS  Single parameter source for the Cooler Canner model.
%
%   P = COOLER_CANNER_PARAMS() returns a struct of every design parameter.
%   This is the ONE place to edit. Per the Preliminary Engineering Report
%   (Sec. 39), flywheel diameter, flywheel mass, RPM, shuttle mass, rail
%   length, friction, motor power, battery voltage, launch angle, and target
%   distance are all changeable from here.
%
%   Base MATLAB only (no toolboxes) - runs on MATLAB Online / Mobile on iPad.
%   Units: SI throughout (m, kg, s, N, rad, W, J, V, A). RPM shown where noted.
%
%   See also RUN_ALL, COOLER_CANNER_MODEL_V1, CC_FAULT_STUDY.

    % ---- environment -------------------------------------------------
    P.g         = 9.81;      % gravity                         [m/s^2]
    P.rho_air   = 1.18;      % air density (~28 C coastal)     [kg/m^3]

    % ---- beverage can (355 mL / 12 oz) -------------------------------
    P.m_can     = 0.37;      % full sealed can mass            [kg]  (Sec.9)
    P.d_can     = 0.066;     % can outer diameter              [m]
    P.h_can     = 0.123;     % can height                      [m]
    P.Cd_axial  = 0.80;      % drag coeff, nose-forward flight [-]
    P.Cd_tumble = 1.10;      % drag coeff, tumbling (worst)    [-]

    % ---- shuttle / rail ----------------------------------------------
    P.m_shuttle = 0.60;      % shuttle mass                    [kg]  (Sec.9)
    P.L_rail    = 0.60;      % acceleration stroke length      [m]   (Sec.10)
    P.mu_rail   = 0.05;      % linear-guide friction coeff     [-]
    P.L_brake   = 0.15;      % braking stroke available        [m]

    % ---- flywheel / drive --------------------------------------------
    P.D_fw      = 0.200;     % flywheel diameter               [m]   (Sec.13)
    P.n_fw      = 2;         % number of flywheels             [-]
    P.mu_wheel  = 0.85;      % tyre-to-shuttle friction coeff  [-]
    P.droop     = 0.20;      % design surface-speed droop      [-]
    P.eta_drive_ideal = 0.85;% positive/CVT drive efficiency   [-]
    P.drive_model = 'friction';  % 'friction' (honest) | 'positive' (goal)
    P.preload_margin = 1.25; % wheel preload safety factor     [-]

    % ---- motor / electrical ------------------------------------------
    P.V_batt    = 36.0;      % nominal pack voltage            [V]   (Sec.31)
    P.V_batt_full = 42.0;    % pack voltage, fully charged     [V]
    P.V_batt_min  = 30.0;    % pack voltage, empty (cutoff)    [V]
    P.batt_Wh   = 360.0;     % pack energy (36 V x 10 Ah)      [Wh]  (Sec.31)
    P.R_int     = 0.10;      % pack internal resistance        [ohm]
    P.eta_motor = 0.88;      % BLDC/PMSM efficiency            [-]
    P.eta_ctrl  = 0.96;      % FOC controller efficiency       [-]
    P.P_aux     = 12.0;      % auxiliary electronics load      [W]
    P.t_reload  = 4.0;       % target ready-to-fire recharge   [s]
    P.V_kv_design = 36.0;    % pack voltage motor Kv is sized at [V]
                             %   36 -> short throws below ~54% SoC (FAULT)
                             %   30 -> full speed across the discharge (FIX)

    % ---- launch geometry ---------------------------------------------
    P.h_launch  = 1.00;      % muzzle height above ground      [m]
    P.h_target  = 1.20;      % recipient catch height          [m]
    P.target_dist  = 10.0;   % design target distance          [m]
    P.launch_angle = 40.0;   % launch elevation angle          [deg]

    % ---- drive-surface thermal (fault study) --------------------------
    P.tyre_width = 0.020;    % drive tyre band width           [m]
    P.h_conv     = 32.0;     % convective coeff, rotating tyre [W/m^2K]
    P.dT_limit   = 55.0;     % tyre rise at which mu degrades  [K]

    % ---- accuracy Monte Carlo (1-sigma error sources) -----------------
    P.mc_n        = 4000;    % samples                          [-]
    P.sig_uwb_rng = 0.15;    % UWB range error                  [m]
    P.sig_uwb_brg = 1.0;     % UWB bearing error                [deg]
    P.sig_mu      = 0.10;    % drive friction variation         [-]
    P.sig_N       = 0.05;    % preload variation (fraction)     [-]
    P.sig_elev    = 0.4;     % elevation repeatability          [deg]
    P.sig_azim    = 0.4;     % azimuth servo error              [deg]
    P.sig_mcan    = 0.015;   % can mass variation               [kg]
    P.sig_Cd      = 0.10;    % drag coefficient variation       [-]
    P.p_tumble    = 0.15;    % probability of tumbling flight   [-]
    P.sig_wind    = 2.0;     % wind std dev (breezy)            [m/s]
    P.catch_r     = 0.50;    % catch radius, hands              [m]
    P.catch_r2    = 1.00;    % catch radius, with a step        [m]

    % ---- derived ------------------------------------------------------
    P.A_axial   = pi/4 * P.d_can^2;   % nose-forward frontal area [m^2]
    P.A_tumble  = P.d_can * P.h_can;  % broadside mean area       [m^2]
    P.r_fw      = P.D_fw / 2;         % flywheel radius           [m]
    P.m_move    = P.m_can + P.m_shuttle;  % accelerated mass      [kg]
    P.CdA_axial = P.Cd_axial  * P.A_axial;
    P.CdA_tumble= P.Cd_tumble * P.A_tumble;
end
