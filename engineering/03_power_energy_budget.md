# 03 · Power & Energy Budget

> Per the CLAW hardware discipline: every design carries a power budget with
> explicit margin (target ≥2×). Here is the launcher's, plus the electrical-path
> sizing that follows from it. Baseline: 10 m lob, friction-drive (honest) case.

## Per-launch energy account

| Stage | Energy | Note |
|---|---:|---|
| Can kinetic energy (useful output) | **20 J** | $\tfrac12 m_c v_e^2$ |
| Shuttle body KE (braked away) | 31 J | recoverable with regen braking |
| Rail friction work | ~0.3 J | negligible |
| **Flywheel energy released** | **116 J** | slip loss dominates |
| Slip loss (friction drive) | 64 J | → **positive drive removes most of this** |
| Electrical energy drawn from pack | **137 J** | ÷ $\eta_m\eta_c$ |

**Wall-to-can efficiency ≈ 17 %** (friction) → **~32 %** (positive drive).

## Continuous power budget

The flywheel is an energy buffer, so **average** motor power ≪ peak launch power.

| Mode | Power | Battery current @36 V |
|---|---:|---:|
| Auxiliary (ESP32, UWB, sensors, display) | 12 W | 0.3 A |
| Flywheel recharge, 4 s reload | **46 W** | 1.3 A |
| Cold spin-up (0→1226 RPM in 6 s) | 63 W | 1.8 A |
| Aggressive 1 s reload | ~150 W | 4.2 A |

### Motor rating check (report says 500–750 W continuous)
The **average** recharge demand is ~46 W. The 500–750 W figure is justified as
**peak/thermal headroom**, not steady draw — useful for:
- Fast (≤1 s) reload for rapid-fire,
- Cold-start spin-up,
- Longer-range shots (20 m ≈ 2× the energy of 10 m),
- ≥2× margin per CLAW rule.

✅ A 500 W-class BLDC/PMSM gives **>3× margin** on average power and ~1 s reload
capability. It is not oversized once peak and range are considered — but a 250–300 W
motor would already serve the 10 m / 4 s baseline with margin.

## Battery sizing

| | Value |
|---|---|
| Candidate pack (report) | 36 V, 10 Ah, **360 Wh** |
| Launch energy | 137 J = 0.038 Wh |
| **Launches per charge** | **~9,500** (friction) / ~18,000 (positive drive, 72 J/shot) |
| Aux-only runtime | ~30 h at 12 W |

**The pack is not energy-limited — it is peak-current / BMS / mechanical-protection
limited.** At these currents (1–4 A) even a modest 10s Li-ion pack with a standard
BMS is comfortable. A **smaller, lighter pack (e.g., 180 Wh)** still gives ~4,700
shots — plenty for a day — and cuts launcher weight. Final capacity should be driven
by *desired runtime + azimuth/elevation/return actuator loads + camera*, not by the
flywheel motor.

## Electrical-path component sizing (first pass)

Using peak ~4 A (1 s reload) with margin, and NFPA 79 / good-practice derating:

| Component | First-pass spec | Basis |
|---|---|---|
| Main fuse | 10–15 A fast | ≥2× peak, protects wiring |
| Main contactor | 20 A / 48 VDC | DC-rated, arc-safe |
| Precharge resistor | sized to bus cap, ~1 s τ | inrush limit |
| HV bus wire | 14–16 AWG | 4–8 A cont. with derate |
| DC/DC (aux) | 36→12/5 V, 30 W | ESP32+UWB+sensors+display |
| E-stop | dual-channel, motor-path | ISO 13850 Cat 0/1 |

> These are **placeholders to be finalized after** the closed-loop and range
> requirements are set (report Sec. 39). Wire gauge, fuse, contactor, and SCCR
> (UL 508A Supplement SB weakest-link) belong to the detailed-design phase, not V1.

## Standards context

The launcher is **machine controls**, not building power — so the governing stack
is **NFPA 79** (machine electrical), **UL 508A** (panel/SCCR), **ISO 13849-1**
(safety-function Performance Level) and **ISO 13850** (E-stop). Editions move; verify
the current edition (NFPA 79:2024, UL 508A rev. 2025) at detailed design. See
[04_safety_failure_modes.md](04_safety_failure_modes.md).

## Thermal note

At 46 W average with an 88 %-efficient motor, motor loss is ~6 W — trivial thermally.
The 500 W peak case dissipates ~60 W transiently; a modest heatsink + the temperature
sensor in the launch interlock covers it. **LiPo/thermal is not a first-order risk
here** because currents are low — unlike a direct-drive launcher that would pull tens
of amps. The flywheel buffer *is* the thermal mitigation.
