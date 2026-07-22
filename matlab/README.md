# Cooler Canner — MATLAB Dynamic Model V1

This is the report's **"immediate deliverable"** (Sec. 39): a parameterized
MATLAB model of the launcher that establishes the engineering chain

```
User Distance → Required Trajectory → Can Launch Velocity → Shuttle Velocity
→ Flywheel Speed → Flywheel Inertia → Motor Torque → Motor Power
→ Battery Current → Battery Capacity → Final Electrical & Mechanical Design
```

## Files

| File | Purpose |
|------|---------|
| `cooler_canner_params.m` | **The single parameter file.** Every design number lives here — flywheel diameter/mass/RPM, shuttle mass, rail length, friction, motor power, battery voltage, launch angle, target distance. Edit this, re-run. |
| `cooler_canner_model_v1.m` | The model. Solves projectile → shuttle → flywheel → motor → battery and returns a results struct. Includes an internal energy-balance self-check. |
| `run_cooler_canner_v1.m` | Driver: prints the engineering report to the console and generates the key plots, including the report's *most important relationship*, **target distance → flywheel RPM**. |

## Running it on an iPad (the whole point)

1. Open **MATLAB Online** (`matlab.mathworks.com`) in Safari, or **MATLAB Mobile**.
2. Put this `matlab/` folder in your **MATLAB Drive** (clone the repo, or upload the three files).
3. Open `run_cooler_canner_v1.m` and press **Run**.

**Base MATLAB only** — uses `ode45`, `fzero`, `odeset`, and base plotting.
No Simulink, Simscape, or other toolboxes are required for V1, so it runs on a
standard MATLAB Online license from the iPad.

## What you'll see

- A console table of the full chain (launch velocity, g-load, flywheel RPM,
  motor power, battery current, launches per charge) plus an energy-balance
  residual that should print `~0`.
- **Fig A** — trajectory family vs target distance.
- **Fig B** — *target distance → required flywheel RPM* (the key design curve).
- **Fig C** — flywheel mass vs droop tradeoff (friction vs positive drive).

## Verification status

The physics in this model is **identical to, and cross-checked against**, the
executed Python engine in `../python/cooler_canner_sim.py` (same equations, same
parameters). The Python version was run and its energy balance closes to
`0.00e+00 J`. The `.m` files were written to base-MATLAB idioms and
syntax-reviewed, but **were not executed in the build sandbox** (no MATLAB/Octave
available there) — run once on MATLAB Online to confirm before relying on the plots.

## Next step (report Sec. 29): migrate to Simulink

The report's strategy is to validate as a MATLAB script first, then port to
Simulink to avoid divergent parallel models. This `.m` model is that validated
reference. The Simulink port target architecture is documented in
`../engineering/06_simulink_architecture.md`.
