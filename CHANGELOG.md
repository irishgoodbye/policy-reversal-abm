# Changelog

Changes to `model/Policy_Reversal_ABM.nlogo`. The starting point is the Selective Trust ABM,
[selective-trust-abm](https://github.com/irishgoodbye/selective-trust-abm) tag `v2`.
The full plan is in `docs/model-adaptation-plan.md`.

---

## Stage 4: evaluation and Trust Score (October 2026)

### Added

- **Peer Support:** standing-weighted mean Trust Score of a stakeholder's neighbors,
  not counting the sponsor.
- **Evaluation:** Track Record × Fit × (`PEER-FLOOR` + (1 − `PEER-FLOOR`) × Peer Support).
  `PEER-FLOOR` is the proposal's ε.
- **Trust update:** +`TRUST-GAIN` if the evaluation clears `EVAL-THRESHOLD`, otherwise
  −`TRUST-GAIN` × `LOSS-GAIN-RATIO`; clamped to 0–1. All stakeholders evaluate against the
  same snapshot of their neighbors' trust and then update together, so agent order
  doesn't matter.
- **Acceptance:** `accepted?` is true while Trust Score ≥ `ACCEPT-THRESHOLD`.
  Accepting stakeholders turn green.
- **Interface:** sliders for the above; Uptake and Mean trust monitors; a Trust and Uptake plot.

### Decisions applied

- **D1:** Standing is a fixed attribute drawn uniform 0–1 at setup, independent of trust
  and network position, so the effect of high-Standing neighbors (H1) can be isolated.
- **D3 (revised):** `OBSERVATION-PROBABILITY` now defaults to 1.0, so every stakeholder has
  the same record and verdicts differ only through Fit and Peer Support. Lower values are
  a robustness check.
- **D4 (revised):** Trust Score updates only after the reversal. The reversal opens judgment;
  the build phase only fills the Track Record.

### Calibration

Defaults (`EVAL-THRESHOLD` 0.3, `PEER-FLOOR` 0.5, `TRUST-GAIN` 0.01, `LOSS-GAIN-RATIO` 2,
`ACCEPT-THRESHOLD` 0.6, `CONSISTENCY-RATE` 0.9) were chosen with a Python replica so that
verdicts split: about half the stakeholders accept, and acceptance rises steeply between
6 and 9 matching features out of 15. Uptake falls toward zero at `CONSISTENCY-RATE` 0.7 and
rises above 0.9 at 1.0.

### Other

- `SHOW-LABELS` now starts off.

---

## Stage 3: sponsor actions and Track Record (October 2026)

### Added

- **Sponsor actions.** Each tick the sponsor acts; the action matches its stated policy
  with probability `CONSISTENCY-RATE` (0.5–1.0).
- **Policy reversal** at `REVERSAL-TICK`. The stated policy flips. The reversal is not
  recorded as an action, so it never counts against the record (decision D6); later
  actions are scored against the new policy.
- **Track Record.** Each stakeholder sees each action with probability
  `OBSERVATION-PROBABILITY` (decision D3) and keeps the `RECORD-WINDOW` most recent actions
  it has seen. Track Record = share of those that matched; 0 for an empty record.
- **Phases.** `phase` is "build" before the reversal and "evaluate" after it. The run stops
  `EVAL-WINDOW` ticks after the reversal.
- **Interface:** sliders for the above; monitors for phase, stated policy and mean Track
  Record; a Mean Track Record plot; a Step button.

### Decisions applied

- D3: each stakeholder observes each action with `OBSERVATION-PROBABILITY`
  (default revised to 1.0 in stage 4).
- D6: the reversal is not recorded.

---

## Stages 1–2: strip and rebuild agents (October 2026)

NetLogo 6.4.0.

### Removed (stage 1)

- Status tiers (elite, subculture, institutional) and strangers.
- Signal types (conform, signal, countersignal), the population modal signal, deviation scoring.
- The prestige economy: passive decay, deviation reward and penalty, rarity bonus,
  saturation threshold, institutional enforcement.
- The credibility formula and its three weights, the categorical prior, reappraisal,
  and the exogenous shock procedures. These return in rebuilt form in stages 4–7.
- Paper-specific tracking: H1 diffusion ticks, regime classification, turnover,
  fossilization, H3 diagnostic logs.
- The scale-free network option, `ABLATE-SIM?`, `MOVEMENT-ENABLED`, and all
  BehaviorSpace experiments.

### Added (stage 2)

- **Breeds:** one `sponsor` and `NUM-STAKEHOLDERS` `stakeholders`.
- **Value vectors:** 15 binary features (16 Fit levels). The sponsor's vector is random.
  Each stakeholder feature matches the sponsor's with probability `VALUE-MATCH-PROB`,
  so expected Fit equals `VALUE-MATCH-PROB`.
- **`VALUE-LAYOUT`:** `mixed` draws every stakeholder independently. `clustered` gives
  consecutive blocks of `CLUSTER-SIZE` stakeholders around the ring a shared base vector,
  with each feature redrawn at rate `CLUSTER-NOISE`. Expected Fit is the same in both,
  so only the network arrangement differs (for H3).
- **Fit:** share of matching features with the sponsor, stored per stakeholder.
- **Stakeholder state for later stages:** `trust-score` (starts at `INITIAL-TRUST`),
  `observed-record`, `standing`, `accepted?`, `ticks-since-collapse`, `rose-during-recovery?`.
- **Sponsor placement:** the highest-degree node becomes the sponsor and gets
  `SPONSOR-EXTRA-LINKS` additional random links.
- **Interface:** new sliders and chooser above; monitors for mean Fit, sponsor degree and
  neighbor value similarity; a Fit histogram.

### Changed

- **Small-world network is now standard Watts–Strogatz.** Each node links to its 3 nearest
  ring neighbors on each side (degree 6), then each link is rewired with probability 0.1.
  v2 used random offsets, which gave uneven degrees, and its rewiring deleted links instead
  of moving them. The new link is now created before the old one is removed.

### Placeholders

- `standing` is drawn uniform 0–1 until decision D1 is settled.
- `go` only advances ticks; stages 3–5 fill it in.
