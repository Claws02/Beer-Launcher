function ok = cc_verify(verbose)
%CC_VERIFY  Regression harness: MATLAB model vs. the verified Python engine.
%
%   ok = CC_VERIFY()  runs the model and compares every headline quantity
%   against golden values produced by python/cooler_canner_sim.py and
%   python/fault_analysis.py (which were executed and whose energy balance
%   closes to 0.00 J). Prints a PASS/FAIL table and returns a logical.
%
%   WHY THIS EXISTS
%   The report (Sec. 29) warns against divergent parallel models. Three
%   implementations now exist - Python, MATLAB, and the browser console - so
%   there must be an automatic check that they still agree. Run this after
%   ANY change to the model.
%
%   Tolerances are relative and deliberately tight (0.5%) except where a
%   different integrator is expected to differ slightly.
%
%   See also COOLER_CANNER_MODEL_V1, CC_FAULT_STUDY.

    if nargin < 1, verbose = true; end

    P = cooler_canner_params();
    R = cooler_canner_model_v1(P);
    S = R.shuttle;  Ff = R.fw_friction;  Fp = R.fw_positive;  M = R.motor_friction;

    % ---- golden values from the executed Python engines ----------------
    %  name                       matlab value        golden        tol(rel)
    T = {
      'v_exit  (launch velocity)',   R.v_exit,           10.270739,   0.005
      'v_arrival',                   R.v_arr,             9.718637,   0.005
      'shuttle accel a',             S.a,                87.906736,   0.005
      'shuttle g-load',              S.g_load,            8.960931,   0.005
      'N_req per wheel',             S.N_req,            50.438423,   0.005
      'KE_move',                     S.KE_move,          51.161720,   0.005
      'flywheel eta (friction)',     Ff.eta,              0.444444,   0.001
      'flywheel dE released',        Ff.dE_fw,          115.756180,   0.005
      'flywheel I_total',            Ff.I_total,          0.03901650, 0.005
      'flywheel rpm0',               Ff.rpm0,          1225.979180,   0.005
      'flywheel rim speed',          Ff.v_surf0,         12.838424,   0.005
      'flywheel mass per wheel',     Ff.m_disk_each,      3.901650,   0.005
      'positive-drive I_total',      Fp.I_total,          0.02040078, 0.005
      'elec energy per launch',      M.E_elec_cycle,    137.021994,   0.005
      'recharge power',              M.P_recharge_el,    46.255498,   0.005
      'battery current',             M.I_batt,            1.284875,   0.005
      'launches per charge',         M.launches,       9458.335596,   0.005
    };

    FS = cc_fault_study(P, R);
    T2 = {
      'lock-up speed v_c',           FS.v_c,             10.282150,   0.005
      'critical mu',                 FS.mu_crit,          0.682137,   0.010
      'tyre duty rate limit',        FS.thermal.rate_limit, 0.689749, 0.020
      'battery soc_fail (%)',        FS.battery.soc_fail,54.271357,   0.020
      'shuttle brake KE',            FS.KE_shuttle,      31.646425,   0.005
      'land @ mu=0.85',              FS.scen_land(1),    10.0222,     0.010
      'land @ mu=0.60',              FS.scen_land(2),     8.8230,     0.010
      'land @ mu=0.45',              FS.scen_land(3),     6.5899,     0.010
      'land @ mu=0.30',              FS.scen_land(4),     4.3208,     0.010
    };
    T = [T; T2];

    n = size(T,1);
    pass = true(n,1);
    if verbose
        fprintf('\n');
        fprintf('=================================================================================\n');
        fprintf(' CC_VERIFY - MATLAB model vs. verified Python engine\n');
        fprintf('=================================================================================\n');
        fprintf(' %-28s %14s %14s %9s  %s\n','quantity','MATLAB','golden','rel err','');
        fprintf('---------------------------------------------------------------------------------\n');
    end
    for i = 1:n
        val = T{i,2};  gold = T{i,3};  tol = T{i,4};
        if gold == 0
            rel = abs(val);
        else
            rel = abs(val-gold)/abs(gold);
        end
        pass(i) = isfinite(val) && rel <= tol;
        if verbose
            if pass(i), mark = 'PASS'; else, mark = '**FAIL**'; end
            fprintf(' %-28s %14.6f %14.6f %8.3f%%  %s\n', ...
                    T{i,1}, val, gold, rel*100, mark);
        end
    end

    % ---- structural self-checks (not vs Python) -------------------------
    extra = {
      'energy balance residual ~ 0', abs(R.energy_residual) < 1e-9
      'friction eta <= 0.5 (clutch)', Ff.eta <= 0.5 + 1e-12
      'positive drive beats friction', Fp.I_total < Ff.I_total
      'lock-up within rail at nominal', FS.d_lock <= P.L_rail
      'verify window collapses at mu_crit', FS.rail_window(1,2) < 1.0
      'rail 0.9 m restores window',    FS.rail_window(3,3) > 15
    };
    if verbose
        fprintf('---------------------------------------------------------------------------------\n');
    end
    for i = 1:size(extra,1)
        c = extra{i,2};
        pass(end+1) = c;
        if verbose
            if c, mark='PASS'; else, mark='**FAIL**'; end
            fprintf(' %-58s %s\n', extra{i,1}, mark);
        end
    end

    ok = all(pass);
    if verbose
        fprintf('=================================================================================\n');
        if ok
            fprintf(' RESULT: ALL %d CHECKS PASSED - MATLAB agrees with the Python engine.\n', numel(pass));
        else
            fprintf(' RESULT: %d of %d CHECKS FAILED.\n', sum(~pass), numel(pass));
        end
        fprintf('=================================================================================\n\n');
    end
end
