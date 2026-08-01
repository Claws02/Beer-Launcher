function [X, Z, hit] = cc_flight_vec(v0, th_deg, az_deg, CdA, m_can, wx, wz, P, dt, tmax)
%CC_FLIGHT_VEC  Vectorised 3-D flight for many samples at once (Monte Carlo).
%
%   [X, Z, hit] = CC_FLIGHT_VEC(v0, th_deg, az_deg, CdA, m_can, wx, wz, P)
%
%   Fixed-step RK4 propagating ALL samples simultaneously - CC_PROJECTILE
%   (ode45) is accurate but far too slow for thousands of runs. Every input
%   may be a column vector of length n or a scalar (broadcast).
%
%     X, Z : downrange / lateral position where each sample crosses the
%            catch height P.h_target on the DESCENDING branch (NaN if never)
%     hit  : logical, true where a valid crossing was found
%
%   Drag acts on the AIR-RELATIVE velocity, so wx (head/tail) and wz (cross)
%   winds are handled properly rather than as a post-hoc offset.
%
%   Verified against CC_PROJECTILE at the design point (agrees to <1 cm).
%
%   See also CC_MONTE_CARLO, CC_PROJECTILE.

    if nargin < 9  || isempty(dt),   dt   = 0.004; end
    if nargin < 10 || isempty(tmax), tmax = 4.0;   end

    n  = max([numel(v0) numel(th_deg) numel(az_deg) numel(CdA) ...
              numel(m_can) numel(wx) numel(wz)]);
    ex = @(q) q(:) .* ones(n,1);          % broadcast helper

    v0 = ex(v0);  th = ex(th_deg)*pi/180;  az = ex(az_deg)*pi/180;
    CdA= ex(CdA); mc = ex(m_can);  wx = ex(wx);  wz = ex(wz);

    k = 0.5*P.rho_air*CdA./mc;            % per-sample drag coefficient

    x  = zeros(n,1);  z = zeros(n,1);  y = P.h_launch*ones(n,1);
    vx = v0.*cos(th).*cos(az);
    vz = v0.*cos(th).*sin(az);
    vy = v0.*sin(th);

    X = NaN(n,1); Z = NaN(n,1); done = false(n,1);
    ht = P.h_target;

    nsteps = round(tmax/dt);
    for i = 1:nsteps
        yp = y; xp = x; zp = z;

        [a1x,a1y,a1z] = local_acc(vx,        vy,        vz,        k,wx,wz,P.g);
        [a2x,a2y,a2z] = local_acc(vx+dt/2*a1x, vy+dt/2*a1y, vz+dt/2*a1z, k,wx,wz,P.g);
        [a3x,a3y,a3z] = local_acc(vx+dt/2*a2x, vy+dt/2*a2y, vz+dt/2*a2z, k,wx,wz,P.g);
        [a4x,a4y,a4z] = local_acc(vx+dt*a3x,   vy+dt*a3y,   vz+dt*a3z,   k,wx,wz,P.g);

        % positions advance on the RK4-averaged velocity
        x = x + dt/6*( (vx) + 2*(vx+dt/2*a1x) + 2*(vx+dt/2*a2x) + (vx+dt*a3x) );
        y = y + dt/6*( (vy) + 2*(vy+dt/2*a1y) + 2*(vy+dt/2*a2y) + (vy+dt*a3y) );
        z = z + dt/6*( (vz) + 2*(vz+dt/2*a1z) + 2*(vz+dt/2*a2z) + (vz+dt*a3z) );

        vy_prev = vy;
        vx = vx + dt/6*(a1x + 2*a2x + 2*a3x + a4x);
        vy = vy + dt/6*(a1y + 2*a2y + 2*a3y + a4y);
        vz = vz + dt/6*(a1z + 2*a2z + 2*a3z + a4z);

        cross = ~done & (yp > ht) & (y <= ht) & (vy_prev < 0);
        if any(cross)
            f = (yp(cross)-ht) ./ (yp(cross)-y(cross)+1e-12);
            X(cross) = xp(cross) + f.*(x(cross)-xp(cross));
            Z(cross) = zp(cross) + f.*(z(cross)-zp(cross));
            done = done | cross;
        end
        if all(done), break; end
    end
    hit = done;
end

% ---------------------------------------------------------------------
function [ax,ay,az] = local_acc(vx,vy,vz,k,wx,wz,g)
    rx = vx - wx;              % air-relative velocity
    ry = vy;
    rz = vz - wz;
    s  = sqrt(rx.^2 + ry.^2 + rz.^2);
    ax = -k.*s.*rx;
    ay = -g - k.*s.*ry;
    az = -k.*s.*rz;
end
