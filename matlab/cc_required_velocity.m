function [v0, v_vac] = cc_required_velocity(target_dist, theta_deg, P, CdA)
%CC_REQUIRED_VELOCITY  Launch speed needed to reach the recipient.
%
%   [v0, v_vac] = CC_REQUIRED_VELOCITY(target_dist, theta_deg, P, CdA)
%
%   Solves the inverse trajectory problem: what launch speed puts the can at
%   (target_dist, P.h_target) on the descending branch, including quadratic
%   drag. v_vac is the closed-form drag-free reference, used both as a sanity
%   check and to bracket the root (drag only ever RAISES the requirement).
%
%   Range is monotonic in v0, so a bracketed FZERO is robust here.
%
%   See also CC_PROJECTILE.

    if nargin < 4 || isempty(CdA), CdA = P.CdA_axial; end

    v_vac = cc_vacuum_velocity(target_dist, theta_deg, P);

    f  = @(v) cc_projectile(v, theta_deg, P, CdA) - target_dist;

    vg = v_vac;
    if ~isfinite(vg), vg = sqrt(target_dist*P.g); end
    lo = 0.6*vg;  hi = 1.20*vg;

    % expand the bracket until f(lo)<0 (undershoot) and f(hi)>0 (overshoot)
    flo = f(lo);
    for k = 1:14
        if isfinite(flo) && flo < 0, break; end
        lo = lo*0.8;  flo = f(lo);
    end
    fhi = f(hi);
    for k = 1:14
        if isfinite(fhi) && fhi > 0, break; end
        hi = hi*1.25; fhi = f(hi);
    end

    if ~isfinite(flo) || ~isfinite(fhi) || flo*fhi > 0
        v0 = NaN; return
    end
    v0 = fzero(f, [lo hi]);
end
