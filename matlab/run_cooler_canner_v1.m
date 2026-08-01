function R = run_cooler_canner_v1(savefigs, headless)
%RUN_COOLER_CANNER_V1  V1 model: console report + the key design figures.
%
%   R = RUN_COOLER_CANNER_V1()            show figures
%   R = RUN_COOLER_CANNER_V1(true)        also save PNGs to matlab/figures/
%   R = RUN_COOLER_CANNER_V1(true, true)  headless: build figures invisibly
%                                         (for servers/CI with no display)
%
%   Prints the full engineering chain and plots:
%     Fig 1  trajectory family vs target distance
%     Fig 2  * target distance -> required flywheel RPM  (report's key curve)
%     Fig 3  flywheel mass vs droop (friction vs positive drive)
%     Fig 4  time-domain launch (validates the constant-a assumption)
%
%   Base MATLAB only - runs on MATLAB Online / Mobile.
%
%   See also RUN_ALL, COOLER_CANNER_MODEL_V1, RUN_FAULT_ANALYSIS.

    if nargin < 1, savefigs = false; end
    if nargin < 2, headless = false; end
    vis = 'on'; if headless, vis = 'off'; end

    P = cooler_canner_params();
    R = cooler_canner_model_v1(P);
    S = R.shuttle;  Ff = R.fw_friction;  Fp = R.fw_positive;  M = R.motor_friction;

    %% ---- console report ---------------------------------------------
    fprintf('\n================ COOLER CANNER DYNAMIC MODEL V1 ================\n');
    fprintf('Design point : %.0f m target @ %.0f deg, catch height %.1f m\n', ...
            P.target_dist, P.launch_angle, P.h_target);
    fprintf('----------------------------------------------------------------\n');
    fprintf('PROJECTILE\n');
    fprintf('  required launch velocity : %7.2f m/s  (%.0f km/h)\n', R.v_exit, R.v_exit*3.6);
    fprintf('  vacuum reference         : %7.2f m/s\n', R.v_vac);
    fprintf('  arrival speed at catch   : %7.2f m/s  (KE %.1f J)\n', R.v_arr, R.KE_arr);
    fprintf('  time of flight           : %7.2f s\n', R.t_flight);
    fprintf('SHUTTLE  (moving mass %.2f kg, rail %.2f m)\n', S.m_move, P.L_rail);
    fprintf('  acceleration             : %7.1f m/s^2 = %.1f g\n', S.a, S.g_load);
    fprintf('  stroke time              : %7.1f ms\n', S.t_acc*1e3);
    fprintf('  drive force / wheel N    : %7.1f N / %.1f N (design %.1f N)\n', ...
            S.F_total, S.N_req, S.N_design);
    fprintf('  moving KE / useful can KE: %7.1f J / %.1f J\n', S.KE_move, S.KE_can);
    fprintf('FLYWHEEL  (D=%.0f mm, droop %.0f%%)\n', P.D_fw*1e3, P.droop*100);
    fprintf('  [friction] eta=%.2f  release %5.0f J  I=%6.1f g.m^2  %.2f kg/wheel  %.0f->%.0f RPM\n', ...
            Ff.eta, Ff.dE_fw, Ff.I_total*1e3, Ff.m_disk_each, Ff.rpm0, Ff.rpm1);
    fprintf('  [positive] eta=%.2f  release %5.0f J  I=%6.1f g.m^2  %.2f kg/wheel\n', ...
            Fp.eta, Fp.dE_fw, Fp.I_total*1e3, Fp.m_disk_each);
    fprintf('  rim speed at spin-up     : %7.1f m/s  (containment: safe << 100 m/s)\n', Ff.v_surf0);
    fprintf('  stored energy            : %7.0f J\n', Ff.E_stored);
    fprintf('MOTOR / BATTERY  (t_reload = %.0f s)\n', P.t_reload);
    fprintf('  elec energy / launch     : %7.0f J\n', M.E_elec_cycle);
    fprintf('  recharge power           : %7.0f W  (avg torque %.2f N.m)\n', ...
            M.P_recharge_el, M.torque_avg);
    fprintf('  recharge batt current    : %7.1f A  (pack sag to %.1f V)\n', M.I_batt, M.V_sag);
    fprintf('  launches per charge      : %7.0f\n', M.launches);
    fprintf('EFFICIENCY\n');
    fprintf('  wall-to-can              : %7.1f %%   <-- slip dominates\n', R.wall_to_can_eff);
    fprintf('ENERGY BALANCE residual    : %.2e J  (must be ~0)\n', R.energy_residual);
    fprintf('================================================================\n\n');

    %% ---- Fig 1: trajectory family ------------------------------------
    f1 = local_fig('V1 - Trajectories', vis);
    hold on; grid on;
    dset = [5 10 15 20];
    cols = [0.12 0.44 0.55; 0.88 0.48 0.12; 0.48 0.12 0.17; 0.05 0.11 0.16];
    for i = 1:numel(dset)
        vi = cc_required_velocity(dset(i), P.launch_angle, P);
        [~, Ti] = cc_projectile(vi, P.launch_angle, P);
        keep = Ti.y >= 0;
        plot(Ti.x(keep), Ti.y(keep), 'LineWidth', 2, 'Color', cols(i,:), ...
             'DisplayName', sprintf('%d m | %.1f m/s', dset(i), vi));
        plot(dset(i), P.h_target, 'o', 'MarkerSize', 8, ...
             'MarkerFaceColor', cols(i,:), 'MarkerEdgeColor','k', 'HandleVisibility','off');
    end
    yline_compat(P.h_target);
    xlabel('distance (m)'); ylabel('height (m)');
    title('Fig 1 - Can trajectory vs target distance (40 deg, with drag)');
    legend('Location','northeast'); ylim([0 inf]);

    %% ---- Fig 2: THE key relationship ---------------------------------
    f2 = local_fig('V1 - Distance to RPM', vis);
    dists = 3:1:20;
    rpm = zeros(size(dists)); vv = rpm;
    for i = 1:numel(dists)
        Pd = P; Pd.target_dist = dists(i);
        Rd = cooler_canner_model_v1(Pd);
        rpm(i) = Rd.fw.rpm0; vv(i) = Rd.v_exit;
    end
    subplot(2,1,1); plot(dists, rpm, '-o','LineWidth',2,'Color',[0.12 0.44 0.55]);
    grid on; ylabel('flywheel spin-up (RPM)');
    title('Fig 2 - MOST IMPORTANT RELATIONSHIP: target distance -> flywheel RPM');
    subplot(2,1,2); plot(dists, vv, '-s','LineWidth',2,'Color',[0.88 0.48 0.12]);
    grid on; xlabel('target distance (m)'); ylabel('launch velocity (m/s)');

    %% ---- Fig 3: droop tradeoff ---------------------------------------
    f3 = local_fig('V1 - Flywheel tradeoff', vis);
    dr = linspace(0.05, 0.60, 40);
    mfr = zeros(size(dr)); mpo = mfr;
    for i = 1:numel(dr)
        Pd = P; Pd.droop = dr(i);
        mfr(i) = cc_flywheel(R.v_exit, Pd, 'friction', S).m_disk_total;
        mpo(i) = cc_flywheel(R.v_exit, Pd, 'positive', S).m_disk_total;
    end
    plot(dr*100, mfr, 'LineWidth',2, 'DisplayName','friction drive'); hold on; grid on;
    plot(dr*100, mpo, 'LineWidth',2, 'DisplayName','positive drive');
    xlabel('design droop (%)'); ylabel('total flywheel mass (kg)');
    title('Fig 3 - Flywheel mass vs droop'); legend; ylim([0 20]);

    %% ---- Fig 4: time-domain launch -----------------------------------
    L = cc_launch_timedomain(P, Ff, S, M);
    f4 = local_fig('V1 - Time-domain launch', vis);
    subplot(3,1,1); plot(L.t*1e3, L.x*100, 'LineWidth',2); grid on;
    ylabel('shuttle pos (cm)');
    title(sprintf('Fig 4 - Time-domain launch: exit %.2f m/s vs analytic %.2f m/s', ...
                  L.v_exit, R.v_exit));
    subplot(3,1,2); plot(L.t*1e3, L.v, 'LineWidth',2); hold on; grid on;
    plot(L.t*1e3, L.v_surf, '--', 'LineWidth',1.5);
    ylabel('velocity (m/s)'); legend('shuttle','flywheel surface','Location','southeast');
    subplot(3,1,3); plot(L.t*1e3, L.accel_g, 'LineWidth',2); grid on;
    xlabel('time (ms)'); ylabel('can accel (g)');
    R.timedomain = L;

    fprintf('Time-domain check: exit %.3f m/s vs analytic %.3f m/s (%.2f%% difference)\n\n', ...
            L.v_exit, R.v_exit, abs(L.v_exit-R.v_exit)/R.v_exit*100);

    if savefigs
        local_save({f1,f2,f3,f4}, {'m_fig1_trajectories','m_fig2_distance_rpm', ...
                                   'm_fig3_flywheel_droop','m_fig4_timedomain'});
    end
end

% ---------------------------------------------------------------------
function f = local_fig(name, vis)
    if nargin < 2 || isempty(vis), vis = 'on'; end
    f = figure('Name', name, 'Color', 'w', 'Position', [100 100 900 620], ...
               'Visible', vis);
end

function yline_compat(y)
%YLINE_COMPAT  yline() is R2018b+ and absent in some Octave builds.
    xl = xlim;
    hold on;
    plot(xl, [y y], ':', 'Color', [0.4 0.4 0.4], 'HandleVisibility', 'off');
end

function local_save(figs, names)
    d = fullfile(fileparts(mfilename('fullpath')), 'figures');
    if ~exist(d, 'dir'), mkdir(d); end
    for i = 1:numel(figs)
        p = fullfile(d, [names{i} '.png']);
        try
            print(figs{i}, p, '-dpng', '-r130');
            fprintf('  saved %s\n', p);
        catch err
            fprintf('  could not save %s (%s)\n', p, err.message);
        end
    end
end
