%% RUN_COOLER_CANNER_V1  Cooler Canner Dynamic Model V1 - driver script
%
%  How to run on an iPad:
%    1. Open MATLAB Online (matlab.mathworks.com) or MATLAB Mobile.
%    2. Upload the /matlab folder (or clone the repo into MATLAB Drive).
%    3. Open this file and press Run.  Base MATLAB only - no toolboxes.
%
%  Edit ALL design parameters in cooler_canner_params.m, then re-run.
%  The single most important relationship (report Sec.39) is plotted last:
%       Target Distance  ->  Required Flywheel RPM.

clear; clc; close all;
P = cooler_canner_params();
R = cooler_canner_model_v1(P);

%% ---- Console engineering report -----------------------------------
fprintf('\n================ COOLER CANNER DYNAMIC MODEL V1 ================\n');
fprintf('Design point : %.0f m target @ %.0f deg, catch height %.1f m\n', ...
        P.target_dist, P.launch_angle, P.h_target);
fprintf('---------------------------------------------------------------\n');
fprintf('PROJECTILE\n');
fprintf('  required launch velocity : %6.2f m/s  (%.0f km/h)\n', R.v_exit, R.v_exit*3.6);
fprintf('  vacuum reference         : %6.2f m/s\n', R.v_vac);
fprintf('  arrival speed at catch   : %6.2f m/s  (KE %.1f J)\n', R.v_arr, R.KE_arr);
fprintf('SHUTTLE  (moving mass %.2f kg, rail %.2f m)\n', R.m_move, P.L_rail);
fprintf('  acceleration             : %6.1f m/s^2  = %.1f g\n', R.a, R.g_load);
fprintf('  stroke time              : %6.1f ms\n', R.t_acc*1e3);
fprintf('  drive force / wheel N    : %6.1f N  /  %.1f N\n', R.F_tot, R.N_req);
fprintf('  moving KE / useful can KE: %6.1f J  /  %.1f J\n', R.KE_move, R.KE_can);
fprintf('FLYWHEEL  (D=%.0f mm, droop %.0f%%)\n', P.D_fw*1e3, P.droop*100);
fprintf('  [friction] eta=%.2f  release %.0f J  I=%.1f g.m^2  mass %.2f kg/wheel  %.0f->%.0f RPM\n', ...
        R.fw_friction.eta, R.fw_friction.dE_fw, R.fw_friction.I_total*1e3, ...
        R.fw_friction.m_disk_each, R.fw_friction.rpm0, R.fw_friction.rpm1);
fprintf('  [positive] eta=%.2f  release %.0f J  I=%.1f g.m^2  mass %.2f kg/wheel\n', ...
        R.fw_positive.eta, R.fw_positive.dE_fw, R.fw_positive.I_total*1e3, R.fw_positive.m_disk_each);
fprintf('  rim speed at spin-up     : %.1f m/s (containment: safe << 100 m/s)\n', R.fw_friction.v_surf0);
fprintf('MOTOR / BATTERY  (t_reload=%.0f s)\n', P.t_reload);
fprintf('  elec energy / launch     : %6.0f J\n', R.mb.E_elec_cycle);
fprintf('  recharge power           : %6.0f W  (avg torque %.2f N.m)\n', R.mb.P_recharge_el, R.mb.torque_avg);
fprintf('  recharge batt current    : %6.1f A  (pack sag to %.1f V)\n', R.mb.I_batt, R.mb.V_sag);
fprintf('  launches per charge      : %6.0f\n', R.mb.launches);
fprintf('ENERGY BALANCE residual    : %.2e J (should be ~0)\n', R.energy_residual);
fprintf('===============================================================\n\n');

%% ---- Fig A: trajectory family -------------------------------------
figure('Color','w','Name','Trajectories'); hold on; grid on;
CdA = P.Cd_axial*P.A_axial;
cols = lines(4); dset = [5 10 15 20];
for i=1:numel(dset)
    Pd = P; Pd.target_dist = dset(i);
    Rd = cooler_canner_model_v1(Pd);
    [~,x,y] = local_traj(Rd.v_exit, P.launch_angle, P, CdA);
    plot(x, y, 'LineWidth', 2, 'Color', cols(i,:), ...
        'DisplayName', sprintf('%d m | %.1f m/s', dset(i), Rd.v_exit));
    plot(dset(i), P.h_target, 'o', 'MarkerSize',8, 'MarkerFaceColor',cols(i,:), 'HandleVisibility','off');
end
yline(P.h_target,':'); xlabel('distance (m)'); ylabel('height (m)');
title('Can trajectory vs target distance (40\circ, drag)'); legend('Location','northeast');
ylim([0 inf]);

%% ---- Fig B: THE key relationship - distance -> flywheel RPM -------
figure('Color','w','Name','Distance->RPM'); hold on; grid on;
dists = 3:1:20; rpm = zeros(size(dists)); vv = rpm;
for i=1:numel(dists)
    Pd = P; Pd.target_dist = dists(i);
    Rd = cooler_canner_model_v1(Pd);
    rpm(i) = Rd.fw.rpm0; vv(i) = Rd.v_exit;
end
yyaxis left;  plot(dists, rpm, '-o','LineWidth',2); ylabel('required flywheel spin-up (RPM)');
yyaxis right; plot(dists, vv, '--s','LineWidth',1.5); ylabel('launch velocity (m/s)');
xlabel('target distance (m)');
title('MOST IMPORTANT RELATIONSHIP: target distance \rightarrow flywheel RPM');

%% ---- Fig C: droop tradeoff ----------------------------------------
figure('Color','w','Name','Flywheel tradeoff'); hold on; grid on;
dr = linspace(0.05,0.6,40); mfr = zeros(size(dr)); mpo = mfr;
for i=1:numel(dr)
    Pd = P; Pd.droop = dr(i);
    Rd = cooler_canner_model_v1(Pd);
    mfr(i) = Rd.fw_friction.m_disk_total; mpo(i) = Rd.fw_positive.m_disk_total;
end
plot(dr*100, mfr, 'LineWidth',2,'DisplayName','friction drive');
plot(dr*100, mpo, 'LineWidth',2,'DisplayName','positive drive');
xline(P.droop*100,':'); xlabel('design droop (%)'); ylabel('total flywheel mass (kg)');
title('Flywheel mass vs droop'); legend; ylim([0 20]);

disp('Done. Three figures generated. Edit cooler_canner_params.m to explore.');

% local helper so the driver is self-contained for plotting
function [t,x,y] = local_traj(v0, theta_deg, P, CdA)
    th = deg2rad(theta_deg); k = 0.5*P.rho_air*CdA/P.m_can;
    odef = @(t,s) [s(3); s(4); -k*hypot(s(3),s(4))*s(3); -P.g-k*hypot(s(3),s(4))*s(4)];
    ev = @(t,s) deal(s(2), 1, -1);
    opt = odeset('RelTol',1e-6,'AbsTol',1e-8,'Events',ev,'MaxStep',0.01);
    sol = ode45(odef,[0 6],[0;P.h_launch;v0*cos(th);v0*sin(th)],opt);
    t = sol.x(:); x = sol.y(1,:).'; y = sol.y(2,:).';
end
