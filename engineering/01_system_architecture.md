# 01 · System Architecture

> Concept-stage architecture breakdown of the Cooler Canner, mapped from the
> Preliminary Engineering Report into engineering subsystems with their
> interfaces and the design decisions already settled.

## The one-sentence system

> *"Send me a drink."* — the machine locates the recipient, dispenses a cold can
> by gravity, accelerates it on a shuttle driven by pre-spun flywheels, releases
> it into a computed trajectory, and brakes the shuttle for the next shot.

## Two physical modules

The report deliberately splits the product so the **heavy, insulated, stationary**
part and the **light, precise, moving** part are independent.

### Module A — Cooler / Beverage Storage
- Ice or active refrigeration
- Vertical/inclined **can magazine** (gravity-fed)
- **Single-can escapement** — exactly one can released per cycle
- Gravity **transfer ramp** to the launcher loading station

*Design intent:* use gravity wherever possible → fewer motors, less power, less
noise, fewer failure points. The escapement is the only actuated element.

### Module B — Autonomous Launcher
| Block | Function |
|---|---|
| Azimuth platform | rotates launcher horizontally toward the recipient |
| Elevation mechanism | sets launch angle |
| Twin flywheels (Ø200 mm) | energy store + shuttle drive |
| Linear rail + shuttle/cradle | accelerates the can over ~0.6 m |
| Loading station | positions the can passively by geometry |
| Braking + return | eddy-current / regen / soft stop, then belt return |
| 36 V pack + FOC controller + ESP32-S3 | power, motor control, supervision |
| UWB anchors + safety circuit | targeting + hardware launch inhibit |

## Subsystem decomposition & data flow

```
                 ┌─────────────── SUPERVISOR (ESP32-S3) ───────────────┐
                 │  sequencing · UI · UWB solve · safety logic · logging │
                 └───┬─────────┬──────────┬──────────┬─────────┬────────┘
                     │CAN      │           │          │         │
   ┌─────────┐   ┌───▼────┐  ┌▼───────┐  ┌▼──────┐  ┌▼──────┐ ┌▼────────┐
   │ UWB tag │──▶│ UWB    │  │ FOC    │  │shuttle│  │load   │ │ IMU /   │
   │ (user)  │   │anchors │  │motor   │  │encoder│  │cell   │ │ battery │
   └─────────┘   └────────┘  │ctrlr   │  └───────┘  └───────┘ │ monitor │
                             └──┬─────┘                        └─────────┘
   BLDC/PMSM ◀── 3φ ───────────┘
      │ timing belt
      ▼
   Flywheel A / B ══(friction)══▶ Shuttle ──carries──▶ Can ──release──▶ 🎯
```

**Energy path** (physically distinct from the data/control path — this separation
is the whole safety philosophy):

```
Battery(36V) → Fuse → E-Stop → Safety Relay → Main Contactor → Precharge
→ HV Bus → FOC Controller → 3φ BLDC → Timing Belt → Flywheels → Shuttle → Can
```

The supervisor **never** switches motor phase current directly. It requests speed
over CAN; the FOC controller owns commutation, current limiting, and motor
protection. The E-stop **physically** opens the motor power path — software cannot
close it.

## Design decisions already locked (report Sec. 40)

- ✅ Separate cooler + launcher; gravity feed between them
- ✅ Flywheel-driven **shuttle** (flywheels contact the shuttle, **not** the can)
- ✅ Can released from shuttle after acceleration; shuttle braked & returned
- ✅ BLDC/PMSM + FOC; 24–36 V; dedicated motor controller; ESP32-S3 supervisor
- ✅ UWB targeting; linear encoder for shuttle; closed-loop flywheel RPM
- ✅ Hardware safety independent of software
- ✅ MATLAB-first modeling → Simulink/Simscape; Onshape CAD; digital-twin calibration

## Why shuttle, not direct-squeeze (report Sec. 7)

A pitching-machine architecture squeezes the **can** between wheels. The can is a
thin-walled pressure vessel; concentrated sidewall force risks denting, variable
friction between can brands, temperature sensitivity, and foam. The shuttle carries
the can through its **strong ends / a cradle**, and the wheels grip the **shuttle's**
replaceable drive surfaces instead. This trades a can-damage risk for added moving
mass and a drive-slip problem — see [02](02_physics_derivations.md) and
[05](05_findings_and_recommendations.md).

## The V1 modeling scope

This repo implements **Model 1–3** of the report's ladder (Sec. 28): analytical
physics + numerical dynamics + motor/electrical. Model 4 (closed-loop control) and
Model 5 (UWB/azimuth/wind) are architected in
[06_simulink_architecture.md](06_simulink_architecture.md) as the Simulink port target.
