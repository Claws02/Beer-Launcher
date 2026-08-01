function v = cc_vacuum_velocity(R, theta_deg, P)
%CC_VACUUM_VELOCITY  Closed-form drag-free launch speed (reference/bracket).
%
%   v = CC_VACUUM_VELOCITY(R, theta_deg, P)
%
%   From the projectile equation with a launch/target height difference dh:
%
%       dh = R*tan(th) - g*R^2 / (2*v^2*cos^2(th))
%   =>  v  = sqrt( g*R^2 / (2*cos^2(th)*(R*tan(th) - dh)) )
%
%   Returns NaN when the geometry is unreachable at that angle.

    th = theta_deg*pi/180;
    dh = P.h_target - P.h_launch;
    den = 2*cos(th)^2*(R*tan(th) - dh);
    if den <= 0
        v = NaN;
    else
        v = sqrt(P.g*R^2/den);
    end
end
