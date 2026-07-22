function P = cooler_canner_params()
%COOLER_CANNER_PARAMS  Single parameter source for the Cooler Canner V1 model.
%
%   P = COOLER_CANNER_PARAMS() returns a struct of every design parameter.
%   This is the ONE place to edit. Per the Preliminary Engineering Report
%   (Sec. 39), flywheel diameter, flywheel mass, RPM, shuttle mass, rail
%   length, friction, motor power, battery voltage, launch angle, and target
%   distance are all changeable from here.
%
%   Runs on base MATLAB (incl. MATLAB Online / MATLAB Mobile on iPad).
%   No add-on toolboxes required.
%
%   Units: SI throughout (m, kg, s, N, rad, W, J, V, A). RPM shown where noted.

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

    % ---- flywheel / drive --------------------------------------------
    P.D_fw      = 0.200;     % flywheel diameter               [m]   (Sec.13)
    P.n_fw      = 2;         % number of flywheels             [-]
    P.mu_wheel  = 0.85;      % tyre-to-shuttle friction coeff  [-]
    P.droop     = 0.20;      % design surface-speed droop      [-]
    P.eta_drive_ideal = 0.85;% positive/CVT drive efficiency   [-]
    P.drive_model = 'friction';  % 'friction' (honest) | 'positive' (goal)

    % ---- motor / electrical ------------------------------------------
    P.V_batt    = 36.0;      % nominal pack voltage            [V]   (Sec.31)
    P.batt_Wh   = 360.0;     % pack energy (36 V x 10 Ah)      [Wh]  (Sec.31)
    P.R_int     = 0.10;      % pack internal resistance        [ohm]
    P.eta_motor = 0.88;      % BLDC/PMSM efficiency            [-]
    P.eta_ctrl  = 0.96;      % FOC controller efficiency       [-]
    P.P_aux     = 12.0;      % auxiliary electronics load      [W]
    P.t_reload  = 4.0;       % target ready-to-fire recharge   [s]

    % ---- launch geometry ---------------------------------------------
    P.h_launch  = 1.00;      % muzzle height above ground      [m]
    P.h_target  = 1.20;      % recipient catch height          [m]
    P.target_dist  = 10.0;   % design target distance          [m]
    P.launch_angle = 40.0;   % launch elevation angle          [deg]

    % ---- derived ------------------------------------------------------
    P.A_axial   = pi/4 * P.d_can^2;   % nose-forward frontal area [m^2]
    P.A_tumble  = P.d_can * P.h_can;  % broadside mean area       [m^2]
    P.r_fw      = P.D_fw / 2;         % flywheel radius           [m]
end
