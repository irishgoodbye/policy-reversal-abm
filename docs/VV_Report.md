# Verification and Validation Report: Policy Reversal ABM

*This report covers release v3 of the model (Policy_Reversal_ABMv3_lte.nlogo). Code, verification suite, and BehaviorSpace output: [github.com/irishgoodbye/policy-reversal-abm](https://github.com/irishgoodbye/policy-reversal-abm). The model is described in [ODD.md](ODD.md).*

## Overview

The model (Policy_Reversal_ABMv3_lte.nlogo, run in NetLogo 6.4.0; Wilensky, 1999) passed all four stages of verification and validation: 50 of 50 automated code checks, a 40-run calibration sweep, a 270-run sensitivity sweep, and 90 runs reproducing three public health reversals.

| **Stage**          | **Question**                                                                   | **Runs or checks**       | **Result**                                                     |
|--------------------|--------------------------------------------------------------------------------|--------------------------|----------------------------------------------------------------|
| Code verification  | Does the code do what the ODD protocol says?                                   | 50 checks across 9 parts | 50 passed, 0 failed                                            |
| Calibration        | Are the runs long enough, and does memory track the agency's real consistency? | 40 runs                  | Uptake settles by tick 600; perceived Track Record 0.865–0.925 |
| Sensitivity        | Do results hinge on arbitrary starting choices?                                | 270 runs                 | Smooth changes; low-Fit uptake 0% in every run                 |
| Pattern validation | Does the model reproduce the three cases?                                      | 90 runs                  | All three patterns reproduced                                  |

This is a mechanism model. It aims to explain patterns, not to predict exact adoption rates (ODD, Section 1.1), and it is validated on that basis.

## 1. Code verification

All 50 checks passed. The suite is built into the model, runs on fixed random seeds, and tests each rule in the ODD protocol (Grimm et al., 2020) against an exact value or a statistical range. It restores the interface settings when it finishes.

| **Part**                              | **Checks** | **What is checked**                                                                                                                                                                                                                                                                                                                                                                                                  | **Result** |
|---------------------------------------|------------|----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|------------|
| A. Network and values                 | A1–A10     | 1 sponsor and 500 stakeholders; no links lost in rewiring (1,513 links); sponsor at the best-connected node; about 6 links per stakeholder (mean 6.01); Fit limited to 16 levels; neighbor value similarity of 0.493 in the mixed layout (0.50 expected) and 0.791 in the clustered layout (0.70–0.90 target); value-match probabilities of 0 and 1 give Fit of exactly 0 and 1                                      | 10 / 10    |
| B. Build phase                        | B1–B5      | Stated policy holds before the reversal; Trust Score stays at its starting value; every stakeholder has a full 20-action record, identical across agents when everyone sees every action                                                                                                                                                                                                                             | 5 / 5      |
| C. Reversal and judging               | C1–C6      | Policy flips at tick 100 and judging begins; the reversal itself is not recorded; Peer Support uses a snapshot of neighbors' trust taken before anyone updates; Evaluation equals Track Record × Fit × \[ε + (1 − ε) × Peer Support\]; trust moves by exactly +0.01 or −0.02, and both happen                                                                                                                        | 6 / 6      |
| D. Bounds and stopping                | D1–D3      | Trust Score stays between 0 and 1; acceptance matches Trust Score ≥ 0.60; the run stops on schedule                                                                                                                                                                                                                                                                                                                  | 3 / 3      |
| E. Extreme values                     | E1–E6      | Perfect consistency gives Track Record = 1; Fit = 1 with a perfect record gives full uptake; Fit = 0 gives zero uptake; an evaluation threshold of 0 gives full uptake; ε = 1 removes Peer Support; ε = 0 with distrustful neighbors blocks all recovery                                                                                                                                                             | 6 / 6      |
| F. Direct and second-hand observation | F1–F3      | With no second-hand observation, only the sponsor's neighbors record actions; neighbors see every action; at a rate of 0.5, others see 5.04 of 10 actions                                                                                                                                                                                                                                                            | 3 / 3      |
| G. Reappraisal and recovery           | G1–G8      | Erase clears the record only for stakeholders who reappraised; reread turns past 1s into −1s and leaves 0s unchanged; the reappraisal timer counts up instead of resetting; the forced shock cuts trust to 10%, starts recovery, and turns off further reappraisals; −1 entries drop out after 20 new actions; recovery stops on schedule                                                                            | 8 / 8      |
| H. Newcomer rule                      | H1–H6      | Established sponsors never use it; a newcomer's record is cleared at the reversal and stakeholders use the newcomer rule (CATEGORY-SCALAR × Fit^MISMATCH-PENALTY, times floored Peer Support, which is Fit² at the defaults, with the order of operations checked) until they have seen 20 actions; the sponsor's neighbors leave the rule after 20 ticks, while stakeholders who see nothing second-hand stay on it | 6 / 6      |
| I. Experiment modes                   | I1–I3      | Mimicry-only sets Evaluation to Peer Support alone; the H1b early-adopter condition starts exactly the top 10% by Standing at 0.60                                                                                                                                                                                                                                                                                   | 3 / 3      |

Two of the extreme-value checks also test the theory. E3 shows that the rule is conjunctive: with Fit at 0, no amount of neighbor trust produces acceptance. E6 shows that ε is what makes recovery possible.

## 2. Calibration

A 500-tick evaluation window and a 20-action memory are enough. Evaluation length (500 vs. 1,000 ticks after the reversal) was crossed with memory length (20 vs. 30 actions), 10 runs per setting, at the defaults (consistency 0.90, value-match probability 0.50, ε = 0.50).

| **Evaluation window**        | **Memory** | **Uptake, mean (SD)** | **Uptake range** | **Mean Trust Score (SD)** | **Mean Track Record (SD)** |
|------------------------------|------------|-----------------------|------------------|---------------------------|----------------------------|
| 500 ticks (stops at 600)     | 20         | 0.633 (0.059)         | 0.554–0.722      | 0.650 (0.059)             | 0.925 (0.054)              |
| 500 ticks (stops at 600)     | 30         | 0.704 (0.078)         | 0.598–0.830      | 0.706 (0.072)             | 0.897 (0.051)              |
| 1,000 ticks (stops at 1,100) | 20         | 0.711 (0.079)         | 0.570–0.854      | 0.717 (0.081)             | 0.865 (0.082)              |
| 1,000 ticks (stops at 1,100) | 30         | 0.708 (0.071)         | 0.612–0.820      | 0.708 (0.070)             | 0.907 (0.070)              |

**Run length.** Running twice as long kept uptake between 63.3% and 71.1%. With a 30-action memory, uptake barely moved (0.704 to 0.708). With a 20-action memory, it rose by 0.078, which is within the spread expected from only 10 runs per setting. Stopping at tick 600 captures settled outcomes. Because calibration used 10 runs per setting, its uptake values differ somewhat from the 30-run means reported in the paper's results.

**Memory.** Perceived Track Record stayed between 0.865 and 0.925 in every setting, close to the agency's true consistency of 0.90. A 20-action memory is enough to track it.

## 3. Sensitivity analysis

Results change smoothly with starting trust and observation rate, and low-Fit stakeholders never accept. Starting trust (0.30, 0.50, 0.70) was crossed with the second-hand observation rate (0.25, 0.50, 1.00), 30 runs per setting, measured at tick 600. All 270 runs finished without errors.

| **Parameter**           | **Level** | **Uptake, mean (SD)** | **Mean Track Record (SD)** | **Low-Fit uptake** |
|-------------------------|-----------|-----------------------|----------------------------|--------------------|
| Starting trust          | 0.30      | 60.8% (8.2%)          | 0.897 (0.055)              | 0.0%               |
| Starting trust          | 0.50      | 69.6% (7.3%)          | 0.897 (0.053)              | 0.0%               |
| Starting trust          | 0.70      | 75.1% (5.3%)          | 0.901 (0.045)              | 0.0%               |
| Second-hand observation | 0.25      | 69.4% (8.7%)          | 0.900 (0.033)              | 0.0%               |
| Second-hand observation | 0.50      | 69.3% (7.1%)          | 0.901 (0.045)              | 0.0%               |
| Second-hand observation | 1.00      | 66.8% (11.0%)         | 0.894 (0.068)              | 0.0%               |

Higher starting trust raised uptake steadily, from 60.8% to 69.6% to 75.1%, with no sudden jumps. When distant stakeholders saw fewer of the sponsor's actions (0.25), run-to-run variation in Track Record fell by half (SD 0.068 to 0.033). Uptake also rose by 2.0 to 5.9 percentage points at starting trust of 0.30 and 0.50, because a single slip no longer reached everyone at once. At starting trust of 0.70, observation rate had no effect (−0.1 points). Low-Fit uptake was 0% in all 270 runs.

## 4. Pattern validation

The model reproduces the pattern of all three reversals. Following pattern-oriented modeling (Grimm et al., 2005), each case was set up with the mechanisms its history suggests and run 30 times to tick 600. All 90 runs finished without errors.

| **Case**         | **Setting**                                                    | **Uptake (95% CI)** | **Moderate-Fit uptake** | **Low-Fit uptake** | **Collapsed** | **Never recovered** |
|------------------|----------------------------------------------------------------|---------------------|-------------------------|--------------------|---------------|---------------------|
| Cholesterol 2015 | Established sponsor; consistency 0.95; value match 0.50; mixed | 84.1% (82.2–86.0)   | 93.3%                   | 0.0%               | 36.5%         | 33.6%               |
| ACIP 2026        | Newcomer; consistency 0.90; value match 0.30; clustered        | 1.2% (0.7–1.8)      | 3.2%                    | 0.0%               | 99.9%         | 98.2%               |
| CDC testing 2020 | Reread; consistency 0.70; value match 0.50; mixed              | 0.3% (0.0–0.6)      | 0.1%                    | 0.0%               | 100.0%        | 77.6%               |

1.  **A split verdict after an open review (cholesterol, 2015).** Most of the middle accepted (93.3% of moderate-Fit stakeholders, 84.1% overall), while low-Fit stakeholders all rejected it. This matches broad acceptance by medical organizations alongside a small group of critics (HHS & USDA, 2015).

2.  **Quick rejection of a newcomer (ACIP, 2026).** A reconstituted committee with no record, low shared values, and clustered skeptics saw almost everyone collapse (99.9%) and only 1.2% accept. This matches the rejection by medical societies and states (Congressional Research Service, 2026).

3.  **Trust that doesn't come back (CDC testing, 2020).** When earlier guidance is reread as political and consistency is moderate, uptake stays at 0.3% and 77.6% of stakeholders never recover at all. This matches the doubts about the agency's independence that followed reports that the August 2020 guidance was posted over its scientists' objections (Mandavilli, 2020; Associated Press, 2020).

## 5. Limits

The code verification covers every rule in the ODD protocol. The validation is qualitative, with four limits:

- **The case settings were chosen, not estimated.** Each case's settings were picked to represent its history, not fitted to data. Reproducing the patterns shows the mechanisms are enough to produce them, not that they are the only explanation.

- **The match is to patterns, not numbers.** Real-world uptake in these cases was never measured as a share of stakeholders, so the model's percentages can't be compared with observed ones.

- **The sensitivity sweep is partial.** It covers starting trust and observation rate. The core mechanism settings (evaluation threshold, loss-to-gain ratio, and ε) are varied in the H2a and H2b experiments instead.

- **The calibration data file needs a rerun.** The saved calibration-table.csv holds only an aborted 4-run test from before a bug fix (three runs stopped at tick 0 with errors). The figures in Section 2 come from the results document. Calibration should be rerun in BehaviorSpace so a clean file can be archived with the paper.

## References

Associated Press. (2020, September 18). CDC drops controversial testing advice that caused backlash. *WTTW News*.

Congressional Research Service. (2026). *The 2026 childhood immunization schedule* (CRS Report No. R48982).

Grimm, V., Railsback, S. F., Vincenot, C. E., Berger, U., Gallagher, C., DeAngelis, D. L., Edmonds, B., Ge, J., Giske, J., Groeneveld, J., Johnston, A. S. A., Milles, A., Nabe-Nielsen, J., Polhill, J. G., Radchuk, V., Rohwäder, M.-S., Stillman, R. A., Thiele, J. C., & Ayllón, D. (2020). The ODD protocol for describing agent-based and other simulation models: A second update to improve clarity, replication, and structural realism. *Journal of Artificial Societies and Social Simulation, 23*(2), Article 7. https://doi.org/10.18564/jasss.4259

Grimm, V., Revilla, E., Berger, U., Jeltsch, F., Mooij, W. M., Railsback, S. F., Thulke, H.-H., Weiner, J., Wiegand, T., & DeAngelis, D. L. (2005). Pattern-oriented modeling of agent-based complex systems: Lessons from ecology. *Science, 310*(5750), 987–991.

Mandavilli, A. (2020, September 17). C.D.C. testing guidance was published against scientists’ objections. *The New York Times*. https://www.nytimes.com/2020/09/17/health/coronavirus-testing-cdc.html

U.S. Department of Health and Human Services & U.S. Department of Agriculture. (2015). *2015–2020 Dietary Guidelines for Americans* (8th ed.). https://health.gov/our-work/food-nutrition/previous-dietary-guidelines/2015

Wilensky, U. (1999). *NetLogo* [Computer software]. Center for Connected Learning and Computer-Based Modeling, Northwestern University, Evanston, IL. http://ccl.northwestern.edu/netlogo/
