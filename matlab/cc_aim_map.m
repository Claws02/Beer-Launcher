function aim = cc_aim_map(P, dists)
%CC_AIM_MAP  Controller's aiming table: distance -> commanded launch speed.
%
%   aim = CC_AIM_MAP(P, dists)
%
%   This is what the real launcher would store: the NOMINAL inverse solution
%   (nominal drag, nominal mass, no wind). The Monte Carlo aims with this and
%   then flies with true parameters, so any error in the table shows up as a
%   miss - exactly as it would in the field.
%
%   Cached in a persistent variable because the inverse solve costs ~40 ode45
%   runs and CC_MONTE_CARLO is called repeatedly.
%
%   Fields: aim.dist, aim.v0.
%
%   See also CC_REQUIRED_VELOCITY, CC_MONTE_CARLO.

    persistent CACHE CKEY

    if nargin < 2 || isempty(dists)
        dists = linspace(3, 22, 40);
    end

    key = sprintf('%g_%g_%g_%g_%g_%g', P.launch_angle, P.h_launch, ...
                  P.h_target, P.CdA_axial, P.m_can, numel(dists));
    if ~isempty(CKEY) && strcmp(CKEY, key)
        aim = CACHE; return
    end

    v0 = zeros(size(dists));
    for i = 1:numel(dists)
        v0(i) = cc_required_velocity(dists(i), P.launch_angle, P);
    end

    aim.dist = dists;
    aim.v0   = v0;

    CACHE = aim;  CKEY = key;
end
