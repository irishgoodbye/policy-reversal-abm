# Permission to Change Course: How Stakeholders Judge Government Policy Reversals

**Project Proposal**  
Shannon Left · Department of Computational and Data Sciences, George Mason University  
CSS 665: CAS in Public Policy · Prof. Dale Rothman · October 7, 2026

## I. Introduction

Governments change course on policy all the time, often for good reason, since new findings can reduce the uncertainty behind a policy (Akerlof et al., in press). But when uncertainty and stakes are both high, values become tangled with the science (Funtowicz & Ravetz, 1993), and with authority spread across many institutions (Ansell & Geyer, 2017), the same change can look responsive to one stakeholder and unreliable to another.

This project asks when stakeholders give government permission to change course, and what happens when they withhold it. I propose that each stakeholder judges the sponsor, the agency or administration responsible for a policy, by its history with the sponsor (Track Record), how well the sponsor's values match its own (Fit), and how much its network neighbors trust the same sponsor (Peer Support).

In 2015, the Dietary Guidelines Advisory Committee recommended dropping the long-standing 300 mg daily limit on dietary cholesterol. The change went through the usual process of evidence review, public comment, and peer review (U.S. Department of Health and Human Services & U.S. Department of Agriculture, 2015) and drew organized opposition, including a lawsuit (Physicians Committee for Responsible Medicine, 2016). The final guidelines removed the numeric limit but kept advice to eat as little dietary cholesterol as possible, and the American Heart Association later moved its own guidance in the same direction (Carson et al., 2020). Dissent ran through the process, and major professional bodies accepted the outcome.

The 2026 childhood immunization schedule went very differently. The CDC's acting director approved it without the usual Advisory Committee on Immunization Practices (ACIP) process, after the HHS Secretary had replaced all sitting ACIP members in June 2025. Medical societies, led by the American Academy of Pediatrics, published their own schedule. By late January 2026, 27 states and Washington, DC, had said they would follow it, and a federal court stayed the CDC schedule in March (Congressional Research Service, 2026).

### 1.1 Scope

The project focuses on executive-branch policy change during implementation, using federal public health guidance, which is revised often as evidence changes. The unit of analysis is one stakeholder evaluating a reversal by an established sponsor or by a newcomer that takes over the program. Federal health guidance is largely advisory, relying on what Howlett (2011) calls information-based instruments, so the model tracks acceptance of the guidance, not compliance with binding rules that sometimes reference it, such as insurance coverage tied to the immunization schedule (Congressional Research Service, 2026). Outcomes are acceptance by each stakeholder, uptake (the share of a group that accepts), and recovery after a trust collapse.

### 1.2 Research Questions

Why do some stakeholders accept a change of course while others reject it? Why does trust sometimes fail to recover after a failed change? And does a newcomer face a different bar than an established sponsor?

Research on science for policy asks when information is credible, salient, and legitimate to its users (Cash et al., 2003); this project picks up when decision-makers act on it and stakeholders judge the change. Opinion dynamics models show how judgments spread through networks (Castellano et al., 2009), but not how trust in a sponsor changes over time as stakeholders weigh a reversal against its record, reread that record after a failure, or size up a newcomer with no record.

## II. Theoretical Background

### 2.1 Track Record

Feltovich et al. (2002) show that actors whose quality is established can skip signals others must send; by analogy, a sponsor with a consistent record can reverse a policy and be read as responding to evidence, while the same reversal from an inconsistent sponsor looks erratic. Track Record corresponds to what Mayer et al. (1995) call integrity: whether the trustee does what it says.

### 2.2 Fit and Standing

People trust institutions they see as sharing their values, especially when they cannot judge a policy's technical merits (Earle & Cvetkovich, 1995; Siegrist et al., 2000). Fit captures this as overlap between value vectors, following Axelrod (1997). Standing and Peer Support draw on expectation states theory (Ridgeway, 2014) and prestige bias (Henrich & Gil-White, 2001), in which approval from high-standing sources counts for more. The model multiplies the three terms, an assumption it does not test, so a poor record or a value mismatch cannot be offset by the others. Peer Support enters with a floor, so stakeholders can still judge the sponsor directly when their neighbors have lost trust, but peer distrust slows that judgment.

### 2.3 Collapse and Rereading

Trust is built slowly and lost quickly (Slovic, 1993), and status can be withdrawn once new information undercuts an actor's sincerity (Ridgeway & Markus, 2022). After a collapse, a stakeholder might simply erase the sponsor's record and start over, or it might reread the record as never sincere, so that past consistency now counts against the sponsor. CDC's 2020 testing guidance shows the second: after reports that its August advice against testing exposed people without symptoms had been posted over its scientists' objections, CDC reversed it in September, and observers came to read the August guidance as political (Associated Press, 2020).

### 2.4 Newcomers

With no record to go on, observers judge by category, relying on how similar an actor appears (Ridgeway, 2014), and what happens to a policy after enactment depends heavily on who later runs it (Patashnik, 2008). A new administration or agency is judged by the values stakeholders can see, as with the new HHS leadership that reconstituted ACIP; newcomers judged against an inherited agency record are left for later work.

## III. Model Overview

I will adapt the Selective Trust ABM, a NetLogo 6.4.0 model I developed but did not complete in earlier work (Left, 2026). An agent-based model suits the question because each stakeholder's history and network position matter, and a system dynamics model would average them away (Calder et al., 2018).

One sponsor runs one program, and every other agent is a stakeholder. The sponsor has a value vector and a consistency rate, the chance that each action matches its stated policy (a reversal resets the stated policy and does not count against the record). Value vectors have 15 binary features (16 Fit levels), and stakeholders sit on a small-world network with the sponsor at the most connected node. Each run has three phases: stakeholders build a Track Record while the sponsor holds its policy, evaluate the sponsor during a window after the reversal, and, after any collapse, are followed for up to 500 steps of recovery.

Each stakeholder holds a Trust Score from 0 to 1 and accepts the policy once it reaches an acceptance threshold. Stakeholders begin the build phase with a positive Trust Score, set in the ODD protocol and varied in the sensitivity sweep. Track Record is the share of the sponsor's recent actions that matched its stated policy. After a collapse, erasing resets it to zero, while rereading counts past good actions against the sponsor, so it starts below zero and recovers only as new actions replace the old. Peer Support is the average Trust Score of a stakeholder's neighbors, weighted by their Standing, or how much each one's view counts, not counting the sponsor. It enters the evaluation with a floor, ε + (1 − ε) × Peer Support, where ε is the weight a stakeholder places on its own direct judgment; without it, a stakeholder whose neighbors had all lost trust could never recover. At each step, the evaluation (Track Record × Fit × Peer Support) raises Trust Score if it clears an evaluation threshold and lowers it if not, and losses can be set larger than gains. An evaluation below a lower rereading threshold triggers rereading. A newcomer is judged by a categorical prior (Fit × Peer Support × a category scalar, with mismatch weighted more heavily; Ridgeway, 2014) until stakeholders have seen a full window of its actions.

## IV. Hypotheses and Methods

Each condition will run at least 30 replications, with full procedures in the ODD protocol.

**H1. The same reversal gets different verdicts.** Acceptance should depend jointly on the sponsor's record and the stakeholder's Fit, and accepting high-Standing neighbors should raise acceptance among moderate-Fit stakeholders but not those with Fit near zero. I will vary the consistency rate from 0.5 to 1.0 across groups at different average Fit and compare uptake with a mimicry-only version based on Peer Support alone, similar to Oswald et al.'s (2024) model of COVID-19 lockdown diffusion. H1 would not hold if the two versions produce the same pattern of acceptance across Fit, or if high-Standing neighbors do not move moderate-Fit stakeholders.

**H2a. Rereading makes recovery harder than erasing.** Rereaders start lower by design; the question is whether they still end lower once the reread actions age out and both groups share a Track Record, which would point to path dependence in Trust Score. I will impose identical collapses (Trust Score cut to 10% for all stakeholders, record either erased or reread, rereading trigger off) and compare Trust Score after 500 steps. Both conditions will be run across values of ε, including ε = 0, to show how much recovery depends on stakeholders' direct judgment rather than on rereading itself. H2a would not hold if the gap closes once Track Record recovers.

**H2b. Recovery after rereading has a threshold in Fit.** Because the evaluation is a product, Trust Score can rise only when Fit exceeds the evaluation threshold divided by (Track Record × the floored Peer Support), so the question is whether peer feedback makes the simulated cutoff sharper or softer. I will set one stakeholder's Fit at each level with neighbors fixed and compare logistic and linear fits using the Akaike Information Criterion (AIC) across evaluation thresholds, loss-to-gain ratios, and values of ε. I will then repeat the sweep with neighbors updating under the same rules. Peer feedback sharpens the cutoff if the fitted logistic slope is steeper with updating neighbors than with fixed ones and softens it if the slope is shallower. H2b would not hold if the logistic fit does not beat the linear one at most settings. If the simulated threshold simply matches the analytic one in the fixed-neighbor runs, I will report it as a product of the multiplicative form.

**H3. Newcomers are judged by category.** Without a record, acceptance of a newcomer should rise more steeply with Fit than acceptance of a consistent established sponsor. I will run the same reversal under a consistent sponsor, an inconsistent sponsor (as a reference), and a newcomer with the same values and network position, and regress acceptance on Fit. Since the prior builds in part of a steeper slope, the real test is whether the difference survives neighbors' verdicts. H3 holds only if the newcomer's slope is steeper, with a 95% confidence interval excluding zero, in both clustered (similar values grouped) and mixed (random) networks.

## V. Verification and Validation

Unit tests will check each agent rule, and diagnostic runs will confirm that the categorical prior applies only to newcomers and that rereading reaches established stakeholders, the two weak points in the original model (Left, 2026). A sensitivity sweep will check that outputs move as expected, and the main validation target is reproducing split verdicts on a single reversal, like those the 2026 schedule drew. Diagnostic runs will also report the share of stakeholders whose Trust Score never rises during recovery, separating failures to recover that follow from rereading from those caused by the absence of Peer Support.

## VI. Conclusion

If the hypotheses hold, agencies planning a reversal should expect to be judged on their record as well as the evidence, and newcomers on their visible values until they build a record.

## VII. References

Akerlof, K., Tyler, C., Canino, H., Allegra, A., et al. (in press). *Communicating science for policy: A guide for engaging decision-makers.* Routledge.

Ansell, C., & Geyer, R. (2017). ‘Pragmatic complexity’: A new foundation for moving beyond “evidence-based policy making”? *Policy Studies, 38*(2), 149–167.

Associated Press. (2020, September 18). CDC drops controversial testing advice that caused backlash. *WTTW News.* https://news.wttw.com/2020/09/18/cdc-drops-controversial-testing-advice-caused-backlash

Axelrod, R. (1997). The dissemination of culture: A model with local convergence and global polarization. *Journal of Conflict Resolution, 41*(2), 203–226.

Calder, M., Craig, C., Culley, D., de Cani, R., Donnelly, C. A., Douglas, R., Edmonds, B., Gascoigne, J., Gilbert, N., Hargrove, C., Hinds, D., Lane, D. C., Mitchell, D., Pavey, G., Robertson, D., Rosewell, B., Sherwin, S., Walport, M., & Wilson, A. (2018). Computational modelling for decision-making: where, why, what, who and how. *Royal Society Open Science*, *5*(6), 172096. https://doi.org/10.1098/rsos.172096

Carson, J. A. S., Lichtenstein, A. H., Anderson, C. A. M., Appel, L. J., Kris-Etherton, P. M., Meyer, K. A., Petersen, K., Polonsky, T., & Van Horn, L. (2020). Dietary cholesterol and cardiovascular risk: A science advisory from the American Heart Association. *Circulation, 141*(3), e39–e53. https://doi.org/10.1161/CIR.0000000000000743

Cash, D. W., Clark, W. C., Alcock, F., Dickson, N. M., Eckley, N., Guston, D. H., Jäger, J., & Mitchell, R. B. (2003). Knowledge systems for sustainable development. *Proceedings of the National Academy of Sciences, 100*(14), 8086–8091.

Castellano, C., Fortunato, S., & Loreto, V. (2009). Statistical physics of social dynamics. *Reviews of Modern Physics, 81*(2), 591–646.

Congressional Research Service. (2026). *The 2026 childhood immunization schedule* (CRS Report No. R48982). https://www.everycrsreport.com/reports/R48982.html

Earle, T. C., & Cvetkovich, G. T. (1995). *Social trust: Toward a cosmopolitan society.* Praeger.

Feltovich, N., Harbaugh, R., & To, T. (2002). Too cool for school? Signalling and countersignalling. *RAND Journal of Economics, 33*(4), 630–649.

Funtowicz, S. O., & Ravetz, J. R. (1993). Science for the post-normal age. *Futures, 25*(7), 739–755.

Henrich, J., & Gil-White, F. J. (2001). The evolution of prestige: Freely conferred deference as a mechanism for enhancing the benefits of cultural transmission. *Evolution and Human Behavior, 22*(3), 165–196.

Howlett, M. (2011). *Designing public policies: Principles and instruments.* Routledge.

Left, S. (2026). *Permission to deviate: How audiences grant and withdraw prestige through selective trust* [Unpublished manuscript]. George Mason University.

Mayer, R. C., Davis, J. H., & Schoorman, F. D. (1995). An integrative model of organizational trust. *Academy of Management Review, 20*(3), 709–734.

Oswald, Y., Malleson, N., & Suchak, K. (2024). An agent-based model of the 2020 international policy diffusion in response to the COVID-19 pandemic with particle filter. *Journal of Artificial Societies and Social Simulation, 27*(2), 3.

Patashnik, E. M. (2008). *Reforms at risk: What happens after major policy changes are enacted.* Princeton University Press.

Physicians Committee for Responsible Medicine. (2016, January 7). *The Physicians Committee praises new dietary guidelines for strengthening cholesterol warnings, but demands investigation into cholesterol money trail* [Press release]. https://www.pcrm.org/news/news-releases/physicians-committee-praises-new-dietary-guidelines-strengthening-cholesterol

Ridgeway, C. L. (2014). Why status matters for inequality. *American Sociological Review, 79*(1), 1–15.

Ridgeway, C. L., & Markus, H. R. (2022). The significance of status: What it is and how it shapes inequality. *RSF: The Russell Sage Foundation Journal of the Social Sciences, 8*(7), 1–25.

Siegrist, M., Cvetkovich, G., & Roth, C. (2000). Salient value similarity, social trust, and risk/benefit perception. *Risk Analysis, 20*(3), 353–362.

Slovic, P. (1993). Perceived risk, trust, and democracy. *Risk Analysis, 13*(6), 675–682.

U.S. Department of Health and Human Services & U.S. Department of Agriculture. (2015, December). *2015–2020 Dietary Guidelines for Americans* (8th ed.). https://odphp.health.gov/dietaryguidelines/2015/guidelines/
