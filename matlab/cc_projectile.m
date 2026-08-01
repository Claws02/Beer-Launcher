function [R, T] = cc_projectile(v0, theta_deg, P, CdA, wind_x)
%CC_PROJECTILE  2-D point-mass flight of the can with quadratic drag.
%
%   [R, T] = CC_PROJECTILE(v0, theta_deg, P, CdA, wind_x)
%
%   Inputs
%     v0        launch speed                              [m/s]
%     theta_deg launch elevation angle                    [deg]
%     P         parameter struct (COOLER_CANNER_PARAMS)
%     CdA       drag area Cd*A (default P.CdA_axial)      [m^2]
%     wind_x    headwind(-)/tailwind(+) component, opt    [m/s]
%
%   Outputs
%     R  scalar: horizontal distance at which the DESCENDING trajectory
%        crosses the recipient's catch height P.h_target. NaN if it never
%        gets there.
%     T  struct with the full trace: T.t, T.x, T.y, T.v (speed),
%        T.v_arrival (speed at the catch point), T.apex.
%
%   Drag acts on the AIR-RELATIVE velocity, so wind is handled correctly.
%
%   See also CC_REQUIRED_VELOCITY, COOLER_CANNER_MODEL_V1.

    if nargin < 4 || isempty(CdA),    CdA = P.CdA_axial; end
    if nargin < 5 || isempty(wind_x), wind_x = 0.0;      end

    th = theta_deg*pi/180;
    k  = 0.5*P.rho_air*CdA/P.m_can;      % drag accel coefficient

    % stop integrating 3 m below the muzzle
    opt = odeset('RelTol',1e-7,'AbsTol',1e-9,'MaxStep',0.01, ...
                 'Events',@(t,s) local_stop(t,s,P));
    s0  = [0; P.h_launch; v0*cos(th); v0*sin(th)];
    sol = ode45(@(t,s) local_rhs(t,s,k,P.g,wind_x), [0 8], s0, opt);

    T.t = sol.x(:);
    T.x = sol.y(1,:).';
    T.y = sol.y(2,:).';
    T.v = hypot(sol.y(3,:), sol.y(4,:)).';
    vy  = sol.y(4,:).';

    % ---- find the descending crossing of the catch height ------------
    [~, apex] = max(T.y);
    T.apex = apex;
    R = NaN;  T.v_arrival = NaN;  T.t_flight = NaN;
    ht = P.h_target;
    for i = apex:numel(T.y)-1
        if (T.y(i)-ht)*(T.y(i+1)-ht) <= 0 && vy(i+1) <= 0
            f = (T.y(i)-ht)/(T.y(i)-T.y(i+1)+1e-12);
            R          = T.x(i) + f*(T.x(i+1)-T.x(i));
            T.v_arrival= T.v(i) + f*(T.v(i+1)-T.v(i));
            T.t_flight = T.t(i) + f*(T.t(i+1)-T.t(i));
            return
        end
    end
end

% ---------------------------------------------------------------------
function ds = local_rhs(~, s, k, g, wind_x)
    vrx = s(3) - wind_x;      % air-relative horizontal velocity
    vry = s(4);
    vr  = hypot(vrx, vry);
    ds  = [ s(3);
            s(4);
           -k*vr*vrx;
           -g - k*vr*vry ];
end

function [val, isterm, dir] = local_stop(~, s, P)
    val    = s(2) - (P.h_launch - 3.0);
    isterm = 1;
    dir    = -1;
end
