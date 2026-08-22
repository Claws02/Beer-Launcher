# 10 · Bill of Materials & Sourcing

> BOM for the **recommended** V1 design — 0.9 m rail with velocity-verify — not
> the 0.6 m baseline the fault study invalidated
> ([08](08_fault_findings.md)). Every line states the **engineering requirement**
> it must satisfy, so parts can be substituted without breaking the model.
>
> ⚠️ **Prices are approximate and were current when this was written.** Links are
> to real, currently-listed products, but stock and price move. The requirement
> column is the durable part; the link is convenience.

---

## Buy in two stages — this matters

**Do not buy the whole machine yet.** The entire design pivots on one unmeasured
number: the real friction coefficient μ of the flywheel-to-shuttle interface.
The model says critical μ = 0.68 with only 20 % margin, and that a damp surface
throws the can 3.4 m short. **If that curve is wrong, the architecture changes.**

| Stage | What it answers | Approx. cost |
|---|---|---|
| **Stage 1 — μ / traction test rig** | Is the traction cliff real? What is μ clean/dusty/damp/sandy? Does the can survive 6 g? | **≈ $965 – 1,500** |
| **Stage 2 — full V1 prototype** | Targeting, safety chain, autonomous cycle | **+ ≈ $745 – 1,550** |

*(Totals are rolled up from the line items below; the Stage 2 upper bound is dominated
by the safety relay and mirror-contact contactor, where prototype-grade alternatives
exist at the low end of each range.)*

Everything in Stage 1 carries over into Stage 2 — nothing is throwaway.

---

## STAGE 1 — μ / Traction Test Rig

### Mechanical

| # | Item | Requirement it satisfies | Qty | ~Cost | Source |
|---|---|---|---|---|---|
| 1.1 | **MGN15H linear rail, 1000 mm + 2 carriages** | ≥ 0.9 m stroke + 0.15 m brake; ≥ 42 N side load; low friction (μ_rail ≈ 0.05) | 1 | $70 | [RatRig](https://ratrig.com/products/linear-rail-mgn15-1000mm-2-x-mgn15c-carriage) · [Amazon MGN15H 1000 mm](https://www.amazon.com/Guides-Linear-MGN15C-L100-1000mm-Carriage/dp/B0BGXGNFZM) |
| 1.2 | **Flywheel discs — Ø200 × 8 mm mild steel, laser cut** | I_total = 0.039 kg·m²; **2 discs stacked = 3.95 kg per flywheel** (laser max steel ≈ 12.7 mm, so stack rather than one 16 mm disc) | 4 | $130 | [SendCutSend](https://sendcutsend.com/materials/laser-cut-steel/) · [OSH Cut](https://www.oshcut.com/) · [Fabworks](https://www.fabworks.com/) |
| 1.3 | **Polyurethane drive roller / tyre** | μ ≥ 0.8 dry on shuttle drive surface; 12.8 m/s rim speed; 42 N preload; **this is the part the whole fault study is about** | 2 | $60–120 | [McMaster friction wheels](https://www.mcmaster.com/friction-wheels) · [McMaster drive rollers](https://www.mcmaster.com/products/drive-rollers/) · [Meridian ML6 drive rollers](https://www.meridianlab.com/products/ml6-stock-sizesdrive-rollers/) |
| 1.4 | **Flywheel shaft + pillow-block bearings** | 12–15 mm shaft, 1226 RPM, radial load from 42 N preload | 2 sets | $45 | McMaster / local bearing supplier |
| 1.5 | **HTD5M timing belt + pulleys, 15 mm — 60T : 15T (4:1)** | ⚠️ **Must be 4:1, not the common 4.9:1 kit** — see Kv note below | 1 set | $50 | [Maedler HTD5M 15 mm](https://maedlernorthamerica.com/product-category/timing-belts-and-pulleys/pulleys-profile-htd/pulleys-htd-5m-belt-width-15-mm/) · [RobotDigg](https://www.robotdigg.com/product/1159/HTD5M-pulley-for-15mm-wide-HTD5M-belt) · [CMT](https://cmtco.com/index.php/product-catalogs/synchronous-timing-pulleys-bushing/5m-htd-synchronous-sprockets2) |
| 1.6 | **Aluminium extrusion frame (2020/2040) + brackets** | Rigid enough that the 57 N drive reaction doesn't deflect the rail | ~4 m | $110 | Misumi / Amazon / [Motedis](https://www.motedis-usa.com/) |
| 1.7 | **Preload springs + adjuster** | **42 N per wheel** at 0.9 m rail (63 N at 0.6 m) — must be *measurable and repeatable* | 2 | $25 | McMaster compression springs |
| 1.8 | **Shuttle stock** (Al plate/extrusion + printed cradle) | Target ≤ 0.6 kg, ideally **0.3 kg** — every gram is thrown away as brake heat | 1 | $50 | local / 3D print |

### Drive & power

| # | Item | Requirement | Qty | ~Cost | Source |
|---|---|---|---|---|---|
| 1.9 | **BLDC motor 6374, 190 Kv, sensored** | ≥ 1226 RPM at flywheel **at 30 V** with 4:1 → needs Kv ≥ ~190. Sensored is required for FOC + startup torque. 500 W class is ample (46 W avg, 63 W cold spin) | 1 | $110–150 | [Flipsky 6374 190 Kv sensored](https://www.amazon.com/Flipsky-Electric-Skateboard-Dustproof-Brushless/dp/B086YN7SSB) · [DIY Electric Skateboard](https://diyelectricskateboard.com/products/electric-skateboard-motor-6374-190kv) |
| 1.10 | **VESC 6-based FOC controller** | FOC, CAN bus, current limit, temp sensing — **and a configurable comms-timeout**, which is what closes fault #8 (CAN loss → "hold last command") | 1 | $150–260 | [Flipsky FSESC 6.7 Pro](https://www.amazon.com/Flipsky-brushless-Surfboard-Electronic-Controller/dp/B0876YMD7R) · [Trampa VESC 6 MkVI](https://trampaboards.com/vesc-6-mkvi--12s-c-1630.html) · [VESC Labs](https://www.vesclabs.com/product/vesc-duet-xs60/) |
| 1.11 | **36 V 10S Li-ion pack + BMS + charger** | 137 J/launch. **180 Wh already gives ~4,700 launches** — 360 Wh is optional margin, not a requirement. Peak draw only 1.3–4 A | 1 | $130–190 | [BtrPower 36 V 10 Ah](https://www.btrpower.com/products/ebike-battery-36v-10ah-li-ion-battery-pack-with-3a-charger-and-bms18650cell) · [American Electric 36 V 10S](https://www.american-electric.co/products/36v-lithium-ion-battery-pack-1) |

### Instrumentation (the point of Stage 1)

| # | Item | Requirement | Qty | ~Cost | Source |
|---|---|---|---|---|---|
| 1.12 | **AS5311 magnetic linear encoder + 2 mm-pole magnetic tape (1 m)** | Measures shuttle velocity → **this is the sensor that enables the velocity-verify/abort feature**. ~2 µm incremental resolution | 1 | $60–90 | [AS5311 at Mouser](https://www.mouser.com/new/ams-osram/ams-as5311-magnetic-encoder/) · [ams OSRAM AS5311](https://ams-osram.com/products/sensor-solutions/position-sensors/ams-as5311-linear-sensor) · tape: Bogen / Machine DRO |
| 1.13 | **Load cell (0–50 kg) + HX711** | Measure the actual wheel preload N — μ is meaningless without a known N | 1–2 | $25 | Amazon / SparkFun |
| 1.14 | **ESP32-S3-DevKitC-1** | Data logging for the bench rig; becomes the supervisor in Stage 2 | 1 | $18 | [DigiKey ESP32-S3-DevKitC-1](https://www.digikey.com/en/products/detail/espressif-systems/ESP32-S3-DEVKITC-1-N8/15199021) · [Mouser N8R8](https://www.mouser.com/en/ProductDetail/Espressif-Systems/ESP32-S3-DevKitC-1-N8R8?qs=7D1LtPJG0i2PiuUUKucutQ%3D%3D) |
| 1.15 | **E-stop, NC mushroom, twist-release** | Buy this **first**, before the motor spins. Non-negotiable even on a bench rig | 1 | $15–30 | Automation Direct / Amazon |
| 1.16 | **Inline fuse + holder, 15 A DC-rated** | Peak 4 A + margin; protects wiring, not the controller | 1 | $12 | Any |

---

## ⚠️ The Kv / belt-ratio trap — apply fault #4 at purchase time

Fault #4 says: **size motor Kv at the *minimum* pack voltage, not nominal.** That
rule decides the belt ratio, and the commonly-sold kit gets it wrong:

| Belt ratio | Flywheel RPM at 30 V (empty pack), 190 Kv | Verdict |
|---|---:|---|
| 3.5 : 1 | 1629 RPM | OK (33 % headroom) |
| **4.0 : 1** | **1425 RPM** | ✅ **specify this** (16 % headroom) |
| 4.9 : 1 *(common off-the-shelf kit)* | 1163 RPM | ⛔ **below the 1226 RPM needed — throws short on a half-empty battery** |
| 5.0 : 1 | 1140 RPM | ⛔ fails |

Buy pulleys as **60T : 15T** separately rather than a pre-matched 4.9:1 kit.

---

## STAGE 2 — Full V1 Prototype (add after Stage 1 validates μ)

### Targeting

| # | Item | Requirement | Qty | ~Cost | Source |
|---|---|---|---|---|---|
| 2.1 | **Qorvo DWM3000EVB UWB modules** | ≥ 3 anchors + 1 tag for 2-D position. ~10 cm precision claimed — **validate it with the motor running** (fault: inverter noise floor) | 4 | $120–200 | [DigiKey DWM3000EVB](https://www.digikey.com/en/products/detail/qorvo/DWM3000EVB/24367408) · [Qorvo store](https://store.qorvo.com/products/detail/dwm3000evb-qorvo/686020/) · [Mouser](https://www.mouser.com/en/new/qorvo/qorvo-dws3000evb-arduino-shield/) |
| 2.2 | **IMU (BNO085 or MPU-6050)** | Launcher tilt/orientation, shock events | 1 | $15–40 | Adafruit / SparkFun |

### Safety chain (hardware, independent of software)

| # | Item | Requirement | Qty | ~Cost | Source |
|---|---|---|---|---|---|
| 2.3 | **DC contactor with auxiliary / mirror contacts** | Closes fault #3 (welded contactor silently disables the E-stop). The aux contact must be **mechanically linked** so the safety relay can detect a weld. *Note: EV-grade parts are electrically overkill at 4 A — you are buying the mirror contact, not the current rating* | 1 | $150–260 | [Gigavac GV200 (Mouser)](https://www.mouser.com/en/new/sensata/gigavac-gv200-dc-contactors) · [DC Components GV200FAB-1](https://dc-components.com/product/gigavac-gv200fab-1/) · [EVTV](https://store.evtv.me/products/gv200) |
| 2.4 | **Dual-channel safety relay** | Monitors the E-stop + contactor mirror contact; ISO 13849 Cat 3 architecture. Pilz is the reference; budget brands (IDEC, Schneider Preventa, Automation Direct) are acceptable for a prototype | 1 | $120–450 | [Pilz PNOZ X range](https://www.pilz.com/en-US/products/relay-modules/safety-relays-protection-relays) · [RS PNOZ X2.8P](https://int.rsdelivers.com/product/pilz/777301/pilz-pnoz-x-pnoz-x28p-emergency-stop-safety-relay/dc-dual-channel-3-safety-contacts/9186686) |
| 2.5 | **Precharge resistor 47–100 Ω, 5 W + relay** | τ = RC ≈ 50–100 ms; wait 3–5 τ; **measure the bus and require ≥ 95 % before closing the main contactor** | 1 | $10 | Any |
| 2.6 | **DC/DC converters 36 V → 12 V and → 5 V** | ⚠️ **Separate rails**: the safety chain must not share a converter with the logic (common-cause failure). Also isolates the supervisor from motor transients (fault #5, brownout) | 2 | $25 | Any |

### Actuation

| # | Item | Requirement | Qty | ~Cost | Source |
|---|---|---|---|---|---|
| 2.7 | **Release solenoid, fast-acting** | **< 20 ms actuation** — must fit inside the 21–41 ms verify window at 0.9 m rail. This is the abort-capable release | 1 | $30–60 | McMaster / Automation Direct |
| 2.8 | **Shuttle return + brake** (belt/spring/eddy) | Dissipate **31.6 J/cycle**; 36 g at 0.15 m stroke. **Size for the dry-fire case (+16 % energy)**, not nominal | 1 | $80–150 | — |
| 2.9 | **Azimuth + elevation drive** (NEMA23 + gearbox) | Restricted safe envelope only for V1, not 360° | 2 | $120 | StepperOnline / Amazon |
| 2.10 | **Cooler, magazine, escapement hardware** | Single-can escapement; positive, no double-feed (fault #12) | 1 | $100–200 | — |

---

## Not on this BOM, deliberately

- **A second flywheel set for the geared option.** Finding #2 says a small drive
  roller on the flywheel shaft cuts flywheel mass from 7.9 kg to under 1 kg. It is
  the right long-term answer, but it changes rim speed and re-opens the containment
  analysis — so measure μ on the simple version first.
- **Camera / vision corridor monitoring.** Needed for the Sec. 25 interlock, but
  it is a Stage 3 item and its fail-blind mode ([07](07_electrical_fault_analysis.md))
  needs designing before buying hardware.
- **A bigger motor.** The report's 500–750 W band is peak/thermal headroom. The
  6374 already exceeds every computed demand (46 W avg, 63 W cold spin).

## Safety note before you power anything

Buy and wire the **E-stop first** (1.15). The flywheel stores ~322 J at 1226 RPM —
low enough that containment is benign, but a 7.9 kg steel rotor is still a rotor.
Add a shroud and an overspeed cutoff before the first spin-up, and remember that a
closed speed loop on a faulty encoder **accelerates** ([07](07_electrical_fault_analysis.md),
fault #1).

---

*Sourcing verified against live listings at time of writing. Prices approximate and
subject to change; confirm stock and specification against the vendor datasheet
before ordering. Requirement columns are derived from the model in `/matlab` and
`/python` and are the durable part of this document.*
