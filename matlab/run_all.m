function out = run_all(savefigs, headless)
%RUN_ALL  Cooler Canner - run the entire MATLAB model. START HERE.
%
%   run_all             run everything, show figures
%   run_all(true)       also save PNGs into matlab/figures/
%   run_all(true,true)  headless: no display needed (servers / CI)
%
%   Executes, in order:
%     1. CC_VERIFY             regression check against the Python engine
%     2. RUN_COOLER_CANNER_V1  the V1 chain + 4 figures
%     3. RUN_FAULT_ANALYSIS    the 5 fault studies + 6 figures
%
%   Everything is driven from COOLER_CANNER_PARAMS - edit that one file and
%   re-run. Base MATLAB only: no toolboxes, so this works on MATLAB Online
%   and MATLAB Mobile (iPad) as well as desktop.
%
%   Returns a struct with .verify_ok, .R (V1 results), .FS (fault results).

    if nargin < 1, savefigs = false; end
    if nargin < 2, headless = false; end

    % make sure this folder is on the path even if called from elsewhere
    here = fileparts(mfilename('fullpath'));
    if ~isempty(here) && isempty(strfind(path, here)) %#ok<STREMP>
        addpath(here);
    end

    t0 = tic;
    fprintf('\n');
    fprintf('##################################################################\n');
    fprintf('#  COOLER CANNER - full MATLAB model run                         #\n');
    fprintf('##################################################################\n');

    out.verify_ok = cc_verify(true);

    out.R  = run_cooler_canner_v1(savefigs, headless);
    out.FS = run_fault_analysis(savefigs, headless);

    fprintf('##################################################################\n');
    if out.verify_ok
        fprintf('#  DONE in %5.1f s - model verified against the Python engine.    #\n', toc(t0));
    else
        fprintf('#  DONE in %5.1f s - *** VERIFICATION FAILED, see table above *** #\n', toc(t0));
    end
    fprintf('#  Edit cooler_canner_params.m and re-run to explore the design.  #\n');
    fprintf('##################################################################\n\n');
end
