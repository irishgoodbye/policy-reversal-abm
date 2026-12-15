# Permission to Change Course: Policy Reversal ABM

An agent-based model in NetLogo 6.4.0 exploring how people and organizations judge a government agency when it updates non-binding public advice.

When an agency changes voluntary guidance—like dietary recommendations or vaccine schedules—it cannot use fines or laws to force compliance. It relies on being believed. This simulation puts 500 stakeholders and 1 central agency on a small-world social network to see how trust holds up, splits, or collapses after a policy flip.

## How It Works

Each round (tick), the agency either keeps its word or slips. Stakeholders decide whether to trust the updated advice by multiplying three things:

* **Track Record:** Has the agency kept its word over the last 20 moves?
* **Fit:** Does the agency share my core values across 15 issues?
* **Peer Support:** Do the people around me trust it, balanced against my own judgment (`EPSILON`)?

Because these three parts multiply, a strong peer group cannot make up for a broken track record or clashing values. Trust rises slowly (`+0.01`) when the agency clears a stakeholder's bar and drops twice as fast (`-0.02`) when it falls short.

## Folder Guide

* `model/` — The NetLogo simulation (`Policy_Reversal_ABMv3_lte.nlogo`).
* `docs/` — The ODD protocol and the Verification and Validation report.
* `scripts/` — The Python script (`generate_figures.py`) used to analyze the BehaviorSpace tables and build the charts.
* `data/` — Raw BehaviorSpace `.csv` outputs from the calibration, sensitivity, hypothesis (H1, H1b, H2a, H2b, H3), and historical case runs.
* `figures/` — Exported `.png` charts from the paper (`fig2_h1_h1b.png` through `fig6_cases.png`).

## Running the Model

1. **Requirements:** NetLogo 6.4.0 to run the simulation, plus Python 3 with `numpy`, `pandas`, `matplotlib`, and `scipy` if you want to regenerate the figures.
2. **Basic Run:** Download `model/Policy_Reversal_ABMv3_lte.nlogo` (click the file, then Download raw file, or use Code › Download ZIP) and open it in NetLogo 6.4.0 with File › Open. Copy-pasting the code will not work, since the file also holds the interface and BehaviorSpace experiments. Click **Setup**, then **Go**. The agency builds a track record for 99 ticks, flips its policy at tick 100, and runs through tick 600.
3. **Code Checks:** Type `verify` in the NetLogo Command Center to run the 50 automated checks covering network setup, the policy flip, reappraisal rules, and boundary cases.
4. **Reproducing Figures:** Unzip the three zipped tables in `data/`, place all the `.csv` files and `scripts/generate_figures.py` in the same working folder, and run `python generate_figures.py`.

## Author

Shannon Left — George Mason University (CSS 665, Fall 2026)
