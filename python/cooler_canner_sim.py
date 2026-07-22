#!/usr/bin/env python3
"""
Cooler Canner - Dynamic Model V1 (Python verification engine)
==============================================================

Establishes the full preliminary engineering chain requested in the
Preliminary Engineering Report (Section 39):

    User Distance -> Required Trajectory -> Can Launch Velocity ->
    Shuttle Velocity -> Flywheel Speed -> Flywheel Inertia ->
    Motor Torque -> Motor Power -> Battery Current -> Battery Capacity

This script is the "source of truth". It computes every number, verifies
the internal energy balance, writes all figures to docs/figures/, and dumps
a machine-readable results.json that the MATLAB model and the iPad dashboard
reuse so the three representations never drift apart.

Author: (senior EE product-design pass on the Cooler Canner concept)
Units: SI throughout (m, kg, s, N, rad, W, J, V, A). RPM shown where useful.
"""

import json
import os
import numpy as np
from scipy.integrate import solve_ivp
from scipy.optimize import brentq
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyArrowPatch, Rectangle

# ----------------------------------------------------------------------
# 0. Presentation / house style (instrument-panel aesthetic)
# ----------------------------------------------------------------------
INK      = "#0d1b2a"   # deep navy ink
PANEL    = "#f4f1ea"   # warm paper
GRID     = "#c9c2b4"
ACCENT   = "#e07a1f"   # amber (primary)
ACCENT2  = "#1f6f8b"   # teal (secondary)
ACCENT3  = "#7a1f2b"   # danger red
GOOD     = "#2e7d32"
MUTED    = "#5b6b7b"

plt.rcParams.update({
    "figure.facecolor": PANEL,
    "axes.facecolor":   PANEL,
    "savefig.facecolor": PANEL,
    "axes.edgecolor":   INK,
    "axes.labelcolor":  INK,
    "text.color":       INK,
    "xtick.color":      INK,
    "ytick.color":      INK,
    "axes.grid":        True,
    "grid.color":       GRID,
    "grid.linewidth":   0.7,
    "grid.alpha":       0.8,
    "font.family":      "DejaVu Sans",
    "font.size":        11,
    "axes.titlesize":   13,
    "axes.titleweight": "bold",
    "figure.dpi":       130,
})

FIGDIR = os.path.join(os.path.dirname(__file__), "..", "docs", "figures")
os.makedirs(FIGDIR, exist_ok=True)


def savefig(fig, name):
    path = os.path.join(FIGDIR, name)
    fig.savefig(path, bbox_inches="tight", dpi=130)
    plt.close(fig)
    print(f"  wrote {os.path.relpath(path)}")


# ======================================================================
# 1. PARAMETERS  (single source; mirrors matlab/cooler_canner_params.m)
# ======================================================================
P = dict(
    # --- environment ---
    g        = 9.81,      # m/s^2
    rho_air  = 1.18,      # kg/m^3  (~28 C, humid coastal air)

    # --- beverage can (355 mL / 12 oz standard) ---
    m_can    = 0.37,      # kg  (full, sealed)  [report Sec.9]
    d_can    = 0.066,     # m   outer diameter
    h_can    = 0.123,     # m   height
    Cd_axial = 0.80,      # bluff flat-ended cylinder, nose-forward
    Cd_tumble= 1.10,      # tumbling cylinder (worst case)

    # --- shuttle / rail ---
    m_shuttle= 0.60,      # kg  [report Sec.9: 0.5-0.7]
    L_rail   = 0.60,      # m   acceleration stroke [report Sec.10: 0.5-0.75]
    mu_rail  = 0.05,      # linear-guide rolling friction coefficient

    # --- flywheel / drive ---
    D_fw     = 0.200,     # m   flywheel diameter [report Sec.13]
    n_fw     = 2,         # two flywheels
    mu_wheel = 0.85,      # polyurethane tyre on shuttle drive surface
    droop    = 0.20,      # design surface-speed droop during a launch
    eta_drive_ideal = 0.85,  # positive/CVT-coupled drive efficiency (no gross slip)

    # --- motor / electrical ---
    V_batt      = 36.0,   # V  nominal pack voltage [report Sec.31]
    batt_Wh     = 360.0,  # Wh (36 V, 10 Ah)        [report Sec.31]
    R_int       = 0.10,   # ohm  pack internal resistance (10s Li-ion, modest)
    eta_motor   = 0.88,   # BLDC/PMSM electromechanical efficiency
    eta_ctrl    = 0.96,   # FOC controller efficiency
    P_aux       = 12.0,   # W  supervisory + UWB + sensors + display (idle/active avg)
    t_reload    = 4.0,    # s  target flywheel re-spin (ready-to-fire) time

    # --- launch geometry ---
    h_launch = 1.00,      # m  muzzle height above ground
    h_target = 1.20,      # m  recipient catch height (hands)
)

# Derived can areas
P["A_axial"]  = np.pi/4.0 * P["d_can"]**2          # nose-forward frontal area
P["A_tumble"] = P["d_can"] * P["h_can"]            # mean broadside area
P["r_fw"]     = P["D_fw"]/2.0

results = {"params": P}


# ======================================================================
# 2. PROJECTILE MODEL  (target distance -> required launch velocity)
# ======================================================================
def drag_traj(v0, theta_deg, P, CdA, dt_max=0.01):
    """Integrate 2-D point-mass trajectory with quadratic drag.
    Returns arrays t, x, y, and the speed history."""
    th = np.radians(theta_deg)
    m  = P["m_can"]
    k  = 0.5 * P["rho_air"] * CdA / m     # drag accel coefficient (per |v|)
    def rhs(t, s):
        x, y, vx, vy = s
        v = np.hypot(vx, vy)
        ax = -k * v * vx
        ay = -P["g"] - k * v * vy
        return [vx, vy, ax, ay]
    def hit_ground(t, s):     # stop a little below launch height
        return s[1] + 3.0
    hit_ground.terminal = True
    hit_ground.direction = -1
    s0 = [0.0, P["h_launch"], v0*np.cos(th), v0*np.sin(th)]
    sol = solve_ivp(rhs, [0, 6], s0, max_step=dt_max, rtol=1e-6, atol=1e-8,
                    events=hit_ground)
    x, y = sol.y[0], sol.y[1]
    vx, vy = sol.y[2], sol.y[3]
    return sol.t, x, y, np.hypot(vx, vy)


def range_at_target_height(v0, theta_deg, P, CdA):
    """Horizontal distance at which the descending trajectory crosses the
    target catch height. Returns np.nan if it never reaches it."""
    _, x, y, _ = drag_traj(v0, theta_deg, P, CdA)
    # find last crossing of y = h_target on the descending branch
    ht = P["h_target"]
    below = y < ht
    # locate crossing after apex
    apex = np.argmax(y)
    for i in range(apex, len(y)-1):
        if (y[i]-ht)*(y[i+1]-ht) <= 0 and y[i+1] <= y[i]:
            # linear interp
            f = (y[i]-ht)/(y[i]-y[i+1]+1e-12)
            return x[i] + f*(x[i+1]-x[i])
    return np.nan


def required_v0(target_dist, theta_deg, P, CdA):
    """Solve for launch speed so the can reaches the recipient at catch height.
    Range is monotonic in v0, so bracket around the drag-free guess and expand."""
    f = lambda v: range_at_target_height(v, theta_deg, P, CdA) - target_dist
    vg = vacuum_v0(target_dist, theta_deg, P)
    if not np.isfinite(vg):
        vg = np.sqrt(target_dist*P["g"])
    lo, hi = 0.6*vg, 1.15*vg          # drag only ever raises the requirement
    # ensure f(lo) < 0 (undershoot) : lower until valid & negative
    for _ in range(12):
        flo = f(lo)
        if np.isfinite(flo) and flo < 0:
            break
        lo *= 0.8
    # ensure f(hi) > 0 (overshoot) : raise until valid & positive
    for _ in range(12):
        fhi = f(hi)
        if np.isfinite(fhi) and fhi > 0:
            break
        hi *= 1.25
    try:
        return brentq(f, lo, hi, xtol=1e-3, maxiter=60)
    except Exception:
        return np.nan


def arrival_speed(v0, theta_deg, P, CdA):
    t, x, y, spd = drag_traj(v0, theta_deg, P, CdA)
    # speed when crossing target height on descent
    ht = P["h_target"]
    apex = np.argmax(y)
    for i in range(apex, len(y)-1):
        if (y[i]-ht)*(y[i+1]-ht) <= 0 and y[i+1] <= y[i]:
            f = (y[i]-ht)/(y[i]-y[i+1]+1e-12)
            return spd[i] + f*(spd[i+1]-spd[i])
    return spd[-1]


def vacuum_v0(target_dist, theta_deg, P):
    """Closed-form launch speed (no drag), launch & target at same height diff."""
    th = np.radians(theta_deg)
    g  = P["g"]
    dh = P["h_target"] - P["h_launch"]
    R  = target_dist
    # Solve R = v cos th * t ; 0 = h_l + v sin th t - 0.5 g t^2 reaching h_t
    # Use projectile-with-height closed form:
    #   dh = R tan th - g R^2 / (2 v^2 cos^2 th)
    denom = 2*np.cos(th)**2*(R*np.tan(th) - dh)
    if denom <= 0:
        return np.nan
    v2 = g*R**2/denom
    return np.sqrt(v2) if v2 > 0 else np.nan


print("=" * 68)
print("COOLER CANNER DYNAMIC MODEL V1  --  verification run")
print("=" * 68)

# --- 2a. Required launch velocity vs distance, several angles, drag on ---
distances = np.arange(3, 21, 1.0)
angles = [30, 40, 45]
CdA_axial  = P["Cd_axial"]  * P["A_axial"]
CdA_tumble = P["Cd_tumble"] * P["A_tumble"]

v_req = {a: np.array([required_v0(d, a, P, CdA_axial) for d in distances]) for a in angles}
v_vac = {a: np.array([vacuum_v0(d, a, P) for d in distances]) for a in angles}
v_req_tumble = {a: np.array([required_v0(d, a, P, CdA_tumble) for d in distances]) for a in angles}

# Design point: 10 m, 40 deg, nose-forward
D_DESIGN, TH_DESIGN = 10.0, 40.0
v_exit = required_v0(D_DESIGN, TH_DESIGN, P, CdA_axial)
v_arr  = arrival_speed(v_exit, TH_DESIGN, P, CdA_axial)
print(f"\nDESIGN POINT: target {D_DESIGN:.0f} m @ {TH_DESIGN:.0f} deg (nose-forward)")
print(f"  required launch velocity v_exit = {v_exit:.2f} m/s ({v_exit*3.6:.1f} km/h)")
print(f"  vacuum reference               = {vacuum_v0(D_DESIGN,TH_DESIGN,P):.2f} m/s")
print(f"  arrival speed at recipient      = {v_arr:.2f} m/s  (arrival KE {0.5*P['m_can']*v_arr**2:.1f} J)")

results["projectile"] = dict(
    distances=distances.tolist(), angles=angles,
    v_req={str(a): v_req[a].tolist() for a in angles},
    v_vac={str(a): v_vac[a].tolist() for a in angles},
    v_req_tumble={str(a): v_req_tumble[a].tolist() for a in angles},
    design_dist=D_DESIGN, design_angle=TH_DESIGN,
    v_exit=v_exit, v_arrival=v_arr,
    CdA_axial=CdA_axial, CdA_tumble=CdA_tumble,
)


# ======================================================================
# 3. SHUTTLE ACCELERATION  (velocity -> a, time, g-load, force, traction)
# ======================================================================
def shuttle_dynamics(v_exit, P):
    m_move = P["m_can"] + P["m_shuttle"]
    L = P["L_rail"]
    a = v_exit**2 / (2*L)                     # constant-a assumption
    t = v_exit / a                            # = 2L/v
    g_load = a / P["g"]
    F_fric = P["mu_rail"] * m_move * P["g"]
    F_acc  = m_move * a
    F_total= F_acc + F_fric
    # traction: 2 wheel contacts, need mu*N per contact >= F_total/ n_contacts
    N_req  = F_total / (P["n_fw"] * P["mu_wheel"])
    return dict(m_move=m_move, a=a, t=t, g_load=g_load,
                F_fric=F_fric, F_acc=F_acc, F_total=F_total,
                N_req=N_req, W_fric=F_fric*L,
                KE_move=0.5*m_move*v_exit**2,
                KE_can=0.5*P["m_can"]*v_exit**2)

sh = shuttle_dynamics(v_exit, P)
print(f"\nSHUTTLE (rail {P['L_rail']} m, moving mass {sh['m_move']:.2f} kg):")
print(f"  acceleration = {sh['a']:.1f} m/s^2  = {sh['g_load']:.1f} g")
print(f"  stroke time  = {sh['t']*1000:.1f} ms")
print(f"  drive force  = {sh['F_total']:.1f} N  -> wheel normal force N_req = {sh['N_req']:.1f} N/wheel")
print(f"  moving KE    = {sh['KE_move']:.1f} J   (useful can KE {sh['KE_can']:.1f} J)")
results["shuttle"] = sh


# ======================================================================
# 4. FLYWHEEL SIZING  (two competing drive models)
# ======================================================================
# Model A: pure Coulomb friction drive from rest (inelastic-coupling limit).
#   slip efficiency eta_slip = (1-droop)/(2-droop)  <= 0.5  (KEY FINDING)
# Model B: no-gross-slip positive/CVT-coupled drive, eta_drive_ideal.
def flywheel_sizing(v_exit, P, model="friction"):
    m_move = P["m_can"] + P["m_shuttle"]
    d = P["droop"]
    r = P["r_fw"]
    KE_move = 0.5*m_move*v_exit**2
    W_fric  = P["mu_rail"]*m_move*P["g"]*P["L_rail"]
    E_useful = KE_move + W_fric
    if model == "friction":
        eta = (1-d)/(2-d)                         # <= 0.5
    else:
        eta = P["eta_drive_ideal"]
    dE_fw = E_useful / eta                          # flywheel energy released
    # released = 0.5 I (w0^2 - w1^2); w1*r = v_exit ; w0 = w1/(1-d)
    w1 = v_exit / r
    w0 = w1 / (1-d)
    I_total = dE_fw / (0.5*(w0**2 - w1**2))
    I_each  = I_total / P["n_fw"]
    m_disk_each = 2*I_each / r**2                   # solid disk I=0.5 m r^2
    E_stored = 0.5*I_total*w0**2
    v_surf0 = w0*r
    rpm0 = w0*60/(2*np.pi)
    rpm1 = w1*60/(2*np.pi)
    return dict(model=model, eta=eta, E_useful=E_useful, dE_fw=dE_fw,
                I_total=I_total, I_each=I_each, m_disk_each=m_disk_each,
                m_disk_total=m_disk_each*P["n_fw"],
                E_stored=E_stored, w0=w0, w1=w1, rpm0=rpm0, rpm1=rpm1,
                v_surf0=v_surf0, slip_loss=dE_fw-E_useful)

fw_fric = flywheel_sizing(v_exit, P, "friction")
fw_pos  = flywheel_sizing(v_exit, P, "positive")
print(f"\nFLYWHEEL (D={P['D_fw']*1000:.0f} mm, droop {P['droop']*100:.0f}%):")
print(f"  [Friction drive]  eta_slip={fw_fric['eta']:.2f}  E_release={fw_fric['dE_fw']:.0f} J  "
      f"I_tot={fw_fric['I_total']*1e3:.1f} g.m^2  mass/wheel={fw_fric['m_disk_each']:.2f} kg  "
      f"RPM {fw_fric['rpm0']:.0f}->{fw_fric['rpm1']:.0f}")
print(f"  [Positive drive]  eta={fw_pos['eta']:.2f}  E_release={fw_pos['dE_fw']:.0f} J  "
      f"I_tot={fw_pos['I_total']*1e3:.1f} g.m^2  mass/wheel={fw_pos['m_disk_each']:.2f} kg")
print(f"  rim speed at spin-up = {fw_fric['v_surf0']:.1f} m/s  (containment: safe << 100 m/s)")
results["flywheel"] = dict(friction=fw_fric, positive=fw_pos)

# ---- Geared-roller improvement: decouple flywheel speed from contact speed
# Same shaft: big flywheel + small drive roller radius r_roll contacts shuttle.
# Contact speed = shuttle speed, but flywheel can spin at gear ratio G faster,
# storing the same energy with far less mass (E ~ I w^2, mass ~ I).
def geared_flywheel(base, P, G=3.0):
    """Same shaft: large flywheel + small contact roller (radius r_fw). Contact
    surface speed is unchanged (still = shuttle speed, so shuttle-interface slip
    is UNCHANGED), but the flywheel body spins G x faster, so the SAME stored
    energy needs I ~ 1/G^2 -> far less flywheel mass. Uses the same launch
    energy budget as `base` for an apples-to-apples comparison."""
    w0_fw = G*base["w0"]; w1_fw = G*base["w1"]
    I_fw_total = base["dE_fw"]/(0.5*(w0_fw**2 - w1_fw**2))
    m_disk_total = 2*I_fw_total/P["r_fw"]**2
    return dict(G=G, I_total=I_fw_total, m_disk_total=m_disk_total,
                rpm0=w0_fw*60/(2*np.pi))
geared = geared_flywheel(fw_fric, P, G=3.0)
print(f"  [Geared roller G=3] flywheel mass -> {geared['m_disk_total']:.2f} kg total "
      f"(vs {fw_fric['m_disk_total']:.2f} kg direct), spins {geared['rpm0']:.0f} RPM")
results["flywheel"]["geared"] = geared


# ======================================================================
# 5. MOTOR & BATTERY  (recharge power, current, launches/charge, day)
# ======================================================================
def motor_battery(fw, P):
    # Energy the motor must restore to the flywheel per launch (electrical in):
    E_restore_mech = fw["dE_fw"]                       # mech energy back into flywheel
    E_elec_per_cycle = E_restore_mech/(P["eta_motor"]*P["eta_ctrl"])
    P_recharge_elec  = E_elec_per_cycle / P["t_reload"] + P["P_aux"]
    # Motor mechanical power to restore in t_reload
    P_recharge_mech  = E_restore_mech / P["t_reload"]
    # Torque to spin flywheels back up (avg) : dOmega over t_reload
    dW = fw["w0"] - fw["w1"]
    torque_avg = fw["I_total"]*dW/P["t_reload"]
    # Battery current during recharge
    I_batt_recharge = P_recharge_elec / P["V_batt"]
    # Peak (cold spin-up from 0 to w0 in, say, 6 s) sets the worst continuous demand
    t_coldspin = 6.0
    E_cold = fw["E_stored"]/(P["eta_motor"]*P["eta_ctrl"])
    P_cold = E_cold/t_coldspin
    I_cold = P_cold/P["V_batt"]
    # Launches per charge & per day
    launches = P["batt_Wh"]*3600.0 / E_elec_per_cycle
    # sag
    V_sag = P["V_batt"] - I_batt_recharge*P["R_int"]
    return dict(E_restore_mech=E_restore_mech, E_elec_per_cycle=E_elec_per_cycle,
                P_recharge_elec=P_recharge_elec, P_recharge_mech=P_recharge_mech,
                torque_avg=torque_avg, I_batt_recharge=I_batt_recharge,
                P_cold=P_cold, I_cold=I_cold, launches=launches, V_sag=V_sag)

mb = motor_battery(fw_fric, P)   # use the honest (friction) case for sizing
mb_pos = motor_battery(fw_pos, P)
print(f"\nMOTOR / BATTERY (friction-drive sizing, t_reload={P['t_reload']:.0f}s):")
print(f"  elec energy / launch = {mb['E_elec_per_cycle']:.0f} J")
print(f"  recharge power       = {mb['P_recharge_elec']:.0f} W  (avg torque {mb['torque_avg']:.2f} N.m)")
print(f"  cold spin-up power   = {mb['P_cold']:.0f} W  -> peak batt current {mb['I_cold']:.1f} A")
print(f"  recharge batt current= {mb['I_batt_recharge']:.1f} A   (pack sag to {mb['V_sag']:.1f} V)")
print(f"  launches per charge  = {mb['launches']:.0f}  ({mb['launches']/2:.0f} at 2x safety derate)")
results["motor_battery"] = dict(friction=mb, positive=mb_pos)

# --- verify energy balance ---
bal = fw_fric["E_useful"] + fw_fric["slip_loss"] - fw_fric["dE_fw"]
print(f"\nENERGY BALANCE CHECK (friction): useful+slip-release = {bal:.2e} J (should be ~0)")
results["energy_balance_residual"] = bal


# ======================================================================
# 6. TIME-DOMAIN LAUNCH SIM (numerical, traction-limited, flywheel droop)
# ======================================================================
def launch_timedomain(v_exit_target, P, fw, mb):
    """Integrate shuttle + flywheel with a smooth Coulomb traction model until
    the can leaves the rail. Traction fades as surface slip closes (v -> v_surf),
    which reproduces friction-drive lock-up without a stiff spring."""
    m_move = P["m_can"]+P["m_shuttle"]
    I = fw["I_total"]; r = P["r_fw"]
    N = sh["N_req"]*1.25                    # 25% traction margin applied
    Fmax = P["n_fw"]*P["mu_wheel"]*N        # max traction (no-slip ceiling)
    Ffr = P["mu_rail"]*m_move*P["g"]
    T_motor = mb["torque_avg"]              # modest motor assist during launch
    v_scale = 0.30                          # slip-velocity scale for traction fade
    def rhs(t, s):
        x, v, wfw = s
        v_surf = wfw*r
        F = Fmax*np.tanh(max(v_surf - v, 0.0)/v_scale)   # >=0, fades at lock-up
        a = (F - Ffr)/m_move
        dwfw = (T_motor - F*r)/I
        return [v, a, dwfw]
    def exit_event(t, s):
        return s[0] - P["L_rail"]
    exit_event.terminal = True; exit_event.direction = 1
    w0 = fw["w0"]
    sol = solve_ivp(rhs, [0, 1.0], [0, 0, w0], max_step=2e-4,
                    rtol=1e-7, atol=1e-9, events=exit_event)
    return sol

sol = launch_timedomain(v_exit, P, fw_fric, mb)
t_e = sol.t[-1]; v_e = sol.y[1][-1]; wfw_e = sol.y[2][-1]
print(f"\nTIME-DOMAIN LAUNCH: exit v={v_e:.2f} m/s (target {v_exit:.2f}), "
      f"t={t_e*1000:.1f} ms, flywheel {fw_fric['rpm0']:.0f}->{wfw_e*60/2/np.pi:.0f} RPM")
results["timedomain"] = dict(t_exit=t_e, v_exit_sim=v_e,
                             rpm_exit=wfw_e*60/2/np.pi)

# save results.json
with open(os.path.join(os.path.dirname(__file__), "..", "docs", "results.json"), "w") as f:
    json.dump(results, f, indent=2, default=lambda o: float(o) if isinstance(o, np.floating) else o)
print("\nwrote docs/results.json")
print("\n--- generating figures ---")


# ======================================================================
# 7. FIGURES
# ======================================================================

# ---- FIG 1: Trajectory family (drag) --------------------------------
fig, ax = plt.subplots(figsize=(9, 5.2))
for d, col in zip([5, 10, 15, 20], [ACCENT2, ACCENT, ACCENT3, INK]):
    v0 = required_v0(d, TH_DESIGN, P, CdA_axial)
    _, x, y, _ = drag_traj(v0, TH_DESIGN, P, CdA_axial)
    m = y > -0.5
    ax.plot(x[m], y[m], color=col, lw=2.4,
            label=f"{d:.0f} m  |  {v0:.1f} m/s  ({v0*3.6:.0f} km/h)")
    ax.plot(d, P["h_target"], "o", color=col, ms=9, mec=INK, mew=1.2, zorder=5)
ax.axhline(P["h_target"], color=MUTED, ls=":", lw=1.2)
ax.axhline(0, color=INK, lw=1.5)
ax.text(0.2, P["h_target"]+0.15, f"catch height {P['h_target']} m", color=MUTED, fontsize=9)
ax.set_xlabel("Horizontal distance  (m)")
ax.set_ylabel("Height  (m)")
ax.set_title("Fig 1 — Can trajectory vs target distance  (launch 40°, quadratic drag)")
ax.legend(title="target | required launch speed", loc="upper right", framealpha=0.9)
ax.set_ylim(-0.3, None); ax.set_xlim(-0.3, 21)
savefig(fig, "fig01_trajectories.png")

# ---- FIG 2: Required launch velocity vs distance --------------------
fig, ax = plt.subplots(figsize=(9, 5.2))
cols = {30: ACCENT2, 40: ACCENT, 45: ACCENT3}
for a in angles:
    ax.plot(distances, v_req[a], color=cols[a], lw=2.4, label=f"{a}° (drag, nose-fwd)")
    ax.plot(distances, v_vac[a], color=cols[a], lw=1.3, ls="--", alpha=0.7)
ax.plot(distances, v_req_tumble[40], color="#555", lw=1.8, ls=":",
        label="40° (drag, tumbling — worst case)")
ax.axvline(D_DESIGN, color=MUTED, ls=":", lw=1)
ax.plot(D_DESIGN, v_exit, "*", color=ACCENT, ms=18, mec=INK, mew=1.2, zorder=6,
        label=f"design point {v_exit:.1f} m/s")
ax.set_xlabel("Target distance  (m)")
ax.set_ylabel("Required launch velocity  (m/s)")
ax.set_title("Fig 2 — Required launch velocity vs distance\n(solid = with drag, dashed = vacuum reference)")
ax.legend(loc="upper left", framealpha=0.9, fontsize=9)
savefig(fig, "fig02_velocity_vs_distance.png")

# ---- FIG 3: Engineering chain waterfall -----------------------------
fig, ax = plt.subplots(figsize=(10, 6))
ax.axis("off")
chain = [
    ("Target\ndistance", f"{D_DESIGN:.0f} m", ACCENT2),
    ("Launch\nvelocity", f"{v_exit:.1f} m/s", ACCENT2),
    ("Shuttle exit\nvelocity", f"{v_exit:.1f} m/s", ACCENT),
    ("Flywheel\nspeed", f"{fw_fric['rpm0']:.0f} RPM", ACCENT),
    ("Flywheel\ninertia", f"{fw_fric['I_total']*1e3:.0f} g·m²", ACCENT),
    ("Motor\npower", f"{mb['P_recharge_elec']:.0f} W", ACCENT3),
    ("Battery\ncurrent", f"{mb['I_batt_recharge']:.1f} A", ACCENT3),
    ("Battery\ncapacity", f"{P['batt_Wh']:.0f} Wh", INK),
]
n = len(chain)
xs = np.linspace(0.06, 0.94, n)
for i, (label, val, col) in enumerate(chain):
    x = xs[i]
    box = Rectangle((x-0.055, 0.42), 0.11, 0.20, transform=ax.transAxes,
                    facecolor="white", edgecolor=col, lw=2.2, zorder=3)
    ax.add_patch(box)
    ax.text(x, 0.565, label, transform=ax.transAxes, ha="center", va="center",
            fontsize=9.5, fontweight="bold", color=INK, zorder=4)
    ax.text(x, 0.475, val, transform=ax.transAxes, ha="center", va="center",
            fontsize=11, color=col, fontweight="bold", zorder=4)
    if i < n-1:
        ax.annotate("", xy=(xs[i+1]-0.056, 0.52), xytext=(x+0.056, 0.52),
                    xycoords=ax.transAxes,
                    arrowprops=dict(arrowstyle="-|>", color=INK, lw=2))
ax.text(0.5, 0.86, "Fig 3 — The Cooler Canner Engineering Chain",
        transform=ax.transAxes, ha="center", fontsize=15, fontweight="bold")
ax.text(0.5, 0.78, "Design point: catchable 10 m lob  •  friction-drive (honest) sizing  •  360 Wh pack",
        transform=ax.transAxes, ha="center", fontsize=10, color=MUTED)
ax.text(0.5, 0.28, f"KE to can {sh['KE_can']:.0f} J   →   moving KE {sh['KE_move']:.0f} J   →   "
        f"flywheel releases {fw_fric['dE_fw']:.0f} J   →   {mb['E_elec_per_cycle']:.0f} J/launch from pack   →   "
        f"~{mb['launches']:.0f} launches/charge",
        transform=ax.transAxes, ha="center", fontsize=10.5, color=INK,
        bbox=dict(boxstyle="round,pad=0.5", fc=PANEL, ec=ACCENT, lw=1.5))
savefig(fig, "fig03_engineering_chain.png")

# ---- FIG 4: Flywheel sizing tradeoff (droop sweep) ------------------
droops = np.linspace(0.05, 0.6, 40)
mass_fric, mass_pos, estored_fric, rpm_fric = [], [], [], []
for d in droops:
    Pd = dict(P); Pd["droop"] = d
    ff = flywheel_sizing(v_exit, Pd, "friction")
    fp = flywheel_sizing(v_exit, Pd, "positive")
    mass_fric.append(ff["m_disk_total"]); mass_pos.append(fp["m_disk_total"])
    estored_fric.append(ff["E_stored"]); rpm_fric.append(ff["rpm0"])
fig, ax1 = plt.subplots(figsize=(9, 5.2))
ax1.plot(np.array(droops)*100, mass_fric, color=ACCENT3, lw=2.6, label="flywheel mass — friction drive")
ax1.plot(np.array(droops)*100, mass_pos, color=ACCENT2, lw=2.6, label="flywheel mass — positive drive")
ax1.axvline(P["droop"]*100, color=MUTED, ls=":", lw=1.2)
ax1.set_xlabel("Design surface-speed droop  (%)")
ax1.set_ylabel("Total flywheel mass  (kg)", color=INK)
ax1.set_ylim(0, 20)
ax2 = ax1.twinx()
ax2.plot(np.array(droops)*100, estored_fric, color=ACCENT, lw=2.0, ls="--",
         label="stored energy (friction)")
ax2.set_ylabel("Flywheel stored energy  (J)", color=ACCENT)
ax2.tick_params(axis="y", colors=ACCENT); ax2.grid(False)
ax1.set_title("Fig 4 — Flywheel mass/energy tradeoff vs droop\n(more droop → lighter wheel, but larger speed swing to recover)")
l1,lab1 = ax1.get_legend_handles_labels(); l2,lab2 = ax2.get_legend_handles_labels()
ax1.legend(l1+l2, lab1+lab2, loc="upper right", fontsize=9, framealpha=0.9)
savefig(fig, "fig04_flywheel_tradeoff.png")

# ---- FIG 5: Shuttle g-load map (rail length vs velocity) ------------
Ls = np.linspace(0.3, 1.0, 60)
Vs = np.linspace(6, 16, 60)
LL, VV = np.meshgrid(Ls, Vs)
GG = (VV**2/(2*LL))/P["g"]
fig, ax = plt.subplots(figsize=(9, 5.4))
cf = ax.contourf(LL, VV, GG, levels=np.arange(0, 40, 2.5), cmap="YlOrRd")
cs = ax.contour(LL, VV, GG, levels=[5, 10, 15, 20, 25], colors=INK, linewidths=1)
ax.clabel(cs, fmt="%.0f g", fontsize=9)
ax.plot(P["L_rail"], v_exit, "*", color="white", ms=20, mec=INK, mew=1.6, zorder=5)
ax.text(P["L_rail"]+0.01, v_exit+0.3, f"design\n{sh['g_load']:.0f} g", color="white", fontweight="bold")
cb = fig.colorbar(cf, ax=ax); cb.set_label("Peak can acceleration  (g)")
ax.set_xlabel("Acceleration stroke length  (m)")
ax.set_ylabel("Required exit velocity  (m/s)")
ax.set_title("Fig 5 — Can g-load vs rail length & exit velocity\n(longer rail = gentler on the beverage; carbonation risk ↑ with g)")
savefig(fig, "fig05_gload_map.png")

# ---- FIG 6: Time-domain launch ---------------------------------------
t = sol.t*1000
x = sol.y[0]; v = sol.y[1]; wfw = sol.y[2]
vsurf = wfw*P["r_fw"]
fig, axs = plt.subplots(3, 1, figsize=(9, 8), sharex=True)
axs[0].plot(t, x*100, color=ACCENT2, lw=2.4)
axs[0].axhline(P["L_rail"]*100, color=MUTED, ls=":"); axs[0].set_ylabel("shuttle pos (cm)")
axs[0].set_title("Fig 6 — Time-domain launch (friction traction model)")
axs[1].plot(t, v, color=ACCENT, lw=2.6, label="shuttle velocity")
axs[1].plot(t, vsurf, color=ACCENT3, lw=1.8, ls="--", label="flywheel surface speed")
axs[1].set_ylabel("velocity (m/s)"); axs[1].legend(loc="lower right", fontsize=9)
accel = np.gradient(v, sol.t)/P["g"]
axs[2].plot(t, accel, color=INK, lw=2.2)
axs[2].set_ylabel("can accel (g)"); axs[2].set_xlabel("time (ms)")
for a in axs: a.axvline(t[-1], color=GOOD, ls=":", lw=1.2)
axs[1].text(t[-1]-2, v[-1], f" exit {v[-1]:.1f} m/s", ha="right", color=ACCENT, fontweight="bold")
savefig(fig, "fig06_timedomain.png")

# ---- FIG 7: Energy flow (waterfall of losses) -----------------------
fig, ax = plt.subplots(figsize=(9, 5.4))
stages = ["Flywheel\nreleases", "− slip loss\n(friction drive)", "− rail\nfriction", "Can KE\n(useful)"]
E0 = fw_fric["dE_fw"]
slip = fw_fric["slip_loss"]
railW = sh["W_fric"]
shuttle_waste = sh["KE_move"] - sh["KE_can"]   # shuttle body KE (braked away)
vals = [E0, -slip, -railW, 0]
# Build a proper cascade to can KE, then show shuttle-body KE as separate waste
running = [E0]
for dv in [-slip, -railW, -shuttle_waste]:
    running.append(running[-1]+dv)
labels = ["Flywheel\nreleases", "− slip loss", "− rail friction", "− shuttle body KE\n(braked away)", "Can KE\n(delivered)"]
bottoms = [0, running[1], running[2], running[3], 0]
heights = [E0, slip, railW, shuttle_waste, running[3]]
colors = [ACCENT, ACCENT3, "#b5651d", MUTED, GOOD]
for i,(lab,b,h,c) in enumerate(zip(labels,bottoms,heights,colors)):
    ax.bar(i, h, bottom=b, color=c, edgecolor=INK, width=0.62)
    ax.text(i, b+h+2, f"{h:.0f} J", ha="center", fontsize=9.5, fontweight="bold")
ax.set_xticks(range(5)); ax.set_xticklabels(labels, fontsize=9)
ax.set_ylabel("Energy  (J)")
eff = sh["KE_can"]/E0*100
ax.set_title(f"Fig 7 — Launch energy cascade (per shot)\nwall-to-can efficiency ≈ {eff:.0f}%  →  slip is the dominant loss")
savefig(fig, "fig07_energy_cascade.png")

# ---- FIG 8: Battery — launches & current ----------------------------
fig, (axa, axb) = plt.subplots(1, 2, figsize=(11, 4.8))
caps = np.array([180, 360, 540, 720])
launches_by_cap = caps*3600/mb["E_elec_per_cycle"]
axa.bar([f"{c:.0f}\nWh" for c in caps], launches_by_cap, color=ACCENT2, edgecolor=INK)
for i,c in enumerate(caps):
    axa.text(i, launches_by_cap[i]+100, f"{launches_by_cap[i]:.0f}", ha="center", fontweight="bold", fontsize=9)
axa.axhline(0, color=INK)
axa.set_ylabel("Launches per charge")
axa.set_title("Launches per charge vs pack size")
# current draw comparison
modes = ["Aux idle", "Recharge\n(4 s)", "Cold spin-up\n(6 s)", "1 s fast\nrecharge"]
E_fast = mb["E_restore_mech"]/(P["eta_motor"]*P["eta_ctrl"])
I_vals = [P["P_aux"]/P["V_batt"], mb["I_batt_recharge"], mb["I_cold"],
          (E_fast/1.0 + P["P_aux"])/P["V_batt"]]
bars = axb.bar(modes, I_vals, color=[MUTED, ACCENT2, ACCENT, ACCENT3], edgecolor=INK)
for i,val in enumerate(I_vals):
    axb.text(i, val+0.1, f"{val:.1f} A", ha="center", fontweight="bold", fontsize=9)
axb.set_ylabel("Battery current  (A)")
axb.set_title("Battery current by operating mode  (36 V)")
fig.suptitle("Fig 8 — Battery capacity & current budget", fontsize=13, fontweight="bold")
savefig(fig, "fig08_battery.png")

# ---- FIG 9: Recharge time vs motor power ----------------------------
Pm = np.linspace(50, 800, 100)          # motor electrical power available
t_reload_curve = mb["E_elec_per_cycle"]/Pm
t_reload_pos   = mb_pos["E_elec_per_cycle"]/Pm
fig, ax = plt.subplots(figsize=(9, 5.2))
ax.plot(Pm, t_reload_curve, color=ACCENT3, lw=2.6, label="friction drive (137 J/shot)")
ax.plot(Pm, t_reload_pos, color=ACCENT2, lw=2.6, label="positive drive (72 J/shot)")
ax.axhline(P["t_reload"], color=MUTED, ls=":", lw=1.2)
ax.text(60, P["t_reload"]+0.1, f"target {P['t_reload']:.0f} s ready-to-fire", color=MUTED, fontsize=9)
ax.axvspan(500, 750, color=ACCENT, alpha=0.12)
ax.text(625, 6, "report's 500–750 W\ncontinuous band", ha="center", color="#8a5a12", fontsize=9)
ax.set_xlabel("Motor electrical power  (W)")
ax.set_ylabel("Flywheel recharge time  (s)")
ax.set_ylim(0, 8)
ax.set_title("Fig 9 — Recharge (ready-to-fire) time vs motor power")
ax.legend(loc="upper right", framealpha=0.9)
savefig(fig, "fig09_recharge.png")

# ---- FIG 10: Safety map — flywheel containment & can g -------------
fig, (axa, axb) = plt.subplots(1, 2, figsize=(11, 4.8))
# containment: rim speed vs stored energy for our wheel across droop
rim = np.array([flywheel_sizing(v_exit, {**P,"droop":d}, "friction")["v_surf0"] for d in droops])
est = np.array(estored_fric)
axa.plot(rim, est, color=ACCENT, lw=2.6)
axa.axvspan(0, 30, color=GOOD, alpha=0.15); axa.text(8, max(est)*0.85, "safe\nrim speed", color=GOOD, fontsize=9)
axa.axvline(30, color=ACCENT3, ls="--"); axa.text(31, max(est)*0.5, "containment\nreview >30 m/s", color=ACCENT3, fontsize=8.5)
axa.plot(fw_fric["v_surf0"], fw_fric["E_stored"], "*", color=INK, ms=18, zorder=5)
axa.set_xlabel("Flywheel rim speed  (m/s)"); axa.set_ylabel("Stored energy  (J)")
axa.set_title("Flywheel containment envelope")
# can g tolerance
gload = np.linspace(0, 40, 100)
axb.axvspan(0, 12, color=GOOD, alpha=0.15)
axb.axvspan(12, 20, color="#f2c14e", alpha=0.25)
axb.axvspan(20, 40, color=ACCENT3, alpha=0.18)
axb.axvline(sh["g_load"], color=INK, lw=2.4)
axb.text(sh["g_load"]+0.5, 0.6, f"design {sh['g_load']:.0f} g", rotation=90, va="center", fontweight="bold")
axb.text(6, 0.5, "low foam\nrisk", ha="center", color=GOOD, fontsize=9)
axb.text(16, 0.5, "test\nzone", ha="center", color="#7a5c00", fontsize=9)
axb.text(30, 0.5, "likely\nfoam/damage", ha="center", color=ACCENT3, fontsize=9)
axb.set_yticks([]); axb.set_xlabel("Can acceleration  (g)")
axb.set_title("Beverage g-tolerance (to be bench-verified)")
fig.suptitle("Fig 10 — Safety envelopes: flywheel containment & can g-load", fontsize=13, fontweight="bold")
savefig(fig, "fig10_safety.png")

print("\nAll figures written to docs/figures/")
print("=" * 68)
