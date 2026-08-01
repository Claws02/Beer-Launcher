# 07 · Electrical Fault Analysis & Interlock Integrity

> **The correction this document exists to make:** the report's Sec. 25 interlock
> is a 10-input AND gate. An AND gate fed by *lying sensors* is still a lie. The
> V1 safety doc listed hazards; this one analyses **failures** — how each input
> fails, which direction it fails in, and whether the machine can tell.
>
> Governing: **ISO 13849-1** (PL/architecture), **ISO 13850** (E-stop),
> **IEC 60947-4-1 Annex F** (mirror contacts), **NFPA 79** (machine electrical).

---

## The governing rule

> **Every safety input must be biased so that its most likely failure — open
> circuit, disconnection, loss of power, loss of comms, frozen data — reads as
> UNSAFE.**

A sensor that fails toward "everything is fine" is worse than no sensor, because
it manufactures confidence. The table below classifies each interlock input by
**failure direction**.

## Interlock integrity matrix

| # | Interlock condition | Sensor | Realistic failure | Fails… | Detectable? | Required diagnostic |
|---|---|---|---|---|---|---|
| 1 | CAN PRESENT | optical / limit | contaminated → **stuck TRUE** | ⛔ **Dangerous** (dry-fire) | yes | require a TRUE→FALSE→TRUE transition each cycle; cross-check load cell |
| 2 | SHUTTLE HOME | limit switch | shorted / stuck closed | ⛔ **Dangerous** (fire into a jam) | yes | AND the switch with the linear encoder position |
| 3 | FLYWHEEL READY | encoder | frozen count at/above target | ⛔ **Dangerous** (weak throw) | yes | "expect motion": signal *must change* during commanded ramp; cross-check motor current |
| 4 | FLYWHEEL READY | encoder | **half-rate / lost channel** | ⛔⛔ **Runaway** (see below) | only w/ independent sense | independent overspeed channel + hard RPM ceiling |
| 5 | TARGET VALID/VERIFIED | UWB | **stale packet** accepted | ⛔ **Dangerous** (aims where they *were*) | yes | packet age < 300 ms + monotonic sequence + two consecutive consistent fixes |
| 6 | CORRIDOR CLEAR | camera / ToF | frozen frame, obscured lens | ⛔ **Dangerous** (blind reads "clear") | partly | default = NOT clear; frame-to-frame noise heartbeat; watchdog |
| 7 | NO SYSTEM FAULT | firmware | latch cleared by a crash/reboot | ⛔ Dangerous | yes | latch faults in **hardware**, not RAM; clear only by deliberate operator action |
| 8 | E-STOP CLOSED | NC contact | **contactor welded downstream** | ⛔⛔ **Critical** (E-stop is now decorative) | **only with mirror contacts** | IEC 60947-4-1 mirror/mechanically-linked aux contact monitored by safety relay |
| 9 | BATTERY OK | BMS over comms | comms drop → last value "OK" | ⛔ Dangerous | yes | staleness timeout → fault |
| 10 | MOTOR TEMP OK | NTC thermistor | **open circuit reads "cold"** | ⛔ Dangerous | yes | **range-check**: any reading outside a plausible band (−20…+150 °C) = fault |

**Design consequence:** 8 of the 10 interlock inputs have a credible
*fail-dangerous* mode. Two of them (#4, #8) are **critical**. The interlock as
written in the report cannot be implemented safely without the diagnostics in the
right-hand column.

---

## The five electrical faults that will actually bite

### ⛔ 1. Encoder failure in a closed speed loop causes **overspeed**, not underspeed
This is the counter-intuitive one and the most dangerous single fault in the
design. If the flywheel encoder loses a channel or drops counts, the speed loop
*under-reads* the true speed, decides the wheel is slow, and **commands more
torque**. The wheel accelerates past the commanded RPM until something gives.

Closed-loop control converts a benign sensor fault into a runaway.

**Mitigation (all three, not one):**
- An **independent** speed channel (second sensor, or motor back-EMF estimate) that
  does not share the encoder's failure mode.
- A **hard RPM ceiling** enforced in the FOC controller, below the containment limit.
- A **plausibility check**: commanded torque vs. measured acceleration vs. current.
  A wheel that draws current but never accelerates is a fault, not a slow wheel.

### ⛔ 2. Welded main contactor silently disables the E-stop
Switching a contactor into a discharged DC bus (no precharge), or opening it under
load, pits and eventually **welds** the contacts. Once welded, the E-stop still
*clicks*, the light still changes, and motor power never actually opens. The
failure is invisible until the day it matters.

**Mitigation:**
- **Mirror contacts** (mechanically linked aux, IEC 60947-4-1 Annex F) monitored by
  the safety relay: if the aux doesn't follow the main, latch a fault and refuse to arm.
- Always **ramp motor to zero, then open** the contactor — never switch under load.
- Precharge (below) so the contactor never sees inrush.
- Use a **DC-rated** contactor. AC-rated devices do not reliably break DC arcs.

### ⚠️ 3. Precharge — get the numbers right
Closing onto the FOC controller's bus capacitance from 36 V is limited only by ESR
and wiring — hundreds of amps for a few milliseconds.

| Quantity | Value |
|---|---|
| Bus capacitance (typical FOC ctrlr) | ~1000 µF |
| Precharge resistor | 47–100 Ω |
| Time constant τ = RC | 47–100 ms |
| Wait before closing main | 3–5 τ ≈ **0.5 s** |
| Energy per cycle into resistor ½CV² | **0.65 J** (a 2 W part is ample) |

**Do not run precharge open-loop on a timer.** Measure the bus and require
≥ 95 % of pack voltage before closing the main contactor. If the bus never gets
there, the precharge resistor is open — abort instead of closing into a dead bus.

### ⛔ 4. CAN loss → "hold last command" → unsupervised spinning flywheel
Many FOC controllers **maintain the last commanded speed** when the command link
drops. If the ESP32 crashes with the flywheel at 1226 RPM, the wheel keeps
spinning indefinitely with no supervision, no interlock evaluation, and no thermal
watch.

**Mitigation:** the motor controller must implement a **comms watchdog** — no valid
frame within *N* ms → ramp to zero and disable. **Verify this is configurable on the
candidate controller; if it isn't, that disqualifies the controller.** Pair it with a
supervisor watchdog that faults to a safe state.

### ⚠️ 5. Brownout mid-cycle leaves the machine in an unknown state
Motor current transients (or a loose connector) brown out the ESP32 mid-launch. On
reboot the supervisor knows nothing: shuttle position, can presence, flywheel speed
are all unknown — but a naive boot sequence will happily re-home the shuttle *into*
a loaded can, or assume a freewheeling flywheel is stopped.

**Mitigation:**
- Boot into an explicit **UNKNOWN → SAFE** state; never auto-resume a launch.
- **Read** flywheel speed before commanding anything (it may be freewheeling).
- Re-home with motor power disabled.
- Persist a *cycle-in-progress* flag in NVS so the machine knows it rebooted mid-cycle
  and demands acknowledgement.
- **Separate the logic rail from the motor bus** (own DC/DC + bulk capacitance) so
  motor transients cannot reset the supervisor.

---

## Common-cause failure — the architectural trap

If a **single DC/DC converter** feeds the supervisor, the sensors, *and* the safety
logic, then one converter failure blinds every interlock input simultaneously — and
each one fails in whatever direction its bias happens to give. Ten independent
checks become one shared failure.

**Rule:** the **safety chain (E-stop → safety relay → contactor) must be hardwired
and must not depend on the logic rail at all.** It should de-energise when *any*
supply fails. Software sits on top of that chain, never inside it.

## EMI — a 36 V inverter beside mV-level sensors

| Victim | Mechanism | Mitigation |
|---|---|---|
| Quadrature encoder | PWM dV/dt coupling → false counts → wrong velocity, missed release | differential (RS-422) encoders or shielded twisted pair; **never** bundle with motor phases |
| Load cell (mV signal) | inverter noise swamps the bridge | instrumentation amp + ADC **at the cell**; digitise immediately; shielded |
| UWB (3.5–6.5 GHz) | DC/DC broadband noise raises the receiver noise floor; flywheel shroud creates an RF shadow | dedicated filtered supply; antenna physically far from inverter and outside the metal shroud |

> **Validate UWB ranging with the motor running.** Bench-testing targeting with the
> drivetrain idle is the single easiest way to ship a targeting bug.

## Power-path protection

- **Fuse coordination:** peak ~4 A (1 s reload), cold spin-up 1.8 A → a 10–15 A
  fuse is loose enough to avoid nuisance trips and still protects the wiring. A fuse
  does **not** protect against partial shorts — that is the job of the BMS overcurrent
  and the controller's current limit.
- **Reverse polarity:** a series diode wastes ~0.5 V continuously. Prefer an ideal-diode
  / P-FET, or a **keyed connector that physically cannot be reversed** (best).
- **Motor Kv:** size at the **minimum** pack voltage, not nominal — see
  [08_fault_findings.md](08_fault_findings.md), Fig 15.

## ISO 13849-1 architecture — what actually achieves PL d

The V1 doc said "target PL d" without saying how. PL d for the *"do not launch at an
unintended person"* function requires **Category 3** architecture:

- **Dual-channel** target verification and corridor monitoring (two diverse channels;
  a single camera is not Cat 3),
- **Single-fault tolerance**: no single failure may cause loss of the safety function,
- **Diagnostic coverage ≥ 90 %** — which is exactly what the right-hand column of the
  interlock matrix buys you,
- **Monitored E-stop** with mirror contacts (fault detection at the contactor).

Formal SISTEMA calculation belongs to detailed design — but the *architecture* must be
chosen now, because retrofitting a second channel later is a redesign, not a change.
