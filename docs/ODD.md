# ODD Protocol: Policy Reversal ABM

*This document describes the model using the ODD protocol (Grimm et al., 2020). It covers release v3 of the model (Policy_Reversal_ABMv3_lte.nlogo, built in NetLogo 6.4.0; Wilensky, 1999). Code and verification suite: [github.com/irishgoodbye/policy-reversal-abm](https://github.com/irishgoodbye/policy-reversal-abm). The model accompanies Left, "Permission to Change Course: How Stakeholders Judge Government Policy Reversals" (CSS 665, George Mason University, 2026).*

## 1. Overview

### 1.1 Purpose and patterns

The model asks when stakeholders give an agency permission to reverse its advisory guidance. Advisory guidance works through what Hood (1983) calls nodality, the agency's position as a trusted source of information, and it works only if people believe it. The model is not built to predict exact adoption rates. It is built to show which mechanisms produce three patterns seen in real reversals:

- **Split verdicts.** A single reversal is accepted by stakeholders who share the agency's values and rejected by those who don't (the 2015 dietary cholesterol guidelines).
- **Fast collapse, uneven recovery.** A sharp credibility shock destroys trust quickly and leads people to reread the agency's past. Recovery then depends steeply on shared values (the 2020 CDC asymptomatic testing guidance).
- **A newcomer penalty.** A new sponsor with no track record has to clear a higher bar on shared values than an established agency that behaves the same way (the 2026 ACIP immunization schedule).

### 1.2 Entities, state variables, and scales

There are two kinds of agents, one sponsor and 500 stakeholders, connected by a fixed social network.

**Sponsor (1).** The agency issuing the guidance. It has:

- a value vector of 15 yes/no features;
- a stated policy (0 or 1);
- its last action: 1 if it matched the stated policy, 0 if it didn't, and −1 at setup and on the reversal tick;
- a newcomer flag, switched on only in the H3 newcomer experiment and the 2026 ACIP case.

**Stakeholders (500).** The organizations and people judging the sponsor. Each has:

- a value vector of 15 yes/no features;
- **Fit:** the share of its features that match the sponsor's (16 possible levels, from 0/15 to 15/15);
- **Standing:** a fixed weight between 0 and 1 that sets how much its trust counts with its neighbors;
- **an observed record:** memory of up to 20 sponsor actions (1 = matched the stated policy, 0 = didn't, −1 = a past match reread as insincere);
- **Trust Score:** between 0 and 1, starting at 0.50;
- **Peer Support:** its neighbors' average trust, weighted by their Standing;
- **Evaluation:** this tick's judgment of the sponsor (Section 3.2). It is at most 1 under default settings and never below 0 except after a reread, when it can go negative;
- **Accepted:** true when Trust Score is 0.60 or higher;
- two counters that track reappraisal and recovery. Each stakeholder reappraises at most once.

**Network.** A Watts–Strogatz small-world ring (Watts & Strogatz, 1998) of 501 nodes, each linked to 6 neighbors, with 10% of links rewired. The sponsor sits at the best-connected node and gets 10 extra random links, for about 19 in all.

**Time.** One tick is one round in which the sponsor acts and stakeholders observe and judge. Ticks 1–99 build a track record. The sponsor reverses at tick 100. Stakeholders then judge it for 500 ticks, and the run stops at tick 600. In the H2a and H2b experiments, a forced shock at tick 110 is followed by 500 recovery ticks, ending at tick 610.

### 1.3 Process overview and scheduling

Each tick runs in four steps:

1. **The sponsor acts.** At tick 100 the sponsor flips its stated policy. The flip itself is not counted for or against it. On every other tick, it acts in line with its stated policy with probability CONSISTENCY-RATE (0.90).
2. **Stakeholders observe.** Stakeholders linked directly to the sponsor always see the action. Everyone else sees it with probability SECONDHAND-OBS-PROB (1.00 by default). Each observation is added to the stakeholder's record, and the oldest is dropped once the record holds more than 20.
3. **Stakeholders judge** (from the reversal on). All stakeholders compute Peer Support from their neighbors' current trust, then compute their Evaluation and next Trust Score. All Trust Scores and acceptance flags then update at the same time. Finally, any stakeholder whose Evaluation fell below 0.15 reappraises, if it has not already.
4. **Display and stop.** The display updates, and the run stops at the end of the evaluation or recovery window.

## 2. Design Concepts

**Basic principles.** The model draws on nodality (Hood, 1983); the link between reputation, reciprocity, and trust (Ostrom, 1998); the factors of trustworthiness (Mayer et al., 1995); the need for information to be salient, credible, and legitimate at once (Cash et al., 2002); learning filtered through existing beliefs (Sabatier, 1988); trust in institutions that seem to share one's values (Siegrist et al., 2000); countersignaling (Feltovich et al., 2002); partial anchoring to one's own view (Friedkin & Johnsen, 1990); threshold cascades (Granovetter, 1978); spread through clusters (Centola & Macy, 2007); cosmology episodes and retrospective sensemaking (Weick, 1993); reappraisal of an actor's record (Left, 2026); asymmetric trust loss (Slovic, 1993); the different weight people give to evidence about competence and integrity (Kim et al., 2004); status expectations attached to group categories (Ridgeway, 2014; Ridgeway & Markus, 2022); and prestige bias (Henrich & Gil-White, 2001). Value features follow Axelrod (1997), but here they stay fixed during a run.

**Emergence.** Overall adoption, polarization by Fit, recovery thresholds, and lasting trust traps are not programmed in. They come from differences in Fit, the shape of the network, and neighbors' trust feeding back on one another.

**Adaptation.** Stakeholders don't optimize anything. Each tick, they raise or lower their trust depending on whether their Evaluation clears a threshold.

**Objectives.** Stakeholders have no explicit objective. They follow a fixed rule for updating trust.

**Learning.** Stakeholders do not change their decision rules during a run.

**Prediction.** Stakeholders do not predict the sponsor's future behavior. They judge only from their observed record.

**Sensing.** Stakeholders know their own Fit and their neighbors' trust and Standing. They see the sponsor's consistency only through their limited 20-action memory.

**Interaction.** Stakeholders influence one another only through their network links, by way of Peer Support. The sponsor is not part of that average. It reaches stakeholders only through its actions.

**Stochasticity.** Randomness enters through link rewiring, Standing, value features, whether each sponsor action is consistent, and whether distant stakeholders see it.

**Collectives.** None. Value clusters in the clustered layout are an initial arrangement, not groups that act as units.

**Observation.** The model records:

- uptake, the share of stakeholders who accept;
- uptake among moderate-Fit stakeholders (Fit 0.40–0.60, or 6 to 9 matching features) and low-Fit stakeholders (Fit below 0.25, or 0 to 3 features);
- the acceptance–Fit slope, from a least-squares regression of acceptance on Fit;
- mean Trust Score and mean Track Record;
- the share of stakeholders whose trust collapsed, and the share whose trust never rose during recovery;
- neighbor value similarity, the average share of features that linked stakeholders have in common;
- each stakeholder's Fit and acceptance, for fitting logistic recovery curves.

## 3. Details

### 3.1 Initialization

1. Create 501 agents and wire the small-world ring.
2. Make the best-connected agent the sponsor and give it 10 extra random links.
3. Give the sponsor a random 15-feature value vector. Stakeholder values then follow one of two layouts. In the **mixed** layout, each feature matches the sponsor's with probability VALUE-MATCH-PROB (0.50). In the **clustered** layout, runs of 10 neighboring stakeholders share a base vector, drawn the same way, and each of their features is redrawn with probability 0.10. Average Fit stays the same, but neighbors become much more alike (similarity of about 0.80).
4. Every stakeholder starts with a Trust Score of 0.50, an empty record, and no reappraisal. Standing is drawn at random between 0 and 1, independent of trust, Fit, and network position. In the H1b experiment, the top 10% by Standing start at 0.60 instead, as early adopters already at the acceptance threshold.

### 3.2 Submodels

**Track Record** is the average of a stakeholder's observed record. It is 0 when the record is empty and can go negative after a reread.

**Peer Support** is the Standing-weighted average trust of a stakeholder's linked neighbors, not counting the sponsor (0 if it has none):

*Peer Support<sub>i</sub>* = Σ(*Standing<sub>j</sub>* × *Trust Score<sub>j</sub>*) / Σ *Standing<sub>j</sub>*, over the neighbors *j* of *i*

**Evaluation.** In the baseline, H1b, and H2 experiments:

*Evaluation<sub>i</sub>* = *Track Record<sub>i</sub>* × *Fit<sub>i</sub>* × [ε + (1 − ε) × *Peer Support<sub>i</sub>*]

Because the terms multiply, a zero on Track Record or Fit makes Evaluation zero, however high Peer Support is. The own-judgment floor, ε (0.50 by default), lets a stakeholder trust a reliable, like-minded sponsor even when its neighbors don't, while distrustful neighbors still pull the result down.

Two experiments swap in a different rule:

- **H1, mimicry only:** Evaluation = Peer Support. Stakeholders simply copy their neighbors. This is the benchmark the full rule is tested against.
- **H3, newcomer:** until a stakeholder has seen 20 of the newcomer's actions,

  *Evaluation<sub>i</sub>* = CATEGORY-SCALAR × *Fit<sub>i</sub>*<sup>MISMATCH-PENALTY</sup> × [ε + (1 − ε) × *Peer Support<sub>i</sub>*]

  With the defaults (CATEGORY-SCALAR = 1.0, MISMATCH-PENALTY = 2.0), this is Fit² × [ε + (1 − ε) × Peer Support]. With no record to go on, stakeholders judge by shared values and Peer Support, and squaring Fit makes a mismatch cost more. After 20 actions, the baseline rule applies. If an erase empties the record, the newcomer rule returns until 20 new actions are seen.

**Trust update.** If Evaluation is 0.30 or higher, Trust Score rises by 0.01. Otherwise it falls by 0.02, because losses are twice the size of gains. Trust Score stays between 0 and 1, and a stakeholder accepts the policy once it reaches 0.60.

**Reappraisal.** The first time a stakeholder's Evaluation drops below 0.15, it reappraises the sponsor once, in the form set by COLLAPSE-MODE. Under **erase**, its memory is wiped. Under **reread**, every past consistent action (1) becomes a mark against the sponsor (−1), and past misses (0) are left unchanged. Reappraisal changes memory only. It does not cut trust directly.

**Forced shock (H2a and H2b only).** At tick 110, ten ticks after the reversal, every stakeholder's Trust Score is cut by 90% and every stakeholder reappraises, by erase or reread. The model then runs 500 recovery ticks.

### 3.3 Parameters

| Parameter | Default | What it sets |
|---|---|---|
| NUM-STAKEHOLDERS | 500 | Number of stakeholders |
| NUM-FEATURES | 15 | Features in each value vector (16 Fit levels) |
| Network degree / rewiring | 6 / 0.10 | Watts–Strogatz base neighbors and rewiring probability |
| SPONSOR-EXTRA-LINKS | 10 | Extra random links for the sponsor |
| VALUE-LAYOUT | mixed | How values are spread: mixed or clustered |
| VALUE-MATCH-PROB | 0.50 | Chance each feature matches the sponsor |
| CLUSTER-SIZE / CLUSTER-NOISE | 10 / 0.10 | Cluster size and redraw chance, clustered layout |
| INITIAL-TRUST-SCORE | 0.50 | Starting Trust Score |
| CONSISTENCY-RATE | 0.90 | Chance each sponsor action matches its stated policy |
| SECONDHAND-OBS-PROB | 1.00 | Chance a stakeholder not linked to the sponsor sees an action |
| RECORD-WINDOW | 20 | Sponsor actions each stakeholder remembers |
| REVERSAL-TICK | 100 | Tick when the sponsor reverses |
| EVALUATION-WINDOW | 500 | Ticks of judging after the reversal |
| RECOVERY-WINDOW | 500 | Ticks of recovery after the forced shock (H2a, H2b) |
| Shock tick (fixed in code) | 110 | Tick of the forced shock, 10 ticks after the reversal (H2a, H2b) |
| Shock multiplier (fixed in code) | 0.10 | Factor applied to every Trust Score at the shock, a 90% cut (H2a, H2b) |
| EVALUATION-THRESHOLD | 0.30 | Evaluation needed for trust to rise |
| REREADING-THRESHOLD | 0.15 | Evaluation below which a stakeholder reappraises |
| COLLAPSE-MODE | varies | Form of reappraisal, erase or reread, set per experiment |
| EPSILON (ε) | 0.50 | Own-judgment floor on Peer Support |
| TRUST-GAIN | 0.01 | Trust gained per tick |
| LOSS-TO-GAIN-RATIO | 2.0 | Size of a loss relative to a gain (0.02 per tick) |
| ACCEPTANCE-THRESHOLD | 0.60 | Trust Score needed to accept |
| SEED-SHARE | 0.10 | Top share by Standing that starts as early adopters at 0.60 (H1b) |
| CATEGORY-SCALAR | 1.0 | Scale on the newcomer rule (H3) |
| MISMATCH-PENALTY | 2.0 | Exponent on Fit in the newcomer rule (H3) |

### 3.4 Verification, calibration, and experiments

**Verification.** A test suite built into the NetLogo code runs 50 checks on fixed random seeds, and all 50 pass. The checks cover the network and value setup, trust staying flat before the reversal, the reversal not counting against the sponsor, simultaneous updates, the Evaluation rule for each experiment (including the order of operations in the newcomer rule), the size of each trust step, one-time erase and reread, and neighbor similarity in the clustered layout (0.70–0.90).

**Calibration (40 runs).** Evaluation length (500 vs. 1,000 ticks) was crossed with memory length (20 vs. 30 actions), 10 runs per setting. Uptake settled between 63.3% and 71.1% across settings (63.3%, SD = 0.059, at the defaults), and stakeholders' perceived Track Record (0.865–0.925) stayed close to the sponsor's true consistency of 0.90. A 500-tick window and a 20-action memory are therefore enough.

**Experiments (2,670 runs, 30 per setting).**

- **H1 and H1b (1,080 runs):** the baseline rule against mimicry only and against starting high-Standing stakeholders as early adopters, at consistency rates of 0.50, 0.70, 0.90, and 1.00 and value-match probabilities of 0.30, 0.50, and 0.70.
- **H2a (180 runs):** erase against reread after the forced shock, at ε of 0, 0.25, and 0.50.
- **H2b (810 runs, 405,000 stakeholder outcomes):** recovery after reread across evaluation thresholds (0.20, 0.30, 0.40), loss-to-gain ratios (1, 2, 3), and ε (0, 0.25, 0.50), comparing S-curve, straight-line, and step models of recovery by Fit. Models are compared by ΔAIC, the alternative model's AIC minus the S-curve's; positive values favor the S-curve. Results are reported for low-Fit (below 0.27), middle-Fit (0.33–0.67), and high-Fit (0.73 and above) stakeholders, groups that differ slightly from those under Observation.
- **H3 (240 runs):** an established sponsor against a newcomer, in mixed and clustered layouts, at consistency rates of 0.55 and 0.95.
- **Sensitivity (270 runs):** starting trust of 0.30, 0.50, and 0.70 against second-hand observation rates of 0.25, 0.50, and 1.00. Results changed smoothly across the grid.
- **Case validation (90 runs, 30 per case):** each case was set up with the mechanisms its history suggests:
  - **2015 cholesterol guidelines:** established sponsor, consistency 0.95, value-match probability 0.50, mixed layout. Uptake 84.1%.
  - **2026 ACIP schedule:** newcomer, consistency 0.90, value-match probability 0.30, clustered layout. Uptake 1.2%.
  - **2020 CDC testing reversal:** reread as the form of reappraisal, consistency 0.70, value-match probability 0.50, mixed layout. Uptake 0.3%.

With calibration, the project used 2,710 runs in all.

## References

Axelrod, R. (1997). The dissemination of culture: A model with local convergence and global polarization. *Journal of Conflict Resolution, 41*(2), 203–226.

Cash, D. W., Clark, W. C., Alcock, F., Dickson, N. M., Eckley, N., & Jäger, J. (2002). *Salience, credibility, legitimacy and boundaries: Linking research, assessment and decision making* (Faculty Research Working Paper No. RWP02-046). Harvard University, John F. Kennedy School of Government. https://doi.org/10.2139/ssrn.372280

Centola, D., & Macy, M. (2007). Complex contagions and the weakness of long ties. *American Journal of Sociology, 113*(3), 702–734. https://doi.org/10.1086/521848

Feltovich, N., Harbaugh, R., & To, T. (2002). Too cool for school? Signalling and countersignalling. *RAND Journal of Economics, 33*(4), 630–649.

Friedkin, N. E., & Johnsen, E. C. (1990). Social influence and opinions. *Journal of Mathematical Sociology, 15*(3–4), 193–206. https://doi.org/10.1080/0022250X.1990.9990069

Granovetter, M. (1978). Threshold models of collective behavior. *American Journal of Sociology, 83*(6), 1420–1443. https://doi.org/10.1086/226707

Grimm, V., Railsback, S. F., Vincenot, C. E., Berger, U., Gallagher, C., DeAngelis, D. L., Edmonds, B., Ge, J., Giske, J., Groeneveld, J., Johnston, A. S. A., Milles, A., Nabe-Nielsen, J., Polhill, J. G., Radchuk, V., Rohwäder, M.-S., Stillman, R. A., Thiele, J. C., & Ayllón, D. (2020). The ODD protocol for describing agent-based and other simulation models: A second update to improve clarity, replication, and structural realism. *Journal of Artificial Societies and Social Simulation, 23*(2), Article 7. https://doi.org/10.18564/jasss.4259

Henrich, J., & Gil-White, F. J. (2001). The evolution of prestige: Freely conferred deference as a mechanism for enhancing the benefits of cultural transmission. *Evolution and Human Behavior, 22*(3), 165–196.

Hood, C. (1983). *The tools of government*. Macmillan.

Kim, P. H., Ferrin, D. L., Cooper, C. D., & Dirks, K. T. (2004). Removing the shadow of suspicion: The effects of apology versus denial for repairing competence- versus integrity-based trust violations. *Journal of Applied Psychology, 89*(1), 104–118. https://doi.org/10.1037/0021-9010.89.1.104

Left, S. (2026). *Permission to deviate: How audiences grant and withdraw prestige through selective trust* [Unpublished manuscript]. George Mason University.

Mayer, R. C., Davis, J. H., & Schoorman, F. D. (1995). An integrative model of organizational trust. *Academy of Management Review, 20*(3), 709–734.

Ostrom, E. (1998). A behavioral approach to the rational choice theory of collective action. *American Political Science Review, 92*(1), 1–22.

Ridgeway, C. L. (2014). Why status matters for inequality. *American Sociological Review, 79*(1), 1–16.

Ridgeway, C. L., & Markus, H. R. (2022). The significance of status: What it is and how it shapes inequality. *RSF: The Russell Sage Foundation Journal of the Social Sciences, 8*(7), 1–25.

Sabatier, P. A. (1988). An advocacy coalition framework of policy change and the role of policy-oriented learning therein. *Policy Sciences, 21*(2–3), 129–168.

Siegrist, M., Cvetkovich, G., & Roth, C. (2000). Salient value similarity, social trust, and risk/benefit perception. *Risk Analysis, 20*(3), 353–362.

Slovic, P. (1993). Perceived risk, trust, and democracy. *Risk Analysis, 13*(6), 675–682.

Watts, D. J., & Strogatz, S. H. (1998). Collective dynamics of 'small-world' networks. *Nature, 393*(6684), 440–442.

Weick, K. E. (1993). The collapse of sensemaking in organizations: The Mann Gulch disaster. *Administrative Science Quarterly, 38*(4), 628–652.

Wilensky, U. (1999). *NetLogo* [Computer software]. Center for Connected Learning and Computer-Based Modeling, Northwestern University, Evanston, IL. http://ccl.northwestern.edu/netlogo/
