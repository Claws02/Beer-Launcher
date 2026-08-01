# 09 · Design FMEA & Fault Tree

> Formal fault structure for the Cooler Canner. The DFMEA ranks *what to fix
> first*; the fault trees show *how the top events happen* and therefore where a
> single barrier protects many branches.
>
> Scoring: **S**everity, **O**ccurrence, **D**etection (1–10 each, 10 = worst).
> **RPN = S × O × D.** Anything **RPN ≥ 100** or **S ≥ 9** gets a design action
> regardless of RPN.

---

## Fault tree — TOP EVENT: *can strikes an unintended person*

```mermaid
flowchart TD
    TOP["⛔ TOP EVENT<br/>Can strikes an unintended person"]:::crit
    A["Can goes somewhere<br/>it was not aimed"]:::mid
    B["Can aimed at the<br/>wrong place"]:::mid
    C["Launch happens when<br/>it should not"]:::mid
    TOP --> A
    TOP --> B
    TOP --> C

    A --> A1["THROWS SHORT<br/>(traction cliff)"]:::leaf
    A --> A2["Exit velocity error<br/>±3% → ±0.6 m"]:::leaf
    A --> A3["Wind / tumbling flight"]:::leaf
    A --> A4["Release fails or<br/>releases late"]:::leaf

    A1 --> A1a["Contaminated drive<br/>surface: sand / water"]:::leaf
    A1 --> A1b["Tyre hot → μ falls"]:::leaf
    A1 --> A1c["Battery < 54% SoC<br/>(Kv undersized)"]:::leaf
    A1 --> A1d["Wear over 10⁴ cycles"]:::leaf

    B --> B1["UWB stale packet<br/>(aims where they were)"]:::leaf
    B --> B2["UWB range/bearing error"]:::leaf
    B --> B3["Azimuth/elevation<br/>servo error"]:::leaf

    C --> C1["Interlock input<br/>fails TRUE"]:::leaf
    C --> C2["Corridor sensor blind<br/>reads 'clear'"]:::leaf
    C --> C3["E-stop defeated by<br/>welded contactor"]:::leaf
    C --> C4["Fault latch cleared<br/>by reboot"]:::leaf

    classDef crit fill:#7a1f2b,stroke:#0d1b2a,color:#fff,font-weight:bold
    classDef mid  fill:#e07a1f,stroke:#0d1b2a,color:#1a1a1a,font-weight:bold
    classDef leaf fill:#f4f1ea,stroke:#5b6b7b,color:#0d1b2a
```

**Read the tree for barriers, not causes.** Branch **A** (four independent causes)
collapses to a *single* barrier: **measure exit velocity and abort the release**.
That one feature cuts the widest branch of the tree — which is why it is the top
recommendation in [08](08_fault_findings.md).

## Fault tree — TOP EVENT: *flywheel overspeed / burst*

```mermaid
flowchart TD
    T2["⛔ Flywheel overspeed"]:::crit
    D1["Speed loop commands<br/>excess torque"]:::mid
    D2["No independent<br/>speed limit"]:::mid
    T2 --> D1
    T2 --> D2
    D1 --> E1["Encoder loses a channel<br/>→ reads HALF speed"]:::leaf
    D1 --> E2["Encoder frozen<br/>→ reads low"]:::leaf
    D1 --> E3["Controller tuning<br/>instability"]:::leaf
    D2 --> F1["RPM ceiling only in<br/>supervisor firmware"]:::leaf
    D2 --> F2["CAN loss → controller<br/>holds last command"]:::leaf
    classDef crit fill:#7a1f2b,stroke:#0d1b2a,color:#fff,font-weight:bold
    classDef mid  fill:#e07a1f,stroke:#0d1b2a,color:#1a1a1a,font-weight:bold
    classDef leaf fill:#f4f1ea,stroke:#5b6b7b,color:#0d1b2a
```

> The counter-intuitive branch: **a closed speed loop turns a benign sensor fault
> into a runaway.** An encoder that under-reads makes the controller push *harder*.
> Mitigation must be an *independent* channel — a second copy of the same sensor
> type shares the failure mode and does not count.

---

## Design FMEA

### Critical items (RPN ≥ 100 or S ≥ 9)

| # | Item | Failure mode | Effect | S | O | D | **RPN** | Design action |
|---|---|---|---|:-:|:-:|:-:|:-:|---|
| 1 | Drive surface | μ falls (sand/water/heat/wear) | throws **5.7 m short** into bystander space | 9 | 7 | 7 | **441** | rail 0.9 m + **velocity verify & abort** + seal surfaces |
| 2 | Flywheel encoder | loses channel in closed loop | **overspeed runaway** | 10 | 3 | 6 | **180** | independent overspeed channel + hard RPM ceiling in controller |
| 3 | Main contactor | welds closed | **E-stop silently dead** | 10 | 3 | 8 | **240** | mirror contacts (IEC 60947-4-1) + precharge + never switch under load |
| 4 | UWB | stale packet accepted | aims where the person **was** | 9 | 4 | 5 | **180** | packet age < 300 ms + sequence counter + 2 consistent fixes |
| 5 | Corridor sensor | blind/frozen reads "clear" | launch into an occupied corridor | 9 | 4 | 6 | **216** | fail-safe default NOT clear + frame heartbeat |
| 6 | Motor Kv | sized at nominal 36 V | short throws below 54 % SoC | 7 | 8 | 4 | **224** | size Kv at **30 V** minimum pack voltage |
| 7 | Can-present sensor | stuck TRUE (contamination) | dry-fire; **+16 % brake energy** | 6 | 5 | 4 | **120** | require TRUE→FALSE→TRUE each cycle; brake sized for dry-fire |
| 8 | FOC ↔ supervisor CAN | link lost, "hold last command" | unsupervised spinning flywheel | 8 | 4 | 4 | **128** | controller comms watchdog → ramp down & disable |
| 9 | Motor NTC | open circuit reads "cold" | thermal protection lost | 7 | 4 | 5 | **140** | **range-check**: rail values = fault |

### Secondary items (monitor, act if bench data worsens them)

| # | Item | Failure mode | Effect | S | O | D | **RPN** | Design action |
|---|---|---|---|:-:|:-:|:-:|:-:|---|
| 10 | Drive tyre | overheats at high fire rate | μ falls → item 1 | 6 | 5 | 3 | 90 | tyre temp sensor + duty limiter |
| 11 | Shuttle structure | fatigue at 36 g × 10⁴ cyc/day | crack, debris | 8 | 2 | 5 | 80 | fatigue-rated design, longer brake stroke, inspection interval |
| 12 | Escapement | double-feed (2 cans) | one unguided can; short throw | 7 | 3 | 3 | 63 | positive single-can escapement + mass/preso cross-check |
| 13 | Can release | fails to separate | can decelerates at 36 g → rupture | 8 | 2 | 4 | 64 | verify release; brake sized for retained-can case |
| 14 | ESP32 | brownout mid-cycle | unknown state on reboot | 6 | 4 | 3 | 72 | separate logic rail; boot to SAFE; NVS cycle flag |
| 15 | Encoder wiring | EMI false counts | wrong velocity/position | 6 | 4 | 3 | 72 | differential/shielded, separated from motor phases |
| 16 | Battery BMS | comms stale reads "OK" | undetected battery fault | 7 | 2 | 4 | 56 | staleness timeout → fault |
| 17 | Flywheel rotor | imbalance → vibration | bearing wear, noise | 5 | 3 | 3 | 45 | balance to grade; vibration check via IMU |

### Pareto — where the design effort goes

| Rank | Item | RPN | Closed by |
|---|---|---:|---|
| 1 | Drive-surface μ collapse | 441 | **rail 0.9 m + velocity verify/abort + sealing** |
| 2 | Contactor welding | 240 | mirror contacts + precharge |
| 3 | Motor Kv undersized | 224 | size at 30 V |
| 4 | Corridor sensor blind | 216 | fail-safe default + heartbeat |
| 5 | Encoder → overspeed | 180 | independent overspeed channel |
| 5= | UWB stale packet | 180 | freshness + sequence |

**Three interventions close the top six.** The rail-length + velocity-verify change
alone removes the single largest RPN by an order of magnitude, because it converts
the dominant failure from *"unsafe short throw"* (S=9) to *"no throw, fault light"*
(S=2).

---

## Verification matrix — how each fault gets proven closed

| Fault | Bench test that closes it | Stage (report Sec. 34) |
|---|---|---|
| Traction cliff | μ measurement: clean / dust / damp / sand, exit-velocity vs μ | 3 |
| Velocity verify & abort | inject low-μ condition, confirm release inhibits | 3 + 6 |
| Foam vs. g and jerk | empty → sealed non-carbonated → carbonated, 3 separate variables | 4 |
| Tyre thermal | burst-fire to thermal steady state, IR on the tyre | 3 |
| Battery Kv | full→empty discharge sweep, exit velocity vs SoC | 2 + 5 |
| Overspeed runaway | fault-inject an encoder channel, confirm independent limit trips | 6 + 8 |
| Contactor welding | mirror-contact monitor fault injection | 8 |
| UWB with motor running | ranging accuracy, motor idle vs. spinning | 7 |
| Brake / fatigue | cycle test to 10⁴, inspect + re-measure μ | 3 + 9 |
