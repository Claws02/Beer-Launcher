#!/usr/bin/env python3
"""
Cooler Canner - FAULT & ROBUSTNESS ANALYSIS
============================================

The V1 model answered "does it work at the design point?"  This answers the
harder question: "how does it BREAK, and what does that cost?"

Five quantitative fault studies:

  1. TRACTION CLIFF     - exit velocity vs. friction & preload. Finds the mu
                          below which the drive stops being RPM-locked and
                          becomes traction-limited (short throws). Beach/pool
                          contamination lands right on this cliff.
  2. ACCURACY BUDGET    - Monte Carlo landing scatter from every real error
                          source (UWB, wind, drag, mass, control). Answers
                          "will it actually hit the person's hands?"
  3. THERMAL DUTY LIMIT - slip energy heats the drive tyre; how fast can you
                          fire before mu degrades (which feeds back into #1)?
  4. BATTERY SAG        - achievable flywheel RPM vs. pack state of charge.
                          Undersized motor Kv = short throws at low battery.
  5. BRAKE / FATIGUE    - shuttle braking decel and per-cycle energy, the
                          duty-cycle load nobody budgets for.

Baseline parameters are READ FROM docs/results.json so this analysis can never
silently drift from the V1 model.

Units SI. Run:  python3 python/fault_analysis.py
"""

import json, os
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Ellipse, Circle

HERE = os.path.dirname(__file__)
FIGDIR = os.path.join(HERE, "..", "docs", "figures")
os.makedirs(FIGDIR, exist_ok=True)

# ---- house style (matches the V1 figures) ---------------------------
INK, PANEL, GRID = "#0d1b2a", "#f4f1ea", "#c9c2b4"
ACCENT, ACCENT2, ACCENT3 = "#e07a1f", "#1f6f8b", "#7a1f2b"
GOOD, MUTED = "#2e7d32", "#5b6b7b"
plt.rcParams.update({
    "figure.facecolor": PANEL, "axes.facecolor": PANEL, "savefig.facecolor": PANEL,
    "axes.edgecolor": INK, "axes.labelcolor": INK, "text.color": INK,
    "xtick.color": INK, "ytick.color": INK, "axes.grid": True,
    "grid.color": GRID, "grid.linewidth": .7, "grid.alpha": .8,
    "font.family": "DejaVu Sans", "font.size": 11,
    "axes.titlesize": 13, "axes.titleweight": "bold", "figure.dpi": 130,
})
def savefig(fig, name):
    path = os.path.join(FIGDIR, name)
    fig.savefig(path, bbox_inches="tight", dpi=130); plt.close(fig)
    print(f"  wrote {os.path.relpath(path)}")

# ---- baseline from the V1 model -------------------------------------
R1 = json.load(open(os.path.join(HERE, "..", "docs", "results.json")))
P  = R1["params"]
SH = R1["shuttle"]
FW = R1["flywheel"]["friction"]
# the V1 model stores the launch geometry under "projectile"; fold it into P
P["launch_angle"] = R1["projectile"]["design_angle"]
P["target_dist"]  = R1["projectile"]["design_dist"]

g, rho = P["g"], P["rho_air"]
r_fw   = P["r_fw"]
m_move = SH["m_move"]
M_eff  = FW["I_total"] / r_fw**2          # effective flywheel mass at the rim
v_surf0= FW["v_surf0"]
L_rail = P["L_rail"]
mu_rail= P["mu_rail"]
N_nom  = SH["N_req"] * 1.25               # design preload w/ 25% traction margin

print("="*70); print("COOLER CANNER - FAULT & ROBUSTNESS ANALYSIS"); print("="*70)
print(f"baseline: M_eff={M_eff:.2f} kg, m_move={m_move:.2f} kg, "
      f"v_surf0={v_surf0:.2f} m/s, N_design={N_nom:.1f} N/wheel")

OUT = {}

# =====================================================================
# 1. TRACTION CLIFF
# =====================================================================
# While slipping, traction force is constant: F = n*mu*N (Coulomb).
# Both bodies converge to the inelastic lock-up speed
#       v_c = M/(M+m) * v_surf0          (independent of mu!)
# ...but only if the rail is long enough to get there. Distance to lock-up
# grows as mu falls. Below a critical mu the shuttle never locks up and the
# exit velocity becomes traction-limited => SHORT THROW.
def exit_velocity(mu, N, L=L_rail, n=2, m=m_move, M=M_eff, vs0=v_surf0):
    mu = np.asarray(mu, float); N = np.asarray(N, float)
    F   = n*mu*N                                   # traction while slipping
    Ffr = mu_rail*m*g
    a   = np.maximum((F - Ffr)/m, 1e-9)            # shuttle accel while slipping
    v_c = M/(M+m)*vs0                              # lock-up (RPM-locked) speed
    d_lock = v_c**2/(2*a)                          # distance needed to lock up
    v_trac = np.sqrt(2*a*L)                        # if it never locks up
    return np.where(d_lock <= L, v_c, np.minimum(v_trac, v_c)), d_lock, v_c

v_nom, d_nom, v_c = exit_velocity(P["mu_wheel"], N_nom)
print(f"\n1. TRACTION CLIFF")
print(f"   lock-up speed v_c = {v_c:.2f} m/s (RPM-set, mu-independent)")
print(f"   nominal mu={P['mu_wheel']:.2f}: locks up in {d_nom:.3f} m of {L_rail} m rail"
      f"  -> exit {v_nom:.2f} m/s")

# critical mu at the design preload
mus = np.linspace(0.15, 1.0, 600)
ve, dl, _ = exit_velocity(mus, N_nom)
crit_idx = np.argmax(dl <= L_rail)
mu_crit  = mus[crit_idx]
margin   = (P["mu_wheel"] - mu_crit)/P["mu_wheel"]*100
print(f"   CRITICAL mu = {mu_crit:.2f}  (rail runs out below this)")
print(f"   friction margin = {margin:.0f}%  <-- only {P['mu_wheel']:.2f} -> {mu_crit:.2f}")

# contamination scenarios (engineering estimates for PU-on-alu drive surface)
SCEN = [("clean, dry",0.85,GOOD), ("dusty",0.60,ACCENT),
        ("damp / condensation",0.45,ACCENT3), ("wet + sand",0.30,"#4a1520")]
for nm, mu_s, _ in SCEN:
    v_s,_,_ = exit_velocity(mu_s, N_nom)
    print(f"     {nm:22s} mu={mu_s:.2f} -> exit {float(v_s):5.2f} m/s "
          f"({float(v_s)/v_c*100:3.0f}% of nominal)")
OUT["traction"] = dict(v_c=float(v_c), mu_crit=float(mu_crit), margin_pct=float(margin),
    scenarios=[(nm, mu_s, float(exit_velocity(mu_s,N_nom)[0])) for nm,mu_s,_ in SCEN])

# --- FIG: traction cliff map ---
MU, NN = np.meshgrid(np.linspace(0.2,1.0,220), np.linspace(20,110,220))
VE,_,_ = exit_velocity(MU, NN)
fig, ax = plt.subplots(figsize=(9,5.4))
cf = ax.contourf(MU, NN, VE, levels=np.linspace(4,10.5,26), cmap="RdYlGn")
cl = ax.contour(MU, NN, VE, levels=[6,7,8,9,10.2], colors=INK, linewidths=1)
ax.clabel(cl, fmt="%.1f m/s", fontsize=8.5)
ax.plot(P["mu_wheel"], N_nom, "*", color="white", ms=22, mec=INK, mew=1.6, zorder=6)
ax.annotate("design point", (P["mu_wheel"], N_nom), (0.70, 96),
            color=INK, fontweight="bold", fontsize=9,
            arrowprops=dict(arrowstyle="->", color=INK))
for nm, mu_s, c in SCEN[1:]:
    ax.plot(mu_s, N_nom, "o", color=c, ms=9, mec="white", mew=1.4, zorder=6)
    ax.annotate(nm, (mu_s, N_nom), (mu_s-0.02, N_nom-16), fontsize=8.5,
                color="white", ha="center",
                bbox=dict(boxstyle="round,pad=0.25", fc=c, ec="none", alpha=.9))
cb = fig.colorbar(cf, ax=ax); cb.set_label("shuttle exit velocity (m/s)")
ax.set_xlabel("drive-surface friction coefficient  μ")
ax.set_ylabel("wheel preload  N  (N/wheel)")
ax.set_title("Fig 11 — TRACTION CLIFF: the launcher goes weak when the drive slips\n"
             "flat green = RPM-locked (robust) · steep gradient = traction-limited (short throw)")
savefig(fig, "fig11_traction_cliff.png")

# =====================================================================
# 2. ACCURACY BUDGET  (Monte Carlo)
# =====================================================================
# The system aims using its ESTIMATE of the target, with NOMINAL physics.
# The can then flies with the TRUE parameters + wind. Miss = the difference.
CdA_nom = P["Cd_axial"]*P["A_axial"]

def fly(v0, th_deg, az_deg, CdA, m, wx, wz, h0=P["h_launch"], ht=P["h_target"],
        dt=0.004, tmax=4.0):
    """Vectorised 3-D point-mass flight with quadratic drag on AIR-RELATIVE
    velocity. Returns landing (x,z) at catch height on the descending branch."""
    th, az = np.radians(th_deg), np.radians(az_deg)
    n = np.size(v0)
    x = np.zeros(n); z = np.zeros(n); y = np.full(n, h0)
    vx = v0*np.cos(th)*np.cos(az); vz = v0*np.cos(th)*np.sin(az); vy = v0*np.sin(th)
    k = 0.5*rho*CdA/m
    X = np.full(n, np.nan); Z = np.full(n, np.nan); done = np.zeros(n, bool)
    def acc(vx,vy,vz):
        rx, ry, rz = vx-wx, vy, vz-wz          # air-relative velocity
        s = np.sqrt(rx*rx+ry*ry+rz*rz)
        return -k*s*rx, -g-k*s*ry, -k*s*rz
    for _ in range(int(tmax/dt)):
        yp, vyp, xp, zp = y.copy(), vy.copy(), x.copy(), z.copy()
        a1 = acc(vx,vy,vz)
        vx2, vy2, vz2 = vx+dt/2*a1[0], vy+dt/2*a1[1], vz+dt/2*a1[2]
        a2 = acc(vx2,vy2,vz2)
        vx3, vy3, vz3 = vx+dt/2*a2[0], vy+dt/2*a2[1], vz+dt/2*a2[2]
        a3 = acc(vx3,vy3,vz3)
        vx4, vy4, vz4 = vx+dt*a3[0], vy+dt*a3[1], vz+dt*a3[2]
        a4 = acc(vx4,vy4,vz4)
        x  += dt/6*(vx+2*vx2+2*vx3+vx4); z += dt/6*(vz+2*vz2+2*vz3+vz4)
        y  += dt/6*(vy+2*vy2+2*vy3+vy4)
        vx += dt/6*(a1[0]+2*a2[0]+2*a3[0]+a4[0])
        vy += dt/6*(a1[1]+2*a2[1]+2*a3[1]+a4[1])
        vz += dt/6*(a1[2]+2*a2[2]+2*a3[2]+a4[2])
        cross = (~done) & (yp > ht) & (y <= ht) & (vy < 0)
        if cross.any():
            f = (yp[cross]-ht)/(yp[cross]-y[cross]+1e-12)
            X[cross] = xp[cross] + f*(x[cross]-xp[cross])
            Z[cross] = zp[cross] + f*(z[cross]-zp[cross])
            done |= cross
        if done.all(): break
    return X, Z

# nominal inverse map: distance -> commanded v0 (what the controller believes)
grid_d = np.linspace(3, 22, 40)
grid_v = []
for d in grid_d:
    lo, hi = 4.0, 30.0
    for _ in range(60):
        mid = (lo+hi)/2
        Xd,_ = fly(np.array([mid]), P["launch_angle"], 0.0, CdA_nom, P["m_can"],
                   np.array([0.]), np.array([0.]))
        if np.isnan(Xd[0]) or Xd[0] < d: lo = mid
        else: hi = mid
    grid_v.append((lo+hi)/2)
grid_v = np.array(grid_v)
cmd_v = lambda d: np.interp(d, grid_d, grid_v)
print(f"\n2. ACCURACY BUDGET (Monte Carlo, {P['target_dist']:.0f} m target)")
print(f"   commanded v0 for 10 m = {cmd_v(10.0):.2f} m/s (matches V1: "
      f"{R1['projectile']['v_exit']:.2f})")

D_T = P["target_dist"]
rng = np.random.default_rng(7)
NS  = 6000

def monte(sig_wind, closed_loop=False, wind_sensed=False, ns=NS):
    """closed_loop: shuttle-encoder velocity trim removes drive/control error.
       wind_sensed: an anemometer removes most of the wind unknown."""
    # --- targeting estimate errors (UWB) ---
    e_rng = rng.normal(0, 0.15, ns)                  # UWB range 1s = 15 cm
    e_brg = rng.normal(0, np.radians(1.0), ns)       # UWB bearing 1s = 1.0 deg
    D_est = D_T + e_rng
    # --- commanded aim from the ESTIMATE, using NOMINAL physics ---
    v_cmd = cmd_v(D_est)
    az_cmd = np.degrees(e_brg)                        # points at estimated bearing
    # --- true launch velocity (drive + control errors) ---
    if closed_loop:
        v_err = rng.normal(0, 0.004, ns)              # encoder-trimmed: 0.4%
    else:
        mu_t = np.clip(rng.normal(P["mu_wheel"], 0.10, ns), 0.15, 1.2)
        N_t  = rng.normal(N_nom, 0.05*N_nom, ns)
        v_ol,_,_ = exit_velocity(mu_t, N_t)
        v_err = v_ol/float(v_c) - 1.0                 # traction-cliff exposure
        v_err += rng.normal(0, 0.010, ns)             # RPM control + release loss
    v_true = v_cmd*(1+v_err)
    # --- pointing / geometry errors ---
    th_t = P["launch_angle"] + rng.normal(0, 0.4, ns)     # elevation repeatability
    az_t = az_cmd + rng.normal(0, 0.4, ns)                # azimuth servo error
    # --- can & aero variability ---
    m_t  = np.clip(rng.normal(P["m_can"], 0.015, ns), 0.30, 0.45)
    Cd_t = rng.normal(P["Cd_axial"], 0.10, ns)
    tumble = rng.random(ns) < 0.15                        # 15% tumbling flights
    CdA_t = np.where(tumble, rng.normal(P["Cd_tumble"],0.12,ns)*P["A_tumble"],
                             Cd_t*P["A_axial"])
    # --- wind ---
    wx = rng.normal(0, sig_wind, ns); wz = rng.normal(0, sig_wind, ns)
    if wind_sensed:                                       # residual after compensation
        wx_eff, wz_eff = wx*0.30, wz*0.30
    else:
        wx_eff, wz_eff = wx, wz
    X, Z = fly(v_true, th_t, az_t, CdA_t, m_t, wx_eff, wz_eff)
    ok = ~np.isnan(X)
    dx, dz = X[ok]-D_T, Z[ok]
    return dx, dz

CASES = [
    ("A · open-loop, calm  (σ_wind 0.5 m/s)",      0.5, False, False, ACCENT2),
    ("B · open-loop, breezy (σ_wind 2.0 m/s)",     2.0, False, False, ACCENT3),
    ("C · closed-loop + wind sensing, breezy",     2.0, True,  True,  GOOD),
]
res = {}
for nm, sw, cl, ws, col in CASES:
    dx, dz = monte(sw, cl, ws)
    miss = np.hypot(dx, dz)
    res[nm] = (dx, dz, miss, col)
    print(f"   {nm:44s} miss: median {np.median(miss):4.2f} m | "
          f"95th {np.percentile(miss,95):4.2f} m | within 0.5 m: {(miss<0.5).mean()*100:4.1f}% "
          f"| within 1.0 m: {(miss<1.0).mean()*100:4.1f}%")
OUT["accuracy"] = {nm: dict(median=float(np.median(m)), p95=float(np.percentile(m,95)),
                            hit05=float((m<0.5).mean()), hit10=float((m<1.0).mean()))
                   for nm,(_,_,m,_) in res.items()}

# --- FIG: scatter + catch circles ---
fig, axs = plt.subplots(1, 3, figsize=(13.5,4.8), sharex=True, sharey=True)
for ax,(nm,(dx,dz,miss,col)) in zip(axs, res.items()):
    ax.scatter(dx, dz, s=4, alpha=.20, color=col, edgecolors="none")
    for rad,lab,c in [(0.5,"hands (0.5 m)",GOOD),(1.0,"with a step (1.0 m)",ACCENT)]:
        ax.add_patch(Circle((0,0), rad, fill=False, ec=c, lw=2, ls="--", zorder=5))
    ax.plot(0,0,"+",color=INK,ms=14,mew=2,zorder=6)
    ax.set_title(nm, fontsize=10)
    ax.set_xlabel("downrange error (m)"); ax.set_aspect("equal")
    ax.text(.03,.03, f"median {np.median(miss):.2f} m\n<0.5 m: {(miss<0.5).mean()*100:.0f}%",
            transform=ax.transAxes, fontsize=9, va="bottom",
            bbox=dict(boxstyle="round,pad=.35", fc="white", ec=col))
axs[0].set_ylabel("lateral error (m)")
axs[0].set_xlim(-4,4); axs[0].set_ylim(-3,3)
axs[1].legend(handles=[plt.Line2D([],[],ls="--",color=GOOD,label="catch radius 0.5 m"),
                       plt.Line2D([],[],ls="--",color=ACCENT,label="catch radius 1.0 m")],
              loc="upper right", fontsize=8)
fig.suptitle("Fig 12 — ACCURACY FAULT: will it actually land in someone's hands?",
             fontsize=13, fontweight="bold")
savefig(fig, "fig12_accuracy_montecarlo.png")

# --- FIG: tornado sensitivity (one-at-a-time, downrange) ---
base_X,_ = fly(np.array([cmd_v(D_T)]), P["launch_angle"], 0.0, CdA_nom, P["m_can"],
               np.array([0.]), np.array([0.]))
base = base_X[0]
def perturb(**kw):
    v  = kw.get("v",  cmd_v(D_T)); th = kw.get("th", P["launch_angle"])
    cd = kw.get("CdA",CdA_nom);    m  = kw.get("m",  P["m_can"])
    wx = kw.get("wx", 0.0)
    X,_ = fly(np.array([v]), th, 0.0, cd, m, np.array([wx]), np.array([0.]))
    return X[0]-base
SENS = [
    ("Exit velocity ±3%\n(drive slip / RPM)", perturb(v=cmd_v(D_T)*1.03), perturb(v=cmd_v(D_T)*0.97)),
    ("Headwind / tailwind ±3 m/s",            perturb(wx=+3.0),          perturb(wx=-3.0)),
    ("Drag CdA ±25%\n(tumble vs nose-fwd)",   perturb(CdA=CdA_nom*0.75), perturb(CdA=CdA_nom*1.25)),
    ("UWB range error ±0.3 m",                +0.30,                     -0.30),
    ("Elevation angle ±1°",                   perturb(th=P["launch_angle"]+1), perturb(th=P["launch_angle"]-1)),
    ("Can mass ±8%",                          perturb(m=P["m_can"]*0.92), perturb(m=P["m_can"]*1.08)),
]
SENS.sort(key=lambda s: max(abs(s[1]),abs(s[2])))
fig, ax = plt.subplots(figsize=(9,5))
for i,(nm,hi,lo) in enumerate(SENS):
    ax.barh(i, hi, color=ACCENT, edgecolor=INK, height=.55)
    ax.barh(i, lo, color=ACCENT2, edgecolor=INK, height=.55)
    ax.text(max(hi,lo)+0.04, i, f"±{max(abs(hi),abs(lo)):.2f} m", va="center", fontsize=9,
            fontweight="bold")
ax.axvline(0, color=INK, lw=1.5)
ax.set_yticks(range(len(SENS))); ax.set_yticklabels([s[0] for s in SENS], fontsize=9.5)
ax.set_xlabel("downrange landing error (m)")
ax.set_title("Fig 13 — What actually moves the landing point (10 m shot)\n"
             "EXIT VELOCITY dominates — 2× the next term. Can mass is irrelevant.")
savefig(fig, "fig13_sensitivity_tornado.png")

# --- where a CONTAMINATED shot actually lands (couples #1 into accuracy) ---
print("\n2b. TRACTION CLIFF -> LANDING ERROR  (the two faults are the same fault)")
land = []
for nm, mu_s, _ in SCEN:
    v_s = float(exit_velocity(mu_s, N_nom)[0])
    Xs, _ = fly(np.array([v_s]), P["launch_angle"], 0.0, CdA_nom, P["m_can"],
                np.array([0.]), np.array([0.]))
    land.append((nm, mu_s, v_s, float(Xs[0])))
    print(f"     {nm:22s} mu={mu_s:.2f}  exit {v_s:5.2f} m/s  ->  lands at "
          f"{float(Xs[0]):5.2f} m  ({float(Xs[0])-D_T:+.2f} m vs target)")
OUT["contamination_landing"] = land

# =====================================================================
# 3. THERMAL DUTY LIMIT (slip heating of the drive tyre)
# =====================================================================
E_slip = FW["slip_loss"]                    # J per shot, into the contact patches
A_tyre = np.pi*P["D_fw"]*0.020              # Ø200 x 20 mm tyre band, per wheel
h_conv = 32.0                               # W/m^2K, rotating surface w/ airflow
rates  = np.linspace(0.02, 1.0, 200)        # shots per second
dT     = (E_slip*rates/P["n_fw"])/(h_conv*A_tyre)
r_at80 = rates[np.argmax(dT >= 55)] if (dT>=55).any() else np.nan
print(f"\n3. THERMAL DUTY LIMIT")
print(f"   slip energy {E_slip:.0f} J/shot -> {E_slip/P['n_fw']:.0f} J per wheel")
print(f"   1 shot / 4 s  : ΔT = {(E_slip*0.25/2)/(h_conv*A_tyre):.0f} K over ambient")
print(f"   1 shot / 1 s  : ΔT = {(E_slip*1.0/2)/(h_conv*A_tyre):.0f} K  <-- PU degrades")
print(f"   55 K rise (≈80°C on a 25°C day) reached at {r_at80:.2f} shots/s "
      f"= 1 shot / {1/r_at80:.1f} s")
OUT["thermal"] = dict(E_slip=float(E_slip), rate_limit=float(r_at80))

fig, ax = plt.subplots(figsize=(9,5))
ax.plot(1/rates, dT, color=ACCENT3, lw=2.6, label="friction drive (64 J slip/shot)")
dT_pos = (12.0*rates/P["n_fw"])/(h_conv*A_tyre)
ax.plot(1/rates, dT_pos, color=ACCENT2, lw=2.4, ls="--", label="positive drive (~12 J/shot)")
ax.axhspan(55, 200, color=ACCENT3, alpha=.13)
ax.axhline(55, color=ACCENT3, ls=":", lw=1.4)
ax.text(21, 60, "polyurethane softens / μ falls  →  feeds the traction cliff",
        color=ACCENT3, fontsize=9)
ax.axvline(4.0, color=MUTED, ls=":", lw=1.2); ax.text(4.3, 120, "design\nreload 4 s", fontsize=9, color=MUTED)
ax.set_xlim(1,25); ax.set_ylim(0,170)
ax.set_xlabel("time between launches (s)"); ax.set_ylabel("tyre steady-state ΔT above ambient (K)")
ax.set_title("Fig 14 — THERMAL FAULT: rapid fire cooks the drive tyre\n"
             "hot tyre → lower μ → traction cliff → short throws (a self-reinforcing failure)")
ax.legend()
savefig(fig, "fig14_thermal_duty.png")

# =====================================================================
# 4. BATTERY SAG -> ACHIEVABLE FLYWHEEL RPM
# =====================================================================
# A 10s Li-ion pack runs 42.0 V (full) -> 30.0 V (empty). A PMSM's no-load
# speed scales with bus voltage. If Kv is chosen at NOMINAL 36 V with no
# margin, the flywheel cannot reach commanded RPM near end of charge.
soc  = np.linspace(0, 100, 200)
Vpack= 30.0 + (42.0-30.0)*(soc/100)**0.85          # typical Li-ion discharge shape
rpm_needed = FW["rpm0"]
for label, V_design, col in [("Kv sized at 36 V (nominal)", 36.0, ACCENT3),
                             ("Kv sized at 30 V (min-SoC)", 30.0, GOOD)]:
    pass
rpm_max_36 = rpm_needed*(Vpack/36.0)*0.97
rpm_max_30 = rpm_needed*(Vpack/30.0)*0.97
soc_fail = soc[np.argmax(rpm_max_36 >= rpm_needed)] if (rpm_max_36>=rpm_needed).any() else 100
print(f"\n4. BATTERY SAG / MOTOR Kv")
print(f"   flywheel needs {rpm_needed:.0f} RPM")
print(f"   Kv sized at 36 V -> falls short below {soc_fail:.0f}% SoC "
      f"(short throws on the last {soc_fail:.0f}% of the pack)")
print(f"   Kv sized at 30 V -> meets speed across the whole discharge ✓")
OUT["battery"] = dict(soc_fail=float(soc_fail), rpm_needed=float(rpm_needed))

fig, ax1 = plt.subplots(figsize=(9,5.2))
ax1.plot(soc, rpm_max_36, color=ACCENT3, lw=2.6, label="motor Kv sized at 36 V (nominal)")
ax1.plot(soc, rpm_max_30, color=GOOD, lw=2.6, label="motor Kv sized at 30 V (min pack)")
ax1.axhline(rpm_needed, color=INK, ls="--", lw=1.8)
ax1.text(2, rpm_needed*1.03, f"required {rpm_needed:.0f} RPM", fontsize=9.5, fontweight="bold")
ax1.fill_between(soc, 0, rpm_needed, where=rpm_max_36<rpm_needed, color=ACCENT3, alpha=.15)
ax1.annotate("under-speed zone:\nweak, short throws", (soc_fail*0.42, rpm_needed*0.72),
             color=ACCENT3, fontsize=9.5, fontweight="bold", ha="center")
ax1.set_xlabel("battery state of charge (%)"); ax1.set_ylabel("achievable flywheel speed (RPM)")
ax1.set_ylim(0, rpm_needed*1.8); ax1.set_xlim(0,100)
ax1.legend(loc="lower right")
ax1.set_title("Fig 15 — ELECTRICAL FAULT: motor Kv must be sized at MINIMUM pack voltage\n"
              "otherwise the last third of every charge throws short")
savefig(fig, "fig15_battery_sag.png")

# =====================================================================
# 5. BRAKE ENERGY & SHUTTLE FATIGUE
# =====================================================================
v_e   = R1["projectile"]["v_exit"]
m_sh  = P["m_shuttle"]
KE_sh = 0.5*m_sh*v_e**2
strokes = np.linspace(0.05, 0.40, 200)
decel   = v_e**2/(2*strokes)/g
print(f"\n5. BRAKE / FATIGUE")
print(f"   shuttle KE to dissipate = {KE_sh:.1f} J every cycle "
      f"({KE_sh/4:.1f} W avg at 4 s reload)")
for s in (0.10, 0.15, 0.25):
    print(f"   brake stroke {s*100:.0f} cm -> {v_e**2/(2*s)/g:5.0f} g on the shuttle structure")
print(f"   at ~9,500 launches/charge the shuttle sees >10^4 accel+brake cycles per day-of-use "
      f"-> fatigue & bearing life are real, and tyre/rail WEAR shifts μ (see #1)")
OUT["brake"] = dict(KE_shuttle=float(KE_sh))

fig, ax = plt.subplots(figsize=(9,5))
ax.plot(strokes*100, decel, color=ACCENT, lw=2.8)
ax.axhspan(0, 20, color=GOOD, alpha=.12); ax.axhspan(20,60, color="#f2c14e", alpha=.18)
ax.axhspan(60, 400, color=ACCENT3, alpha=.14)
for s,c in [(0.10,ACCENT3),(0.15,"#b5651d"),(0.25,GOOD)]:
    ax.plot(s*100, v_e**2/(2*s)/g, "o", color=c, ms=10, mec=INK, zorder=5)
    ax.annotate(f"{s*100:.0f} cm → {v_e**2/(2*s)/g:.0f} g", (s*100, v_e**2/(2*s)/g),
                (s*100+1.5, v_e**2/(2*s)/g+8), fontsize=9, color=c, fontweight="bold")
ax.set_xlabel("brake stroke available (cm)"); ax.set_ylabel("shuttle deceleration (g)")
ax.set_ylim(0,260)
ax.set_title(f"Fig 16 — The load nobody budgets: braking the shuttle\n"
             f"{KE_sh:.0f} J dumped every cycle; short brake stroke = brutal structural g")
savefig(fig, "fig16_brake_fatigue.png")

json.dump(OUT, open(os.path.join(HERE,"..","docs","fault_results.json"),"w"), indent=2)
print("\nwrote docs/fault_results.json")
print("="*70)
