# sett — Power Level and Vexeth contract

This is the exact v5.1 scoring contract implemented by `ProgressionEngine`.

## Power Level

```text
S = 4 × Strength Score
V = min(1, weekly productive volume ÷ (6 × Strength Score))
C = 1 − 2^(−qualifying streak weeks ÷ 12)
R = opening calibration, from 1/12 to 1 over the first 12 qualifying days

Power Level = round(S × (1 + 0.15V + 0.50C) × R)
```

At full recent-work readiness and mature consistency, the reading is approximately:

- **60.6% strength** — the largest component and the foundation of the score.
- **9.1% recent productive work** — enough to distinguish an active lifter from one relying on old readings, without rewarding junk volume.
- **30.3% consistency** — the largest controllable bonus. If the recent-work lane is empty, consistency can be one-third of total Power Level.

Consistency has no terminal week. Each additional qualifying week fills part of the remaining allowance, with a 12-week half-life. That preserves long-term credit while preventing a years-long streak from eventually overpowering demonstrated strength.

### Strength Score

Strength Score uses the best verified estimated one-rep max from the trailing 90 days in each stable enabled strength region, averages the enabled regions, and scales the average to a six-region equivalent. Disabled body parts do not penalize the user. A removed region remains in scope for 90 days, and while recent evidence remains, so toggling a weak region off cannot create an instant score spike.

Estimated-max reps remain capped at 12. A higher-rep set is not discarded; the cap only prevents endurance reps from pretending to be maximal strength.

### Recent productive work

Weekly productive volume is verified effective-set load × credited reps from the trailing 28 days, divided by four. Reps 1–30 receive full volume credit and reps 31–100 receive 25% credit. A rested-surge workout receives its configured 1.25× credit. Existing intensity, per-exercise, per-workout, and same-day caps still apply.

The readiness target scales with the lifter: weekly productive volume equal to six times Strength Score fills the lane. Additional volume is still recorded in training history, but cannot push this Power Level lane beyond its 15%-of-core allowance.

### Consistency

A qualifying Power Level week needs two distinct training days. The existing shield walk protects eligible missed weeks. Consistency contributes:

```text
consistency core bonus = 50% × (1 − 2^(−streak weeks ÷ 12))
```

Examples: 12 weeks fills half of the allowance, 24 weeks fills three quarters, and 36 weeks fills seven eighths. Week 37 still helps; there is no hard 20-week or 52-week cutoff.

## Vexeth

Vexeth no longer reads or copies the user's trailing Power Level pace.

```text
effective Vexeth PL = form base × 1.005^(active-week equivalents)
```

- Form I becomes real after four qualifying days at `max(2,500, 1.35 × settled user PL)`.
- Only weeks containing a qualifying session advance his 0.5%-per-active-week curve. An absent week freezes him.
- A form must remain active for at least 21 days and eight qualifying session-days before it can be beaten.
- Beating Form I or II reveals the next form at `1.12 × current user PL`.
- Beating Form III freezes a visible defeated state and immediately counts the cycle victory.
- The first rebirth waits until all Vego Gold objectives are complete: Scanner-Breaker, Power-to-Weight, and Rival Slayer.
- Rebirth starts the next Form I at `1.25 × current user PL`, rounded up to the next hundred. For example, 11,500 returns as 14,400.
- Rebirth resets only the rivalry state. User forms, badges, records, streak history, and workout history remain intact.

After the first Gold-gated rebirth, later completed cycles can be summoned immediately because the Gold set is already permanently earned.
