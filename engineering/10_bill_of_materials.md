# 10 · Bill of Materials & Sourcing

> **Stage 0 — the $50 printed test rig — is the BOM you buy now.** The full
> machine is priced further down for later; at ~$2,000 it is not a prototype, it
> is a product build.
>
> ⚠️ Prices are approximate and were current when written. Links are to real
> listings, but stock and price move. The **requirement** column is the durable
> part; the link is convenience.

---

## The honest constraint

**$50 cannot build the 10 m full-can launcher.** That is physics, not shopping:
a sealed 355 mL can needs 10.3 m/s, which needs 116 J released per shot, which
needs a ~500 W motor, a FOC controller, a 36 V pack and a 1 m linear rail. Those
four items alone are ~$500.

**But $50 buys something better than a bad launcher: the answer to the question
that decides the whole architecture.**

## Why the scaled rig is not a compromise

The traction cliff — the dominant fault in the design — is governed by the design
droop, and

$$\text{droop} = \frac{m_{move}}{M_{eff}+m_{move}} = \frac{1}{\text{ratio}+1},
\qquad \text{ratio} = \frac{M_{eff}}{m_{move}}$$

Droop depends **only on the mass ratio** — not on absolute mass, speed, or size.
Match the ratio and you reproduce droop, the slip efficiency
$\eta=(1-d)/(2-d)$, the lock-up speed fraction, and **the entire shape of the
cliff** — at 1/20th the energy.

| | Full machine | **Printed $50 rig** |
|---|---:|---:|
| Effective flywheel mass $M_{eff}$ | 3.902 kg | 0.195 kg |
| Moving mass $m_{move}$ | 0.970 kg | 0.048 kg |
| **Mass ratio** | **4.02** | **4.02** |
| **Design droop** | **19.9 %** | **19.9 %** |
| **Slip efficiency $\eta$** | **0.445** | **0.445** |
| Exit velocity | 10.3 m/s | 3–6 m/s |
| Energy per shot | 116 J | 0.5–2.0 J |

**Slip-efficiency match: 0.00 % error.** Computed in `python/scaled_rig.py`.

### What it validates / what it doesn't

| ✅ Validates | ⛔ Does not test |
|---|---|
| `cc_traction.m` — the riskiest model | Trajectory & range (an empty can is drag-dominated; poor aero proxy) |
| Real μ on real printed surfaces | Absolute loads of the full machine |
| Contamination sensitivity (dust / damp / sand) | Foam vs. g on a carbonated can |
| Lock-up distance and whether a verify window exists | UWB, safety chain, thermal duty |

---

## STAGE 0 — The $50 printed test rig  ⭐ *buy this*

### Buy (**$36 – $51**, typically ~$43)

| # | Item | Requirement it satisfies | Qty | ~Cost | Source |
|---|---|---|---|---|---|
| 0.1 | **RS-385 12 V brushed DC motor** | Only **1.8 W mechanical** needed to spin up in 3 s. Direct or O-ring-belt drive to the flywheel | 2 | $10–14 | [Amazon RS-385](https://www.amazon.com/Nuojie-Electronic-Components-Stainless-Appliance/dp/B098T31TFH) · [eBay 2-pack](https://www.ebay.com/itm/276529099049) |
| 0.2 | **PWM DC motor speed controller (≥ 6 A)** | Sets flywheel RPM — **the independent variable of the whole experiment.** One module drives both motors in parallel | 1 | $6–9 | Amazon / eBay "PWM DC motor speed controller 12V" |
| 0.3 | **608ZZ skate bearings, 10-pack** | Flywheel shafts (8 mm ID) **and** shuttle rollers on the printed rail | 1 | $6–8 | Amazon / any skate shop |
| 0.4 | **M8 × 70 bolts + nuts + washers** | Flywheel shafts — 8 mm fits 608 bearings exactly | 4 | $4–6 | Hardware store |
| 0.5 | **Bicycle inner tube (24″/26″)** | **The drive tyre.** High μ, cheap, easy to swap between contamination tests — this is the surface the whole study is about | 1 | $4–6 | Any bike shop |
| 0.6 | **M3 screw / nut assortment** | Frame assembly | 1 | $6–8 | Amazon |

### Power — pick one

| Option | Cost | Note |
|---|---:|---|
| Reuse any 9–12 V wall adapter | **$0** | At 1.8 W you need almost nothing |
| 8 × AA battery holder | $3 | 12 V, 0.15 A draw — alkalines last hours |
| 12 V 2 A supply | $9 | If you want a clean bench setup |

**Total: $36 – $51** with the $0 power option (typically ~$43). Add $3 for the AA
holder or $9 for a bench supply. If every item lands at the top of its range you are
at $51 — shop the low end, or reuse a motor and adapter you already have.

### Print (free — filament assumed on hand, ~300 g)

| Part | Qty | Spec |
|---|---|---|
| Flywheel disc, Ø100 × 20 mm | 2 | 195 g each at 100 % infill — **or see the rim-loading trick below** |
| Flywheel hub / belt pulley | 2 | 8 mm bore for the M8 shaft |
| Bearing block (608) | 4 | press-fit, 4 perimeters |
| **Shuttle + can cradle, 33 g** | 1 | ⚠️ **mass is a spec, not a suggestion** — 33 g is what matches the ratio. Weigh it. |
| Rail segments, ~300 mm total | 2–3 | lock-up happens in 20–30 cm at these speeds |
| Motor mount with preload slot | 2 | slot lets you vary N, the other experimental variable |
| Base plate / frame | 1 | — |

> **Rim-loading trick:** a solid PLA disc puts mass everywhere; inertia only cares
> about radius. Print a hollow shell with a rim pocket and load it with steel
> washers or coins and you get the same $M_{eff}$ for **half the mass** (~98 g of
> ballast per wheel instead of 195 g of PLA) — less filament, shorter print, and
> the ballast is adjustable so you can *tune* the mass ratio.

### Measure (free)

- **Exit velocity — no sensor needed.** Launch horizontally off a bench of height
  $h$ and measure where it lands: $v = x\sqrt{g/2h}$. From a 0.90 m bench, a
  ±2 cm tape error is **±0.8–1.6 % on velocity** — better than most hobby
  chronographs, for $0.
- **Flywheel RPM** — phone slow-motion (240 fps) with a mark on the rim.
- **Preload N** — a kitchen scale under the spring/rubber-band adjuster.

### The experiment

For each drive-surface condition, sweep preload and measure exit velocity:

1. **clean + dry** — baseline μ
2. **dusted (talc / fine sand)** — the "dusty backyard" case
3. **lightly misted with water** — the "damp morning" case
4. **water + fine sand** — worst case, the beach

Plot exit velocity vs preload for each. The model predicts a **flat** region
(locked — velocity set by RPM, independent of μ) and a **sloped** region
(slipping — velocity falls with μ).

- **You see the knee** → `cc_traction.m` is validated, the cliff is real, and the
  0.9 m rail + velocity-verify recommendation stands.
- **It's flat everywhere** → the cliff is not real at these surfaces, and the rail
  can stay short. That would save you a lot of money and machine.

Either outcome is worth far more than $50.

### Is a printed flywheel safe?

| | |
|---|---|
| Rim speed at 6 m/s exit | 7.5 m/s |
| Approx. hoop stress | 70 kPa |
| PLA tensile strength | ~50 MPa |
| **Safety factor** | **~700×** |
| Stored energy | 5.5 J (a dropped phone is ~5 J) |

Inherently safe at this scale. Still: **≥ 4 perimeters**, keep fingers clear of
the nip point between wheel and shuttle, and wear eye protection. The nip is the
real hazard here, not burst.

---

## LATER — the full machine (reference only, do not buy yet)

Priced for when the rig has validated μ. Targets the **recommended 0.9 m rail**
design, not the 0.6 m baseline the fault study invalidated.

| Stage | Answers | Approx. |
|---|---|---:|
| **1 — full-scale drive** | Real can, real range, real motor/battery | ≈ $885 – 1,370 |
| **2 — full V1 prototype** | Targeting, safety chain, aiming, autonomous cycle | + ≈ $750 – 1,540 |

### Stage 1 — key items

| Item | Requirement | ~Cost | Source |
|---|---|---|---|
| MGN15H rail, 1000 mm + 2 carriages | ≥ 0.9 m stroke + 0.15 m brake | $70 | [RatRig](https://ratrig.com/products/linear-rail-mgn15-1000mm-2-x-mgn15c-carriage) |
| Flywheel: Ø200 × 8 mm steel discs (2 stacked/wheel) | I = 0.039 kg·m². Laser maxes near 12.7 mm steel, so stack | $130 | [SendCutSend](https://sendcutsend.com/materials/laser-cut-steel/) |
| Polyurethane drive roller | μ ≥ 0.8, 12.8 m/s rim, 42 N preload | $60–120 | [McMaster](https://www.mcmaster.com/friction-wheels) |
| HTD5M belt + pulleys **60T : 15T (4:1)** | ⚠️ **not the common 4.9:1 kit** — see below | $50 | [Maedler](https://maedlernorthamerica.com/product-category/timing-belts-and-pulleys/pulleys-profile-htd/pulleys-htd-5m-belt-width-15-mm/) |
| BLDC 6374, 190 Kv, sensored | ≥ 1226 RPM at flywheel **at 30 V** | $110–150 | [Flipsky](https://www.amazon.com/Flipsky-Electric-Skateboard-Dustproof-Brushless/dp/B086YN7SSB) |
| VESC 6 FOC controller | **Configurable CAN comms timeout** closes fault #8 | $150–260 | [FSESC 6.7](https://www.amazon.com/Flipsky-brushless-Surfboard-Electronic-Controller/dp/B0876YMD7R) · [Trampa](https://trampaboards.com/vesc-6-mkvi--12s-c-1630.html) |
| 36 V 10S pack + BMS | 180 Wh already gives ~4,700 launches | $130–190 | [BtrPower](https://www.btrpower.com/products/ebike-battery-36v-10ah-li-ion-battery-pack-with-3a-charger-and-bms18650cell) |
| AS5311 linear encoder + tape | Enables the velocity-verify / abort feature | $60–90 | [Mouser](https://www.mouser.com/new/ams-osram/ams-as5311-magnetic-encoder/) |
| ESP32-S3-DevKitC-1 | Supervisory controller | $18 | [DigiKey](https://www.digikey.com/en/products/detail/espressif-systems/ESP32-S3-DEVKITC-1-N8/15199021) |

### Stage 2 — key items

| Item | Requirement | ~Cost | Source |
|---|---|---|---|
| Qorvo DWM3000EVB UWB | ≥ 3 anchors + 1 tag; **validate with the motor running** | $120–200 | [DigiKey](https://www.digikey.com/en/products/detail/qorvo/DWM3000EVB/24367408) |
| DC contactor w/ mirror contacts | Closes fault #3 — you are buying the aux contact, not the current rating | $150–260 | [Gigavac GV200](https://www.mouser.com/en/new/sensata/gigavac-gv200-dc-contactors) |
| Dual-channel safety relay | ISO 13849 Cat 3; budget brands OK for prototype | $120–450 | [Pilz PNOZ X](https://www.pilz.com/en-US/products/relay-modules/safety-relays-protection-relays) |
| Fast release solenoid | **< 20 ms** — must fit the 21–41 ms verify window | $30–60 | McMaster |

### ⚠️ The Kv / belt-ratio trap (applies at Stage 1)

Fault #4 says size motor Kv at the **minimum** pack voltage. With a 190 Kv motor:

| Belt ratio | Flywheel RPM @ 30 V | Verdict |
|---|---:|---|
| 3.5 : 1 | 1629 | OK — 33 % headroom |
| **4.0 : 1** | **1425** | ✅ **specify this** |
| 4.9 : 1 *(common stock kit)* | 1163 | ⛔ below the 1226 needed |

Buy pulleys as **60T : 15T** separately, not as a pre-matched 4.9:1 set.

---

*Requirements derived from the verified model in `/matlab` and `/python`.
Reproduce the Stage 0 numbers with `python3 python/scaled_rig.py`.*
