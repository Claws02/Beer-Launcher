#!/usr/bin/env python3
"""
Cooler Canner - SCALED $50 TEST RIG
====================================

The full machine is a ~$2,000 build (motor, ESC, 36 V pack, 1 m linear rail).
This computes a 3D-printed bench rig that costs under $50 and still answers the
single most valuable open question: **is the traction cliff real, and what is mu
for our actual drive surfaces?**

THE KEY IDEA - DYNAMIC SIMILARITY
---------------------------------
The traction cliff is governed by the design droop, and

    droop = m_move / (M_eff + m_move) = 1 / (ratio + 1),   ratio = M_eff/m_move

so droop depends ONLY on the mass ratio, not on absolute mass or speed. Match the
ratio and you reproduce droop, the slip efficiency eta = (1-d)/(2-d), the lock-up
speed fraction, and the entire SHAPE of the cliff - at 1/20th the energy and cost.

What the rig validates : cc_traction.m (the riskiest model), real mu on real
                         printed surfaces, contamination sensitivity, lock-up
                         distance, and whether a verify window exists.
What it does NOT test  : trajectory/range (an empty can is drag-dominated and a
                         poor aero proxy), and the full machine's absolute loads.

Run:  python3 python/scaled_rig.py
"""

import json, math, os

HERE = os.path.dirname(__file__)
R1 = json.load(open(os.path.join(HERE, "..", "docs", "results.json")))
P, SH, FW = R1["params"], R1["shuttle"], R1["flywheel"]["friction"]

g = 9.81

# ---------------------------------------------------------------- full machine
M_full = FW["I_total"] / P["r_fw"] ** 2      # effective flywheel mass at the rim
m_full = SH["m_move"]
ratio  = M_full / m_full
droop_full = m_full / (M_full + m_full)
eta_full   = (1 - droop_full) / (2 - droop_full)

print("=" * 74)
print("COOLER CANNER - SCALED $50 PRINTED TEST RIG")
print("=" * 74)
print(f"\nFULL MACHINE   M_eff {M_full:.3f} kg | m_move {m_full:.3f} kg"
      f" | ratio {ratio:.2f}")
print(f"               droop {droop_full*100:.1f} %  ->  eta_slip {eta_full:.3f}")
print("\nMatch the RATIO and the cliff physics is reproduced exactly.\n")

# ---------------------------------------------------------------- printed rig
RHO_PLA = 1240.0          # kg/m^3, ~100 % infill
D_fw    = 0.100           # printed flywheel diameter [m]
t_fw    = 0.020           # printed flywheel thickness [m]
r_fw    = D_fw / 2

m_disk = RHO_PLA * math.pi * r_fw**2 * t_fw
M_eff  = 2 * (0.5 * m_disk)               # two solid discs referred to the rim
m_move = M_eff / ratio                    # moving mass that matches the ratio

droop = m_move / (M_eff + m_move)
eta   = (1 - droop) / (2 - droop)

print("-" * 74)
print(f"PRINTED RIG    2 x PLA disc, D {D_fw*1000:.0f} mm x {t_fw*1000:.0f} mm"
      f"  ->  {m_disk*1000:.0f} g each, M_eff {M_eff*1000:.0f} g")
print(f"               moving mass to match ratio: {m_move*1000:.0f} g"
      f"  = empty can 15 g + printed shuttle {m_move*1000-15:.0f} g")
print(f"               droop {droop*100:.1f} %  ->  eta_slip {eta:.3f}"
      f"   (full machine {droop_full*100:.1f} %, {eta_full:.3f})")

err = abs(eta - eta_full) / eta_full * 100
print(f"               slip-efficiency match: {err:.2f} % error  <- dynamic similarity\n")

# ---------------------------------------------------------------- operating pt
print("-" * 74)
print("OPERATING POINTS")
rows = []
for v_exit in (3.0, 4.0, 5.0, 6.0):
    v_surf = v_exit / (1 - droop)
    rpm    = v_surf / r_fw * 60 / (2 * math.pi)
    KE_mv  = 0.5 * m_move * v_exit**2
    E_rel  = KE_mv / eta
    E_st   = 0.5 * M_eff * v_surf**2
    P_spin = E_st / 3.0                        # spin up in 3 s
    rows.append((v_exit, v_surf, rpm, KE_mv, E_rel, E_st, P_spin))
    print(f"  exit {v_exit:.1f} m/s | rim {v_surf:4.2f} m/s = {rpm:5.0f} RPM"
          f" | releases {E_rel:.2f} J | stores {E_st:4.1f} J"
          f" | spin-up {P_spin:.1f} W mech")

# ---------------------------------------------------------------- rail + preload
print("\n" + "-" * 74)
print("RAIL LENGTH & PRELOAD  (printed rail, so keep it short)")
for v_exit in (4.0, 6.0):
    for L in (0.20, 0.25, 0.30):
        a = v_exit**2 / (2 * L)
        F = m_move * a
        for mu in (0.8,):
            N = F / (2 * mu)
            print(f"  exit {v_exit:.0f} m/s, lock-up in {L*100:.0f} cm ->"
                  f" {a:5.0f} m/s^2 ({a/g:4.1f} g), drive {F:4.2f} N,"
                  f" preload {N:4.2f} N/wheel ({N/g*1000:3.0f} gf)")
    print()

# ---------------------------------------------------------------- containment
print("-" * 74)
print("IS A PRINTED FLYWHEEL SAFE?")
v_rim = rows[-1][1]
sigma = RHO_PLA * v_rim**2                    # ~rho*v^2 hoop stress, thin-rim approx
PLA_UTS = 50e6
print(f"  worst rim speed here      : {v_rim:.1f} m/s")
print(f"  approx hoop stress        : {sigma/1e3:.1f} kPa")
print(f"  PLA tensile strength      : {PLA_UTS/1e6:.0f} MPa")
print(f"  safety factor             : {PLA_UTS/sigma:,.0f}x   -> inherently safe")
print(f"  stored energy             : {rows[-1][5]:.1f} J (a dropped phone is ~5 J)")
print("  Still: print >=4 perimeters, keep fingers clear, wear eye protection.")

# ---------------------------------------------------------------- velocimeter
print("\n" + "-" * 74)
print("FREE VELOCIMETER - launch horizontally off a bench, measure where it lands")
print("      v = x * sqrt(g / (2h))      no sensor, no electronics")
for h in (0.90,):
    tf = math.sqrt(2 * h / g)
    print(f"  bench height {h:.2f} m -> fall time {tf:.3f} s")
    for v in (3, 4, 5, 6):
        x = v * tf
        dv = (0.02 / x) * 100
        print(f"     {v} m/s lands {x:.2f} m out"
              f"  |  +/-2 cm tape error = +/-{dv:.1f} % on velocity")
print("  That beats most hobby chronographs, for $0.")

# ---------------------------------------------------------------- test matrix
print("\n" + "-" * 74)
print("THE EXPERIMENT (this is the whole point)")
print("""  For each drive-surface condition, sweep preload and measure exit velocity:

    1. clean + dry            (baseline mu)
    2. dusted with talc/sand  (the 'beach' case)
    3. lightly misted water   (the 'damp morning' case)
    4. water + fine sand      (worst case)

  Plot exit velocity vs preload for each. The model predicts a FLAT region
  (locked, velocity set by RPM) and a SLOPED region (slipping, velocity falls).
  If you see that knee -> cc_traction.m is validated and the 0.9 m rail
  recommendation stands. If exit velocity is flat everywhere -> the cliff is
  not real at these surfaces and the rail can stay short.""")

out = dict(ratio=ratio, M_eff=M_eff, m_move=m_move, droop=droop, eta=eta,
           m_disk=m_disk, D_fw=D_fw, t_fw=t_fw,
           points=[dict(v_exit=r[0], v_surf=r[1], rpm=r[2], E_release=r[4],
                        E_stored=r[5], P_spin=r[6]) for r in rows])
json.dump(out, open(os.path.join(HERE, "..", "docs", "rig_results.json"), "w"), indent=2)
print("\nwrote docs/rig_results.json")
print("=" * 74)
