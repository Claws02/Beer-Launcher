# 🥤 Cooler Canner — Preliminary Engineering & Dynamic Model V1

**An autonomous flywheel-driven-shuttle beverage launcher.** You ask for a drink;
the system finds you, dispenses a cold can, accelerates it on a shuttle, and lobs
it to your hands.

This repository is the **quantitative engineering pass** on the concept described
in the Preliminary Engineering Report. It turns the narrative into numbers: it
resolves the report's central chain —

```
User Distance → Required Trajectory → Can Launch Velocity → Shuttle Velocity
→ Flywheel Speed → Flywheel Inertia → Motor Torque → Motor Power
→ Battery Current → Battery Capacity → Final Electrical & Mechanical Design
```

— with a verified physics model, a parameterized MATLAB V1, and a live
**iPad-friendly console** you can open in a browser.

---

## 📱 View it on an iPad (three ways)

| Want to… | Open |
|---|---|
| **Play with the live model** (sliders, charts, updates on-device) | **`docs/index.html`** — open directly, or via GitHub Pages once enabled: `https://<user>.github.io/Beer-Launcher/` |
| **Run the real model in MATLAB** on the iPad | `matlab/` in **MATLAB Online** / **MATLAB Mobile** — see [`matlab/README.md`](matlab/README.md) |
| **Read the engineering** with plots | the [`engineering/`](engineering/) docs (render right here on GitHub) |

> The console is a single self-contained HTML file — no installs, no network,
> no accounts. It runs the same physics as the Python engine, live, in Safari.

**Enable GitHub Pages:** repo *Settings → Pages → Source: Deploy from branch →
`/docs` folder*. The console is then a shareable link that works on any iPad.

---

## What's in here

```
Beer-Launcher/
├── docs/
│   ├── index.html          ← the live iPad console (self-contained)
│   ├── results.json        ← machine-readable results (single source of truth)
│   └── figures/            ← 10 publication figures (PNG, from the Python engine)
├── matlab/                 ← Cooler Canner Dynamic Model V1 (the report's ask)
│   ├── cooler_canner_params.m     ← ONE parameter file — edit everything here
│   ├── cooler_canner_model_v1.m   ← the model (projectile→shuttle→flywheel→motor→battery)
│   └── run_cooler_canner_v1.m     ← driver: prints report + plots
├── python/
│   └── cooler_canner_sim.py        ← verified engine; regenerates every figure + results.json
└── engineering/            ← the written analysis
    ├── 01_system_architecture.md
    ├── 02_physics_derivations.md
    ├── 03_power_energy_budget.md
    ├── 04_safety_failure_modes.md
    ├── 05_findings_and_recommendations.md
    └── 06_simulink_architecture.md
```

---

## Headline results (baseline: catchable 10 m lob, 40°, 355 mL can)

| Quantity | Value | Note |
|---|---:|---|
| Required launch velocity | **10.3 m/s** (37 km/h) | drag-corrected; vacuum ref 10.1 m/s |
| Can arrival speed | 9.7 m/s (17.5 J) | firm but catchable — see safety notes |
| Shuttle acceleration | **9.0 g** over 117 ms | rail 0.6 m; foam risk is the #1 unknown |
| Flywheel spin-up | **1226 RPM**, rim 12.8 m/s | Ø200 mm, twin |
| Flywheel inertia (total) | 39 g·m² | friction-drive sizing |
| Energy released / launch | 116 J | of which only ~20 J reaches the can |
| **Wall-to-can efficiency** | **~17 %** | ⚠ friction-drive slip dominates — key finding |
| Motor recharge power | 46 W avg (4 s reload) | report's 500–750 W is peak/margin, not average |
| Peak battery current | 1.3 A | 36 V pack barely sags |
| Launches per charge | **~9,500** | 360 Wh pack; a full day trivially |

Full numbers, live and adjustable, in `docs/index.html`.

---

## The three findings that matter most

1. **A friction flywheel-drive from rest is capped near 50 % efficiency** (the
   classic clutch-launch slip limit) — at 20 % droop it's ~44 %, dragging
   wall-to-can efficiency to ~17 %. A **positive/CVT-matched drive is the single
   biggest lever**, roughly halving flywheel, motor, and battery demand. → [details](engineering/05_findings_and_recommendations.md)
2. **Direct rim-contact locks flywheel speed to the (low) launch speed**, forcing
   a heavy ~7.8 kg wheel at just 1226 RPM. **A small drive roller on the flywheel
   shaft** decouples them and sheds most of that mass.
3. **The launcher is easy; the aiming is hard.** 10 m needs a trivial 10 m/s.
   The real engineering and product-liability risk is UWB targeting accuracy and
   wind — not launch power.

---

## Verification status

- ✅ **Python engine executed** — energy balance closes to `0.00e+00 J`; time-domain
  launch sim (10.32 m/s) matches the analytical target (10.27 m/s); all 10 figures rendered.
- ✅ **Live console executed** in headless Chromium at iPad + phone widths — no JS
  errors; live values match the Python engine to displayed precision; interactions verified.
- ⚠️ **MATLAB `.m` files not executed here** (no MATLAB/Octave in the build sandbox).
  Physics is identical to the executed Python engine and was syntax-reviewed — run
  once on MATLAB Online to confirm the plots.
- ⛔ **Not yet validated against hardware.** Friction coefficients, slip, drag, foam
  vs. g, and UWB accuracy are estimates until the Stage-2+ bench tests (report Sec. 34).

## Reproduce

```bash
pip install numpy scipy matplotlib
python3 python/cooler_canner_sim.py     # regenerates figures + results.json
```

---

*Preliminary engineering, concept stage. Numbers are for architecture sizing, not
final component ratings. This is engineering analysis, not legal or safety
certification — target-safety and flywheel containment need formal review before
any launch toward a person.*
