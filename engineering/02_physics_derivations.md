# 02 · Physics Derivations

> The equations behind the model, in the order of the engineering chain. Every
> result here is computed in `python/cooler_canner_sim.py` and mirrored in
> `matlab/cooler_canner_model_v1.m`. Baseline numbers are for the design point:
> **10 m target, 40° launch, 355 mL / 0.37 kg can.**

## Nomenclature

| sym | meaning | baseline |
|---|---|---|
| $m_c$ | can mass | 0.37 kg |
| $m_s$ | shuttle mass | 0.60 kg |
| $m$ | moving mass $=m_c+m_s$ | 0.97 kg |
| $L$ | rail acceleration stroke | 0.60 m |
| $r$ | flywheel radius | 0.10 m |
| $I$ | total flywheel inertia (both) | — |
| $\delta$ | design surface-speed droop | 0.20 |
| $v_e$ | required launch / shuttle-exit velocity | 10.3 m/s |

---

## 1. Target distance → required launch velocity

### Vacuum reference (closed form)
For launch height $h_0$, catch height $h_t$, angle $\theta$, range $R$:

$$h_t-h_0 = R\tan\theta - \frac{gR^2}{2v_0^2\cos^2\theta}
\;\Rightarrow\;
v_0=\sqrt{\dfrac{gR^2}{2\cos^2\theta\,(R\tan\theta-(h_t-h_0))}}$$

At $R=10$ m, $\theta=40°$: $v_0 = 10.1$ m/s.

### With quadratic drag (numerical)
The can is a bluff body; drag is $\propto v^2$:

$$m_c\dot{\mathbf v} = -m_c g\,\hat{\jmath} - \tfrac12\rho C_d A\,|\mathbf v|\,\mathbf v$$

Integrated with RK4 and root-solved (Brent / bisection) so the descending arc
passes through the recipient at $(R,\,h_t)$. Drag raises the requirement modestly
over this range: **$v_e = 10.3$ m/s** nose-forward ($C_dA=2.7\times10^{-3}$ m²).
Tumbling flight ($C_dA=8.9\times10^{-3}$ m²) is the worst case and is plotted for reference.

![Trajectories](../docs/figures/fig01_trajectories.png)

![Required velocity vs distance](../docs/figures/fig02_velocity_vs_distance.png)

**Key point:** even 20 m needs only ~14.7 m/s. The launcher is not
power-limited — see [findings](05_findings_and_recommendations.md).

---

## 2. Launch velocity → shuttle dynamics

Constant-acceleration over the stroke (V1 assumption; the time-domain model relaxes it):

$$a=\frac{v_e^2}{2L},\qquad t_{acc}=\frac{2L}{v_e},\qquad n_g=\frac{a}{g}$$

$$a = \frac{10.3^2}{2(0.6)} = 88\ \text{m/s}^2 = \boxed{9.0\,g},\qquad t_{acc}=117\ \text{ms}$$

Drive force and required wheel normal force (two contacts, tyre friction $\mu_w=0.85$):

$$F = m a + \mu_r m g = 86\ \text{N},\qquad
N_{req}=\frac{F}{n_{fw}\,\mu_w}=50\ \text{N/wheel}$$

The **g-load is the beverage's constraint**, not the structure's. Longer rail lowers it:

![g-load map](../docs/figures/fig05_gload_map.png)

---

## 3. Shuttle velocity → flywheel speed & inertia

The flywheels friction-drive the shuttle. At release the surfaces are speed-matched,
so the flywheel angular speed sets the exit velocity:

$$\omega_1 = \frac{v_e}{r},\qquad \omega_0=\frac{\omega_1}{1-\delta}\quad(\text{pre-spin})$$

$$\omega_0 = \frac{10.3/0.10}{0.8} = 129\ \text{rad/s} = \boxed{1226\ \text{RPM}},\qquad
\text{rim } v = 12.8\ \text{m/s}$$

### The slip problem (this is the crux)
A Coulomb friction drive accelerating a mass **from rest** behaves like an inelastic
coupling between an effective flywheel mass $M_{fw}=I/r^2$ and the shuttle mass $m$.
The slip efficiency depends only on droop:

$$\eta_{slip}=\frac{1-\delta}{2-\delta}\ \le\ \tfrac12$$

At $\delta=0.20$: $\eta_{slip}=0.44$. **Even an infinitely large flywheel caps at 50 %.**
This is the classic clutch-launch loss and it dominates the energy budget.

The required inertia to deliver the useful energy $E_u=\tfrac12 m v_e^2 + W_{fric}$:

$$I=\frac{E_u/\eta}{\tfrac12(\omega_0^2-\omega_1^2)}$$

- **Friction drive** ($\eta=0.44$): $I=39$ g·m², solid-disk mass **7.8 kg** (both).
- **Positive/CVT drive** ($\eta=0.85$): $I=20$ g·m², mass **4.1 kg**.

![Flywheel tradeoff](../docs/figures/fig04_flywheel_tradeoff.png)

Higher droop → lighter wheel but bigger speed swing to recover. The direct
rim-contact constraint (rim speed = shuttle speed) is what forces the heavy,
slow wheel; a drive-roller reduction fixes it ([findings](05_findings_and_recommendations.md)).

---

## 4. Time-domain launch (numerical check)

A smooth traction model $F=F_{max}\tanh\!\big((\omega r - v)/v_{scale}\big)$ reproduces
friction lock-up without a stiff spring. The flywheel droops as it drives the shuttle;
traction fades to zero as slip closes; the can exits at the surface-matched speed.

![Time-domain launch](../docs/figures/fig06_timedomain.png)

Simulated exit **10.32 m/s** vs. analytical target **10.27 m/s** — the constant-$a$
assumption is good to <1 %.

---

## 5. Energy → motor → battery

Per launch the motor restores the released flywheel energy within the reload time:

$$P_{recharge}=\frac{E_{fw}}{\eta_m\eta_c\,t_{reload}}+P_{aux}
=\frac{116}{0.88\cdot0.96\cdot4}+12 = \boxed{46\ \text{W}}$$

Electrical energy per shot $=137$ J → from a 360 Wh pack:

$$N_{launch}=\frac{360\cdot3600}{137}\approx \boxed{9{,}500\ \text{shots}}$$

Peak battery current at 4 s reload is **1.3 A** (pack sags 36.0 → 35.9 V). The
report's 500–750 W is **peak/thermal margin**, not the average draw — the flywheel
buffer is exactly why average power is low.

![Energy cascade](../docs/figures/fig07_energy_cascade.png)

![Battery budget](../docs/figures/fig08_battery.png)

![Recharge vs power](../docs/figures/fig09_recharge.png)

---

## Energy-balance self-check

The model asserts $E_u + E_{slip} - E_{fw} = 0$. The Python run prints
`0.00e+00 J`. If you edit parameters and this residual grows, the model is wrong —
it is the built-in correctness gate.
