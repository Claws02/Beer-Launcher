# 04 · Safety & Failure Modes

> ⚠️ **Superseded in part.** This document is a *hazard list* written at concept
> stage. The quantitative fault analysis that followed corrects two of its
> judgements — the drive-slip issue is a **safety** problem, not just an efficiency
> one, and the interlock in §"Launch interlock" assumes sensors tell the truth, which
> 8 of 10 do not under fault. Read it with:
> [07 · Electrical Fault Analysis](07_electrical_fault_analysis.md) ·
> [08 · Fault Findings](08_fault_findings.md) ·
> [09 · DFMEA & Fault Tree](09_dfmea_and_fault_tree.md).

> Safety is a **first-class design input**, not an afterthought. This is a machine
> that throws a hard object toward a person — the failure modes drive the
> architecture. Governing standards: **ISO 13850** (E-stop), **ISO 13849-1**
> (Performance Levels), **NFPA 79** (machine electrical), **UL 508A** (panel/SCCR).

## The risk to watch first

> **Launching toward an unintended target** (a child, pet, window, bystander behind
> the recipient). This is simultaneously an engineering problem *and* a
> product-liability problem, and it is the one that would end the product. Every
> other risk is recoverable; this one is not. It must be defended in **hardware and
> logic and targeting**, redundantly.

## Hazard analysis (concept FMEA)

| # | Failure mode | Effect | Severity | Mitigation |
|---|---|---|---|---|
| 1 | Aim error / wrong target | can strikes a person/property | **Critical** | UWB verify + launch-corridor scan + restricted azimuth envelope + hardware inhibit |
| 2 | Flywheel burst | high-energy fragments | **Critical** | low rim speed by design (12.8 m/s); overspeed cutoff; steel shroud; balancing |
| 3 | Can rupture / seal loss | injury, mess, unsafe open | High | cradle support (no sidewall squeeze); g-load limit; empty-can bring-up |
| 4 | Excess foam | product fails, user soaked | Medium | characterize foam vs. g; limit acceleration; settle-delay |
| 5 | Shuttle jam / mis-release | erratic launch or none | High | shuttle encoder abnormal-motion detection → inhibit next cycle |
| 6 | Runaway motor (FOC fault) | uncontrolled spin | High | FOC current/temp limits; E-stop removes phase power physically |
| 7 | Wind gust | trajectory misses catcher | Medium | wind envelope limit; UWB re-solve; abort if out of tolerance |
| 8 | Battery fault (over-I/over-T) | fire risk | High | BMS + fuse + contactor; low operating currents give wide margin |
| 9 | E-stop defeat by software | loss of last-resort stop | **Critical** | E-stop in the **physical** power path; software cannot close it |

## Flywheel containment — quantified

Containment is a headline worry for any flywheel system, so it is worth quantifying
rather than assuming:

- Rim speed at spin-up: **12.8 m/s** (baseline). Steel disks burst at **hundreds of
  m/s** — this design is an order of magnitude below any burst regime.
- Stored energy: **~300 J** (comparable to a dropped hand tool), not the kJ–MJ range
  of energy-storage flywheels.

![Safety envelopes](../docs/figures/fig10_safety.png)

✅ **Containment is inherently benign at this speed.** Still required: rotor
balancing, an **overspeed detection + cutoff**, a mechanical shroud, and controlled
startup — but this is a manageable, not existential, hazard. *Note:* a
higher-RPM geared flywheel (a [recommended](05_findings_and_recommendations.md)
mass-reduction) raises rim speed and re-opens this analysis — re-check containment
whenever RPM increases.

## The can as a pressure vessel

A sealed carbonated can is a thin-walled pressure vessel. The shuttle architecture
exists precisely to keep concentrated launch force **off the sidewall** and onto the
strong ends / a cradle. Beverage integrity has three separable questions, all
**bench items** (report Stage 4):
1. **Structural** — does the can dent/leak/lose seal? (Start with empty cans.)
2. **Foam** — does acceleration + release shock over-carbonate it?
3. **Consistency** — is it repeatable across can brands and temperatures?

## Safety architecture (defense in depth)

```
Layer 3 — LOGIC:   10-condition AND interlock (below), fail-safe on any false
Layer 2 — HARDWARE: E-stop → safety relay → contactor physically break motor power
Layer 1 — INHERENT: low flywheel energy, cradle (no can squeeze), restricted envelope
```

### Launch interlock (report Sec. 25) — all must be TRUE

```
 CAN PRESENT ∧ SHUTTLE HOME ∧ FLYWHEEL READY ∧ TARGET VALID ∧ TARGET VERIFIED
 ∧ LAUNCH CORRIDOR CLEAR ∧ NO SYSTEM FAULT ∧ E-STOP CLOSED ∧ BATTERY OK
 ∧ MOTOR TEMPERATURE OK   ⟹  LAUNCH PERMITTED     (else → INHIBIT, fail-safe)
```

This is a logical AND — a **single** false input inhibits the launch. It is
implemented in the supervisor **and** backed by the hardware layer so that
software failure alone cannot cause an unsafe launch. The E-stop is **Category 0/1**
per ISO 13850 and removes motor power independent of the controller.

## Recommended safety-function target

For the "do not launch at an unintended person" function, target **PL d / SIL 2**
class thinking (dual-channel target verification + corridor monitoring, monitored
E-stop). Formal ISO 13849-1 SISTEMA analysis belongs to detailed design — flagged
here so it is budgeted from the start, not retrofitted.

## Commercial vs. consumer

The report scopes consumer-recreational first. **Commercial deployment** (resorts,
events) raises the certification bar materially (bystander density, liability,
possibly local machine-safety inspection). Keep the safety architecture
certification-ready even in the consumer prototype so the commercial path is not a
redesign.
