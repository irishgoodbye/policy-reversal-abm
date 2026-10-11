# Changelog

All changes to `model/Selective_Trust_ABM.nlogo`. The model version used in the paper
*Permission to Deviate* is preserved at git tag `v1-submission`.

---

## v2 — within-tier controlled shock (October 2026)

NetLogo 6.4.0.

### Changed

- **Controlled exogenous shock is now within-tier** (`trigger-exogenous-shock-controlled`).
  - v1 pooled eligible host agents from all tiers and split them at the median SIM.
    That confounded cultural similarity with tier: institutional agents have random,
    unclustered vectors and lower prestige, so the low-SIM group was mostly institutional.
  - v2 picks one tier with the new `SHOCK-TIER` chooser. Only agents that are deviating
    (signal ≠ population modal) and have ≥ 80% of `OBSERVATION-WINDOW` in their
    signal history are eligible.
  - High vs. low SIM is now the top and bottom `SHOCK-PERCENTILE` of that tier
    (new slider, default 0.25 = quartiles), not a median split.
  - The shock aborts if fewer than 8 agents are eligible or if the tier has no SIM spread.
- **New `INSTITUTIONAL-VECTOR-SPREAD` slider** (0–0.5, default 0.5): the per-feature
  probability that an institutional agent's cultural-vector entry is 1.
  0.5 reproduces v1 (fully random); 0.15 makes institutional agents cluster as tightly as elites.
- **Elite cultural vectors**: each feature is 1 with probability 0.15.
  *Confirm against v1.* The paper describes elite vectors as "drawn from [0, 0.3] rounded",
  which would make every elite vector all zeros.
- **Exogenous shocks reset the reappraisal cooldown** (`ticks-since-reappraisal 0`),
  matching the endogenous reappraisal path.
- **New `go-with-shock` procedure** runs the model, fires the controlled shock at
  `SHOCK-TICK`, and stops after `RECOVERY-WINDOW` ticks, so shocks can run in BehaviorSpace.

### Added reporters and logging

- `shocked-sim`, `shock-eligible-n`, `shock-candidate-n`, `shock-sim-gap`,
  `shocked-pre-prestige`, `shocked-signal`, `shocked-tier`.
- `diagnose` now prints the number of unique agents reappraised vs. total events
  (Limitation 9). Not yet available as a BehaviorSpace reporter.

### New experiment

- `H3-within-tier-shock`: 50 reps × SIM level (high, low) × `INSTITUTIONAL-VECTOR-SPREAD`
  (0.5, 0.15) × `SHOCK-TIER` (elite, subculture, institutional) = 600 runs.

### Effect on paper results

- **Fig. 3 / Section 4.3 (controlled shock)** used the v1 across-tier procedure and
  cannot be regenerated with v2. Use tag `v1-submission` to reproduce it.
- No changes were found to the credibility formula, categorical prior, reappraisal trigger,
  reward and decay rules, or H1 tracking. *Confirm with a line-by-line diff against v1.*

---

## Known issues (found during v2 review, not yet fixed)

1. **Saved interface settings.** The file opens with `NETWORK-TYPE = scale-free`,
   `REAPPRAISAL-CREDIBILITY = 0.007`, `DEVIATION-REWARD = 0.01` and
   `SATURATION-THRESHOLD = 0.30`. Any BehaviorSpace experiment that doesn't set these
   explicitly inherits them. Set `NETWORK-TYPE` to small-world before running anything.
2. **Small-world rewiring deletes links instead of rewiring them.** In `setup-network`,
   `die` runs before `ask t1 [ create-link-with new-buddy ]`. A link's code stops when it
   dies, so the new link is never created. About 10% of ring links are removed and the
   rewiring step adds no shortcuts. Elite and subculture extra links still add random
   shortcuts. Probably also present in v1, which affects the Watts-Strogatz description
   in the paper.
3. **`go-with-shock`: `set EPSILON 0` never runs.** The second `if ticks = SHOCK-TICK`
   block is checked after `go` has already advanced the tick, so noise stays on during
   recovery. If it is fixed, note that setting a slider from code changes the saved
   interface value.
4. **`top-id` starts at 0, not -1**, so `track-turnover` can count a spurious turnover at tick 1.
5. **`check-fossilization` tests the cumulative `turnover-count = 0`.** After the first
   turnover, the streak never grows, so `fossilized?` can only fire early in a run.
6. **Scale-free option is not Barabási–Albert.** Each agent links to whoever currently has
   the highest degree, which produces a star. This matters before Condition 2 is run.
7. **`H3-controlled-shock-recovery` experiment** now also varies
   `INSTITUTIONAL-VECTOR-SPREAD` (3 values), so it no longer matches the paper's
   40-agent design.
8. **Leftovers.** The `ABLATE-SIM?` switch and the `H3-reappraisal-tier-SIM-ablation`
   experiment refer to an ablation no longer in the code. `MOVEMENT-ENABLED` is unused.
