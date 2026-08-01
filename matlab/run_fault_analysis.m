function FS = run_fault_analysis(savefigs, headless)
%RUN_FAULT_ANALYSIS  Fault & robustness study: console report + figures.
%
%   FS = RUN_FAULT_ANALYSIS()             show figures
%   FS = RUN_FAULT_ANALYSIS(true)         also save PNGs to matlab/figures/
%   FS = RUN_FAULT_ANALYSIS(true, true)   headless (no display available)
%
%   Figures:
%     Fig 5  traction cliff (exit velocity vs mu) + contamination scenarios
%     Fig 6  accuracy Monte Carlo scatter vs catch radius
%     Fig 7  sensitivity tornado - what actually moves the landing point
%     Fig 8  tyre thermal duty limit
%     Fig 9  battery sag -> achievable RPM (Kv sizing fault)
%     Fig 10 brake deceleration vs available stroke
%
%   See also CC_FAULT_STUDY, RUN_ALL.

    if nargin < 1, savefigs = false; end
    if nargin < 2, headless = false; end
    vis = 'on'; if headless, vis = 'off'; end

    P  = cooler_canner_params();
    R  = cooler_canner_model_v1(P);
    FS = cc_fault_study(P, R);
    F  = R.fw_friction;  S = R.shuttle;

    %% ---- console report ---------------------------------------------
    fprintf('\n=============== COOLER CANNER FAULT & ROBUSTNESS STUDY ===============\n');
    fprintf('1. TRACTION CLIFF\n');
    fprintf('   lock-up speed v_c   : %.2f m/s (RPM-set, mu-independent)\n', FS.v_c);
    fprintf('   locks up in         : %.3f m of %.2f m rail\n', FS.d_lock, P.L_rail);
    fprintf('   CRITICAL mu         : %.2f    friction margin: %.0f%%\n', ...
            FS.mu_crit, FS.margin_pct);
    for i = 1:numel(FS.scen_mu)
        fprintf('     %-22s mu=%.2f -> exit %5.2f m/s -> lands %5.2f m (%+.2f m)\n', ...
                FS.scen_name{i}, FS.scen_mu(i), FS.scen_v(i), FS.scen_land(i), FS.scen_err(i));
    end
    fprintf('\n   RAIL DESIGN TABLE - velocity-verify window (ms) before release\n');
    fprintf('   %-8s', 'rail|mu');
    fprintf('%9.2f', FS.rail_mu); fprintf('   g-load\n');
    for i = 1:numel(FS.rail_L)
        fprintf('   %-8.2f', FS.rail_L(i));
        fprintf('%9.1f', FS.rail_window(i,:));
        fprintf('   %5.1f g\n', FS.rail_g(i));
    end
    fprintf('   ^ at 0.60 m the window vanishes as soon as mu degrades - the check\n');
    fprintf('     disappears exactly when it is needed. 0.90 m keeps 21-41 ms.\n');

    fprintf('\n2. ACCURACY (Monte Carlo, n=%d)\n', P.mc_n);
    for i = 1:numel(FS.mc)
        m = FS.mc{i};
        fprintf('   %-32s median %.2f m | 95th %.2f m | <%.1fm %4.1f%% | <%.1fm %4.1f%%\n', ...
                FS.mc_name{i}, m.median, m.p95, P.catch_r, m.hit_rate*100, ...
                P.catch_r2, m.hit_rate2*100);
    end
    fprintf('   sensitivity (downrange effect):\n');
    for i = 1:numel(FS.sens_name)
        fprintf('     %-26s +/- %.2f m\n', FS.sens_name{i}, ...
                max(abs(FS.sens_hi(i)), abs(FS.sens_lo(i))));
    end

    fprintf('\n3. THERMAL DUTY LIMIT\n');
    fprintf('   slip energy %.0f J/shot -> %.0f J per wheel\n', F.slip_loss, F.slip_loss/P.n_fw);
    fprintf('   at design reload (%.0f s): dT = %.0f K\n', P.t_reload, FS.thermal.dT_at_reload);
    fprintf('   %.0f K limit reached at 1 shot / %.1f s\n', P.dT_limit, FS.thermal.period_limit);

    fprintf('\n4. BATTERY SAG / MOTOR Kv\n');
    fprintf('   flywheel needs %.0f RPM\n', FS.battery.rpm_needed);
    fprintf('   Kv sized at %.0f V -> falls short below %.0f%% SoC\n', ...
            P.V_kv_design, FS.battery.soc_fail);
    fprintf('   Kv sized at %.0f V -> meets speed across the whole discharge\n', P.V_batt_min);

    fprintf('\n5. BRAKE / FATIGUE\n');
    fprintf('   shuttle KE dumped per cycle : %.1f J (%.1f W avg at %.0f s reload)\n', ...
            FS.KE_shuttle, FS.brake_power_avg, P.t_reload);
    for s = [0.10 0.15 0.25]
        fprintf('   brake stroke %2.0f cm -> %5.0f g on the shuttle structure\n', ...
                s*100, R.v_exit^2/(2*s)/P.g);
    end
    fprintf('   DRY-FIRE (no can): exits %.2f m/s, %.0f%% MORE brake energy\n', ...
            FS.dryfire_v, FS.dryfire_extra_pct);
    fprintf('   -> size the brake for the dry-fire case, not the nominal one\n');
    fprintf('======================================================================\n\n');

    %% ---- Fig 5: traction cliff ---------------------------------------
    f5 = local_fig('Fault - Traction cliff', vis);
    mus = linspace(0.2, 1.0, 400);
    Tt  = cc_traction(mus, S.N_design, P, F);
    ylo = 5; yhi = ceil(max(Tt.v_exit)+0.5);
    % shade the sub-critical region FIRST so the curve always draws on top
    % (a solid light fill rather than FaceAlpha - some backends ignore alpha)
    patch([0.2 FS.mu_crit FS.mu_crit 0.2], [ylo ylo yhi yhi], [0.98 0.90 0.88], ...
          'EdgeColor','none', 'HandleVisibility','off');
    hold on; grid on;
    plot(mus, Tt.v_exit, 'LineWidth', 2.6, 'Color', [0.88 0.48 0.12], ...
         'DisplayName', 'shuttle exit velocity');
    plot([FS.mu_crit FS.mu_crit], [ylo yhi], '--', 'Color', [0.6 0.15 0.12], ...
         'LineWidth', 1.8, 'DisplayName', sprintf('critical mu = %.2f', FS.mu_crit));
    mk = {'o','s','d','^'};
    for i = 1:numel(FS.scen_mu)
        plot(FS.scen_mu(i), FS.scen_v(i), mk{i}, 'MarkerSize',9, 'LineWidth',1.8, ...
             'MarkerFaceColor','w', ...
             'DisplayName', sprintf('%s -> %.1f m', FS.scen_name{i}, FS.scen_land(i)));
    end
    xlim([0.2 1.0]); ylim([ylo yhi]);
    xlabel('drive-surface friction coefficient  mu'); ylabel('shuttle exit velocity (m/s)');
    title('Fig 5 - TRACTION CLIFF: flat = RPM-locked (robust), sloped = short throw');
    legend('Location','southeast');

    %% ---- Fig 6: Monte Carlo ------------------------------------------
    f6 = local_fig('Fault - Accuracy Monte Carlo', vis);
    for i = 1:numel(FS.mc)
        subplot(1,3,i);
        m = FS.mc{i};
        plot(m.dx, m.dz, '.', 'MarkerSize', 3, 'Color', [0.2 0.45 0.6]); hold on; grid on;
        local_circle(P.catch_r,  [0.18 0.49 0.20]);
        local_circle(P.catch_r2, [0.88 0.48 0.12]);
        plot(0,0,'k+','MarkerSize',12,'LineWidth',2);
        axis equal; xlim([-4 4]); ylim([-3 3]);
        xlabel('downrange error (m)');
        if i == 1, ylabel('lateral error (m)'); end
        title({FS.mc_name{i}, ...
               sprintf('median %.2f m | <%.1f m: %.0f%%', ...
                       m.median, P.catch_r, m.hit_rate*100)}, 'FontSize', 9);
    end

    %% ---- Fig 7: tornado ----------------------------------------------
    f7 = local_fig('Fault - Sensitivity tornado', vis);
    [~, ord] = sort(max(abs(FS.sens_hi), abs(FS.sens_lo)));
    barh(1:numel(ord), FS.sens_hi(ord), 0.55, 'FaceColor',[0.88 0.48 0.12]); hold on; grid on;
    barh(1:numel(ord), FS.sens_lo(ord), 0.55, 'FaceColor',[0.12 0.44 0.55]);
    set(gca, 'YTick', 1:numel(ord), 'YTickLabel', FS.sens_name(ord));
    xlabel('downrange landing error (m)');
    title('Fig 7 - EXIT VELOCITY dominates the accuracy budget');

    %% ---- Fig 8: thermal ----------------------------------------------
    f8 = local_fig('Fault - Thermal duty limit', vis);
    TH = FS.thermal;
    plot(1./TH.rates, TH.dT, 'LineWidth', 2.6, 'Color', [0.6 0.15 0.12]); hold on; grid on;
    plot([1 25], [P.dT_limit P.dT_limit], ':', 'Color',[0.6 0.15 0.12], 'LineWidth',1.5);
    plot([P.t_reload P.t_reload], [0 170], ':', 'Color', [0.4 0.4 0.4]);
    xlim([1 25]); ylim([0 170]);
    xlabel('time between launches (s)'); ylabel('tyre steady-state dT above ambient (K)');
    title('Fig 8 - THERMAL: rapid fire cooks the tyre, mu falls, cliff follows');

    %% ---- Fig 9: battery sag -------------------------------------------
    f9 = local_fig('Fault - Battery sag', vis);
    B = FS.battery; B2 = FS.battery_fixed;
    plot(B.soc,  B.rpm_max,  'LineWidth',2.6, 'Color',[0.6 0.15 0.12], ...
         'DisplayName', sprintf('Kv sized at %.0f V (nominal)', P.V_kv_design)); hold on; grid on;
    plot(B2.soc, B2.rpm_max, 'LineWidth',2.6, 'Color',[0.18 0.49 0.20], ...
         'DisplayName', sprintf('Kv sized at %.0f V (min pack)', P.V_batt_min));
    plot([0 100], [B.rpm_needed B.rpm_needed], 'k--', 'LineWidth',1.8, ...
         'DisplayName', sprintf('required %.0f RPM', B.rpm_needed));
    xlabel('battery state of charge (%)'); ylabel('achievable flywheel speed (RPM)');
    ylim([0 B.rpm_needed*1.8]);
    title('Fig 9 - ELECTRICAL FAULT: size motor Kv at MINIMUM pack voltage');
    legend('Location','southeast');

    %% ---- Fig 10: brake -------------------------------------------------
    f10 = local_fig('Fault - Brake / fatigue', vis);
    plot(FS.brake_stroke*100, FS.brake_decel_g, 'LineWidth',2.8, 'Color',[0.88 0.48 0.12]);
    grid on; ylim([0 260]);
    xlabel('brake stroke available (cm)'); ylabel('shuttle deceleration (g)');
    title(sprintf('Fig 10 - %.0f J dumped every cycle; short stroke = brutal g', FS.KE_shuttle));

    if savefigs
        local_save({f5,f6,f7,f8,f9,f10}, ...
            {'m_fig5_traction_cliff','m_fig6_montecarlo','m_fig7_tornado', ...
             'm_fig8_thermal','m_fig9_battery_sag','m_fig10_brake'});
    end
end

% ---------------------------------------------------------------------
function f = local_fig(name, vis)
    if nargin < 2 || isempty(vis), vis = 'on'; end
    f = figure('Name', name, 'Color', 'w', 'Position', [100 100 1000 600], ...
               'Visible', vis);
end

function local_circle(r, col)
    th = linspace(0, 2*pi, 120);
    plot(r*cos(th), r*sin(th), '--', 'Color', col, 'LineWidth', 1.8, ...
         'HandleVisibility','off');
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
