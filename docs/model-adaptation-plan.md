# Model Adaptation Plan: Selective Trust ABM → Policy Reversal ABM

Maps every part of `Policy_Reversal_ABM.nlogo` (currently identical to `selective-trust-abm` v2,
plus the rewiring fix) to what `docs/proposal.md` needs.

**The big structural change.** In the selective-trust model, *observers judge a deviating actor*,
and every agent is both a signaler and an observer. In the new model, *every stakeholder judges
one sponsor*. The direction of judgment, the thing being scored, and the outcome all change, so
`evaluate` is rewritten rather than renamed. About 40% of the code carries over: the network,
the vector/similarity machinery, the history window, the categorical prior, the collapse and
cooldown logic, and the shock harness.

---

## 1. Carry over, renamed or repurposed

| v2 name | New name | What changes |
|---|---|---|
| `prestige` (own standing) | `trust-score` | Now a stakeholder's trust **in the sponsor**, 0–1. Starts at `INITIAL-TRUST`, not by tier. |
| `signal-history` / CON | `observed-record` / Track Record | A list of the sponsor's actions this stakeholder observed: 1 = matched stated policy, 0 = didn't. Track Record = mean of the list. Under rereading, good actions are stored as −1 (see §3). |
| `cultural-vector` (5 features) | `value-vector` (15 features) | 15 binary features → 16 Fit levels. |
| `compute-sim-only` / SIM | `compute-fit` / Fit | Same calculation: matches ÷ 15. |
| VIS (observer prestige ÷ max) | Peer Support | Standing-weighted mean `trust-score` of neighbors, **excluding the sponsor**, entered as ε + (1 − ε) × Peer Support. |
| `OBSERVATION-WINDOW` | `RECORD-WINDOW` | Length of the Track Record, and the "full window" a newcomer needs before the prior switches off. |
| `OBSERVATION-PROBABILITY` | `OBSERVATION-PROBABILITY` | Chance a stakeholder observes each sponsor action. Gives stakeholders different records (decision D3). |
| `SELECTIVE-TRUST-THRESHOLD` | `EVAL-THRESHOLD` | Evaluation must clear this to raise Trust Score. |
| `DEVIATION-REWARD` | `TRUST-GAIN` | Gain when the evaluation clears the threshold. |
| `DEVIATION-PENALTY` | `LOSS-GAIN-RATIO` | Loss = `TRUST-GAIN` × ratio, so "losses larger than gains" is one slider for H2b. |
| `REAPPRAISAL-CREDIBILITY` | `REREAD-THRESHOLD` | Evaluation below this triggers rereading. Must sit below `EVAL-THRESHOLD`. |
| reappraisal collapse + cooldown | collapse + `RECORD-MODE` | Collapse cuts Trust Score and then **erases** or **rereads** the record, per the new `RECORD-MODE` chooser. The cooldown stays. |
| `compute-categorical-prior` | `newcomer-prior` | Fit × Peer Support × `CATEGORY-SCALAR`, with the mismatch multiplier. Applies only while a newcomer's record is shorter than `RECORD-WINDOW`. |
| `CATEGORICAL-PRIOR-SCALAR` | `CATEGORY-SCALAR` | Same role. |
| `MISMATCH-SENSITIVITY` | `MISMATCH-SENSITIVITY` | Kept for the newcomer prior ("mismatch weighted more heavily"). |
| `INSTITUTIONAL-VECTOR-SPREAD` idea | `VALUE-MATCH-PROB` | Per-feature chance a stakeholder's value matches the sponsor's. Sets a group's average Fit for H1. |
| controlled exogenous shock, `go-with-shock` | forced collapse, `go-with-collapse` | For H2a: every stakeholder's Trust Score × 0.1, record erased or reread, rereading trigger off. `SHOCK-TICK` and `RECOVERY-WINDOW` stay. |
| `EPSILON` (signal noise) | `NOISE-RATE` | **Renamed to avoid clashing with the proposal's ε.** |
| small-world `setup-network` (fixed) | same | k = 6, rewiring 0.1. The sponsor is placed at the highest-degree node (decision D5). |
| `safe-mean-*` reporters, `diagnose` | new reporters and diagnostics | Same sentinel pattern (−1 when empty). |

## 2. Remove

- **Tiers and strangers:** `status-tier`, the elite/subculture/institutional setup, the extra elite and subculture links, `introduce-strangers`, `NUM-STRANGERS`, `STRANGER-*`. A newcomer sponsor replaces the stranger mechanism.
- **Signal types:** conform/signal/countersignal, `pop-modal-signal`, `deviation-score`, the `frac-*` neighbor fractions, `NUM-CONFORM`, `NUM-SIGNAL`, `NUM-COUNTERSIGNAL`.
- **Prestige economy:** `PRESTIGE-DECAY` (the proposal has no passive decay), the rarity bonus and `SATURATION-THRESHOLD`, `INSTITUTIONAL-ENFORCEMENT`, `REAPPRAISAL-VISIBILITY` (the new trigger is evaluation-only).
- **Weights:** `CONSISTENCY-WEIGHT`, `VISIBILITY-WEIGHT`, `SIMILARITY-WEIGHT`. The proposal's evaluation is an unweighted product; constant weights would only rescale the thresholds.
- **Paper-specific tracking:** `track-h1-diffusion`, `classify-regime`, turnover and fossilization, `credibility-buffer`, `normalize-prestige`, `check-repeat-offender`, the H3 VIS/SIM diagnostic logs.
- **Leftovers:** the scale-free option, `ABLATE-SIM?`, `MOVEMENT-ENABLED`, and all 19 BehaviorSpace experiments (replaced in stage 7).

## 3. Add

**Breeds.** `sponsors` (exactly one) and `stakeholders`, replacing tier labels.

**Sponsor state:** `value-vector`, `stated-policy`, `last-action`, `newcomer?`.

**Stakeholder state:** `trust-score`, `observed-record`, `standing`, `accepted?`,
`ticks-since-collapse`, `rose-during-recovery?`.

**Sliders and choosers:**

| Name | Purpose | Proposal |
|---|---|---|
| `CONSISTENCY-RATE` | Chance each sponsor action matches its stated policy (0.5–1.0) | III, H1 |
| `INITIAL-TRUST` | Starting Trust Score | III |
| `ACCEPT-THRESHOLD` | Trust Score at which a stakeholder accepts the policy | III |
| `PEER-FLOOR` (ε) | Weight on direct judgment: ε + (1 − ε) × Peer Support | III, H2a, H2b |
| `REVERSAL-TICK` | End of build phase; sponsor reverses policy | III |
| `EVAL-WINDOW` | Length of the evaluation phase after the reversal | III |
| `RECORD-MODE` | erase / reread after collapse | II 2.3, H2a |
| `SPONSOR-TYPE` | consistent / inconsistent / newcomer | H3 |
| `VALUE-LAYOUT` | clustered (similar values grouped on the network) / mixed (random) | H3 |
| `MIMICRY-ONLY?` | Evaluation = Peer Support alone (comparison model) | H1 |
| `FOCAL-FIT` + `FREEZE-NEIGHBORS?` | One stakeholder at a set Fit; neighbors fixed or updating | H2b |
| `REREAD-TRIGGER?` | Turns endogenous rereading off for forced-collapse runs | H2a |

**Rereading arithmetic.** On collapse in reread mode, every 1 in `observed-record` becomes −1.
Track Record = mean of the list, so it starts below zero and climbs only as new actions push the
reread ones out of the window. That matches the proposal's description, and it makes the
evaluation negative until enough new good actions arrive.

**Outputs:** uptake (share accepting), mean Trust Score, acceptance by Fit level, share of
stakeholders whose Trust Score never rose during recovery, collapse count, and mean Trust
Score at 500 steps after collapse.

---

## 4. Decisions the proposal leaves open

D1, D3, D4 and D6 were settled in October 2026 (marked **Decided**). The rest keep their
suggested defaults until confirmed.

| # | Question | Suggested default |
|---|---|---|
| D1 | **What is Standing?** | **Decided:** a fixed attribute drawn uniform 0–1 at setup. Independent of trust and network position, so the H1 effect of high-Standing neighbors can be isolated. |
| D2 | **Endogenous collapse:** what happens to Trust Score when rereading triggers? | × 0.1, the same as the forced collapse, then the record is erased or reread per `RECORD-MODE`. |
| D3 | Does every stakeholder see every sponsor action? | **Decided:** yes by default (`OBSERVATION-PROBABILITY` = 1.0), so verdicts differ only through Fit and Peer Support. Lower values are a robustness check. |
| D4 | Does Trust Score update during the build phase, or only after the reversal? | **Decided:** only after the reversal, matching the proposal's phases. Since the reversal isn't recorded, this is what gives it a role: it opens judgment. |
| D5 | Watts–Strogatz degrees are nearly equal, so what makes the sponsor "the most connected node"? | Put the sponsor at the highest-degree node and give it extra links (as elites had), so it's genuinely a hub. |
| D6 | How does the reversal enter the record? | **Decided:** it changes `stated-policy` and isn't recorded as an action. Later actions are scored against the new policy. |
| D7 | Newcomer timing | It takes over at `REVERSAL-TICK`: same network node, new value vector, and every stakeholder's record emptied. |
| D8 | How are values clustered for H3? | Neighbors on the ring start from the same value vector, with features flipped at a set rate. Mixed = independent random vectors. |

---

## 5. Build order

Each stage is its own commit on a branch, and the model should open and run after each one.

1. **Strip.** Remove everything in §2. The model runs but does nothing.
2. **Agents and network.** Breeds, sponsor at the hub, 15-feature vectors, Fit, clustered/mixed layouts.
3. **Sponsor actions and Track Record.** Consistency rate, observation, record window, phases, reversal.
4. **Evaluation.** Peer Support with the floor, thresholds, gain and loss, acceptance.
5. **Collapse.** Rereading trigger, erase vs. reread, cooldown, forced collapse.
6. **Newcomer.** Categorical prior and its switch-off once the record is full.
7. **Experiment modes and output.** Mimicry-only, focal stakeholder and frozen neighbors, reporters, BehaviorSpace experiments for H1–H3.
8. **Verification.** Unit checks per rule, and diagnostics confirming the prior applies only to newcomers and rereading reaches established stakeholders (proposal §V).
