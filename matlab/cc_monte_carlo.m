function MC = cc_monte_carlo(P, F, opts)
%CC_MONTE_CARLO  Accuracy error budget: will it land in someone's hands?
%
%   MC = CC_MONTE_CARLO(P, F, opts)
%     opts.sig_wind    wind std dev [m/s]      (default P.sig_wind)
%     opts.closed_loop true -> shuttle-encoder velocity trim (removes drive
%                      slip / traction-cliff exposure)      (default false)
%     opts.wind_sensed true -> anemometer removes ~70% of wind (default false)
%     opts.n           samples                 (default P.mc_n)
%
%   STRUCTURE (this is what makes it an error budget rather than a guess):
%   the machine AIMS using its ESTIMATE of the target and NOMINAL physics;
%   the can then FLIES with the TRUE parameters and real wind. The miss is
%   the difference. Aiming with truth would hide exactly the errors we care about.
%
%   Error sources: UWB range+bearing, drive mu and preload (via CC_TRACTION,
%   so the traction cliff is included), RPM/release control, elevation and
%   azimuth pointing, can mass, drag coefficient with a tumbling fraction,
%   and head/cross wind.
%
%   Fields: dx, dz, miss, median, p95, hit_rate (within P.catch_r),
%           hit_rate2 (within P.catch_r2), n_valid.
%
%   See also CC_FLIGHT_VEC, CC_TRACTION, CC_AIM_MAP.

    if nargin < 3, opts = struct(); end
    if ~isfield(opts,'sig_wind'),    opts.sig_wind    = P.sig_wind; end
    if ~isfield(opts,'closed_loop'), opts.closed_loop = false;      end
    if ~isfield(opts,'wind_sensed'), opts.wind_sensed = false;      end
    if ~isfield(opts,'n'),           opts.n           = P.mc_n;     end

    n  = opts.n;
    D  = P.target_dist;
    S  = cc_shuttle(cc_required_velocity(D, P.launch_angle, P), P);

    % ---- aiming: commanded speed from the ESTIMATED distance -----------
    aim   = cc_aim_map(P);
    e_rng = P.sig_uwb_rng * randn(n,1);
    e_brg = (P.sig_uwb_brg*pi/180) * randn(n,1);
    D_est = D + e_rng;
    v_cmd = interp1(aim.dist, aim.v0, D_est, 'linear', 'extrap');
    az_cmd= e_brg*180/pi;

    % ---- true exit velocity --------------------------------------------
    if opts.closed_loop
        v_err = 0.004*randn(n,1);                    % encoder-trimmed: 0.4%
    else
        mu_t = max(min(P.mu_wheel + P.sig_mu*randn(n,1), 1.2), 0.15);
        N_t  = S.N_design .* (1 + P.sig_N*randn(n,1));
        Tt   = cc_traction(mu_t, N_t, P, F);          % traction-cliff exposure
        v_err= Tt.v_exit/Tt.v_c - 1;
        v_err= v_err + 0.010*randn(n,1);              % RPM ctrl + release loss
    end
    v_true = v_cmd .* (1 + v_err);

    % ---- pointing, can and aero variability -----------------------------
    th_t = P.launch_angle + P.sig_elev*randn(n,1);
    az_t = az_cmd         + P.sig_azim*randn(n,1);
    m_t  = max(min(P.m_can + P.sig_mcan*randn(n,1), 0.45), 0.30);

    tumble = rand(n,1) < P.p_tumble;
    CdA_t  = (~tumble) .* ((P.Cd_axial  + P.sig_Cd*randn(n,1)) * P.A_axial) + ...
             ( tumble) .* ((P.Cd_tumble + 0.12   *randn(n,1)) * P.A_tumble);

    % ---- wind ------------------------------------------------------------
    wx = opts.sig_wind*randn(n,1);
    wz = opts.sig_wind*randn(n,1);
    if opts.wind_sensed
        wx = wx*0.30;  wz = wz*0.30;      % residual after compensation
    end

    % ---- fly -------------------------------------------------------------
    [X, Z, hit] = cc_flight_vec(v_true, th_t, az_t, CdA_t, m_t, wx, wz, P);

    MC.dx   = X(hit) - D;
    MC.dz   = Z(hit);
    MC.miss = hypot(MC.dx, MC.dz);
    MC.n_valid = sum(hit);

    MC.median   = median(MC.miss);
    MC.p95      = local_prctile(MC.miss, 95);
    MC.hit_rate = mean(MC.miss < P.catch_r);
    MC.hit_rate2= mean(MC.miss < P.catch_r2);
    MC.opts     = opts;
end

% ---------------------------------------------------------------------
function v = local_prctile(x, p)
%LOCAL_PRCTILE  Percentile without the Statistics Toolbox.
    x = sort(x(:));
    if isempty(x), v = NaN; return; end
    idx = (p/100)*(numel(x)-1) + 1;
    lo  = floor(idx); hi = ceil(idx);
    if lo == hi
        v = x(lo);
    else
        v = x(lo) + (idx-lo)*(x(hi)-x(lo));
    end
end
