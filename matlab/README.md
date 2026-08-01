# Cooler Canner — MATLAB Model

The full quantitative model of the Cooler Canner, in base MATLAB. This is the
report's "immediate deliverable" (Sec. 39) — a parameterized model establishing

```
User Distance → Required Trajectory → Can Launch Velocity → Shuttle Velocity
→ Flywheel Speed → Flywheel Inertia → Motor Torque → Motor Power
→ Battery Current → Battery Capacity → Final Electrical & Mechanical Design
```

— plus the five **fault studies** that decide what actually gets built.

---

## Run it

```matlab
>> run_all          % everything: verify + V1 model + fault study, with figures
>> run_all(true)    % ...and save PNGs into matlab/figures/
```

That's the only command you need. Everything is driven from
**`cooler_canner_params.m`** — edit that one file, re-run, done.

**Base MATLAB only.** No Simulink, no Simscape, no toolboxes (percentiles and
statistics are computed locally), so it runs on **MATLAB Online** and **MATLAB
Mobile** on an iPad exactly as it does on the desktop.

### Individual entry points

```matlab
>> cc_verify                  % regression check vs the Python engine (32 checks)
>> R  = run_cooler_canner_v1  % V1 chain + 4 figures
>> FS = run_fault_analysis    % 5 fault studies + 6 figures
>> P  = cooler_canner_params; % the parameter struct
>> R  = cooler_canner_model_v1(P);   % just the numbers, no printing
```

---

## Files

### Parameters & entry points
| File | Purpose |
|---|---|
| `cooler_canner_params.m` | **The single parameter file.** Every design number lives here. |
| `run_all.m` | **Start here.** Verify → V1 → faults. |
| `run_cooler_canner_v1.m` | V1 report + figures 1–4 |
| `run_fault_analysis.m` | Fault report + figures 5–10 |
| `cc_verify.m` | **Regression harness** — 32 checks against the Python engine |

### Model library (`cc_*`)
| File | Models |
|---|---|
| `cc_projectile.m` | 2-D flight with quadratic drag (`ode45`), returns landing at catch height |
| `cc_vacuum_velocity.m` | Closed-form drag-free launch speed (reference + root bracket) |
| `cc_required_velocity.m` | Inverse solve: distance → launch speed (`fzero`) |
| `cc_shuttle.m` | Acceleration, g-load, drive force, traction demand, brake load |
| `cc_flywheel.m` | Inertia/speed sizing; the **η = (1−δ)/(2−δ) ≤ ½ slip ceiling** |
| `cc_motor_battery.m` | Recharge power, torque, battery current, launches per charge |
| `cc_traction.m` | **The traction cliff** — lock-up vs slipping, and the verify window |
| `cc_critical_mu.m` | Closed-form critical friction coefficient + margin |
| `cc_launch_timedomain.m` | Coupled shuttle/flywheel ODE with smooth Coulomb traction |
| `cc_thermal.m` | Drive-tyre slip heating → duty-cycle limit |
| `cc_battery_sag.m` | Achievable RPM vs state of charge (motor Kv fault) |
| `cc_flight_vec.m` | Vectorised RK4 flight — thousands of samples at once |
| `cc_monte_carlo.m` | Accuracy error budget (aims with estimate, flies with truth) |
| `cc_aim_map.m` | The controller's distance → commanded-speed table (cached) |
| `cooler_canner_model_v1.m` | Chains the library into the full V1 result |
| `cc_fault_study.m` | Runs all five fault studies + the rail design table |

---

## Why `cc_verify` matters

Three implementations of this physics now exist — Python, MATLAB, and the
browser console. The report (Sec. 29) explicitly warns against divergent
parallel models, so `cc_verify` compares the MATLAB output against golden
values from the executed Python engine (whose energy balance closes to
`0.00e+00 J`).

**Run it after any change to the model.** Current status:

```
RESULT: ALL 32 CHECKS PASSED - MATLAB agrees with the Python engine.
```

Agreement is 0.000 % on nearly every quantity; the one visible difference is
`critical mu` (0.09 %), because MATLAB solves it in closed form while Python
found it by grid scan — the MATLAB value is the more exact of the two.

---

## What it prints

**V1 chain:** launch velocity 10.27 m/s, 9.0 g over 117 ms, flywheel 1226 RPM,
39 g·m² inertia, 46 W recharge, 1.3 A, ~9,460 launches/charge, wall-to-can
efficiency ~17 %, energy-balance residual ~0.

**Fault study:**
- **Traction cliff** — critical μ = 0.68, only 20 % margin; damp → lands 3.4 m
  short, wet+sand → 5.7 m short.
- **Rail design table** — the velocity-verify window (ms available to measure
  exit velocity and *abort the release*) vs rail length and μ. At 0.60 m the
  window vanishes the moment μ degrades; 0.90 m holds 21–41 ms.
- **Accuracy** — Monte Carlo, 3 scenarios, vs a 0.5 m catch radius.
- **Thermal** — tyre ΔT vs fire rate, duty limit.
- **Battery** — Kv sized at 36 V fails below ~54 % SoC.
- **Brake/fatigue** — 31.6 J per cycle; dry-fire makes it *worse*, so size the
  brake for the dry-fire case.

---

## Verification status

- ✅ **Executed end-to-end in GNU Octave 8.4** (headless) — all 32 regression
  checks pass, all 10 figures render and save.
- ✅ Written to **base-MATLAB idioms** and MATLAB/Octave-compatible constructs
  (`ode45` + `odeset` events, `fzero` with a bracket, `print -dpng`, local
  functions, no toolbox calls, no `yline`/`exportgraphics`).
- ⚠️ **Not executed in MathWorks MATLAB itself** (not available in the build
  sandbox). Octave is highly compatible but not identical — run `cc_verify`
  once on your machine to confirm before trusting the plots. It should print
  the same 32 PASS lines.

## Next step (report Sec. 29): migrate to Simulink

This validated `.m` model is the reference for the Simulink port. The target
block architecture is documented in
`../engineering/06_simulink_architecture.md`. Keep **one** physics source of
truth — as blocks move into Simulink, reduce the equivalent `.m` path to a
verification harness rather than maintaining two implementations.
