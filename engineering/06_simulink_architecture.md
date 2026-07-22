# 06 · Simulink / Simscape Port Architecture

> The report's strategy (Sec. 29): validate the physics as a MATLAB **script**
> first, then migrate to Simulink to avoid divergent parallel models. The `.m`
> model in `/matlab` is that validated reference. This document is the **port
> target** — the block architecture to build in Simulink/Simscape once V1 is
> confirmed on hardware. No `.slx` binary is committed (they don't diff or review
> in git); this spec is the source of truth for whoever builds it.

## Model ladder (report Sec. 28) — where we are

| Model | Scope | Status |
|---|---|---|
| 1 · Analytical physics | masses, geometry, RPM, angle | ✅ done (`.m` + Python) |
| 2 · Numerical dynamics | time-dependent accel, droop, slip | ✅ done (time-domain sim) |
| 3 · Motor / electrical | battery, motor, torque, current, η | ✅ done |
| 4 · Control system | distance→RPM command, feedback | ▶ **Simulink target below** |
| 5 · Full system | UWB, azimuth/elevation, wind, safety | ▶ Simulink/Stateflow target |

## Top-level Simulink block diagram

```
┌─────────────┐   target_dist   ┌───────────────────┐  v_e*  ┌──────────────────┐
│ UWB / User  │────────────────▶│ Trajectory Solver │───────▶│ RPM Command Map  │
│ Position    │   wind, angle   │ (MATLAB Function) │        │ ω0* = f(v_e,δ)   │
└─────────────┘                 └───────────────────┘        └───────┬──────────┘
                                                                     │ ω0*
                     ┌───────────────────────────────────────────────▼─────────┐
                     │                 FLYWHEEL SPEED CONTROLLER (PI)           │
                     │        e = ω0* − ω_meas  →  torque request               │
                     └───────────────┬──────────────────────────────┬──────────┘
                                     │ T_req                         │ ω_meas
                     ┌───────────────▼───────────┐        ┌──────────┴──────────┐
                     │  Simscape Electrical:     │        │  Simscape driveline: │
                     │  Battery(R_int) → FOC →   │──T,ω──▶│ Flywheel inertia I,  │
                     │  PMSM (η, I_limit)        │◀─load──│ contact/traction     │
                     └───────────────────────────┘        │ model → Shuttle mass │
                                                          └──────────┬───────────┘
                                                                     │ v_shuttle
                     ┌───────────────────────────────────────────────▼─────────┐
                     │  Release logic → Projectile (Simscape Multibody or       │
                     │  MATLAB Fcn drag ODE) → landing point vs. target         │
                     └──────────────────────────────────────────────────────────┘
                                     ▲
                     ┌───────────────┴──────────────┐
                     │  Stateflow: LAUNCH INTERLOCK  │  (10-condition AND, fail-safe)
                     └───────────────────────────────┘
```

## Block-by-block port notes

| Simulink block | Ports from the `.m` model | Simscape domain |
|---|---|---|
| **Trajectory Solver** | `required_v0()` → reuse as MATLAB Function block | — |
| **RPM Command Map** | `ω0 = v_e /(r(1-δ))` | — |
| **Battery** | `V_batt`, `R_int` | Simscape Electrical (Battery + series R) |
| **FOC + PMSM** | `eta_motor`, `eta_ctrl`, torque/current limits | Simscape Electrical (PMSM + FOC ref) |
| **Flywheel** | `I_total` | Simscape (Inertia) |
| **Traction/contact** | smooth $\tanh$ traction, `mu_wheel`, `N` | Simscape (translational friction) or MATLAB Fcn |
| **Shuttle** | `m_move`, `mu_rail`, rail limit event | Simscape (Mass + Translational Friction + Hard Stop) |
| **Projectile** | drag ODE from `drag_traj()` | Simscape Multibody or MATLAB Fcn |
| **Interlock** | Sec. 25 conditions | **Stateflow** chart |

## Control loops to add in Model 4

1. **Flywheel RPM loop** — PI on $\omega_0^*-\omega_{meas}$; the flywheel is the
   controlled plant, motor torque the actuator. Tune for the 4 s reload.
2. **Shuttle exit-velocity trim** — closed-loop on the shuttle encoder so real slip
   is compensated by a small pre-spin bump (the digital-twin calibration in Sec. 27).
3. **Ready-to-fire supervisor** — gates the interlock on `ω_meas ≥ ω0* − tol`.

## Licensing note for iPad development

- **Model 1–3** (this repo) run on **base MATLAB Online** — no toolboxes — so they
  work today from an iPad.
- **Model 4–5** need **Simulink Online**, **Simscape**, and **Stateflow**, whose
  availability on MATLAB Online depends on the license. Confirm entitlement before
  committing to the Simulink port; if unavailable on iPad, the base-MATLAB `.m`
  model remains the portable reference and Simulink work happens on a desktop.

## Migration rule (avoid divergent models)

The report is explicit: **one physics source of truth.** As blocks move into
Simulink, delete the equivalent analytical path from the `.m` model or reduce it to
a *verification harness* that checks the Simulink output against the closed-form
result at the design point. Never maintain two independent physics implementations —
that is how the digital twin drifts from reality.
