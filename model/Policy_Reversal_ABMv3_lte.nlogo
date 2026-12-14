; Policy Reversal ABM (CSS 665 final project - Shannon Left, GMU, 2026)
; Adapted from selective-trust-abm (tag v2).
;
; Interface widgets expected on the GUI tab:
;   Choosers: EXPERIMENT-MODE, VALUE-LAYOUT, COLLAPSE-MODE
;   Sliders:  VALUE-MATCH-PROB, CONSISTENCY-RATE, EPSILON,
;             EVALUATION-THRESHOLD, LOSS-TO-GAIN-RATIO, REREADING-THRESHOLD
;   Buttons:  setup, go, force-collapse-all

globals [
  ;; structural defaults (can be overridden by BehaviorSpace or verify before setup-world)
  NUM-FEATURES          ; 15 binary traits -> 16 possible Fit levels (0/15 to 15/15)
  NUM-STAKEHOLDERS      ; 500
  SPONSOR-EXTRA-LINKS   ; 10 extra ties on top of the Watts-Strogatz hub
  CLUSTER-SIZE          ; block size of 10 in "clustered" layout
  CLUSTER-NOISE         ; 0.10 feature flip prob inside clusters
  INITIAL-TRUST-SCORE   ; 0.50 neutral start
  SECONDHAND-OBS-PROB   ; 1.0 default (direct neighbors always observe at 1.0; see D10)
  RECORD-WINDOW         ; 20-action rolling memory
  REVERSAL-TICK         ; tick 100 flips stated-policy and opens evaluation
  EVALUATION-WINDOW     ; 500 ticks post-reversal (stops at 600)
  RECOVERY-WINDOW       ; 500 ticks after a forced collapse shock
  TRUST-GAIN            ; +0.01 step when evaluation clears threshold
  ACCEPTANCE-THRESHOLD  ; 0.60 cutoff for accepted?
  SEED-SHARE            ; top 10% by standing seeded in H1b
  CATEGORY-SCALAR       ; 1.00 prior scale (H3)
  MISMATCH-PENALTY      ; 2.00 exponent on Fit for newcomers (H3)
  CASE-ID               ; used by case_scenarios sweeps

  ;; runtime state
  the-sponsor
  phase                 ; "build", "evaluate", or "recovery"
  shock-tick            ; -1 unless force-collapse-all was triggered
  reread-trigger?       ; turned off during H2a forced-collapse runs so agents don't double-collapse
]

breed [sponsors sponsor]
breed [stakeholders stakeholder]

turtles-own [
  value-vector          ; 15-bit policy/value vector (Axelrod 1997)
]

sponsors-own [
  stated-policy         ; 0 or 1
  last-action           ; 1 = kept word, 0 = slipped, -1 = init or reversal tick
]

stakeholders-own [
  fit                   ; fraction of matching features with sponsor
  trust-score           ; bounded in [0, 1]
  peer-support          ; standing-weighted neighbor trust
  evaluation            ; current tick's evaluation score
  next-trust-score      ; staged for synchronous update
  observed-record       ; rolling list: 1 = kept, 0 = broken, -1 = reread as insincere
  standing              ; U(0, 1) influence weight (D1)
  accepted?             ; true if trust-score >= ACCEPTANCE-THRESHOLD
  ticks-since-collapse  ; -1 until first collapse
  rose-during-recovery? ; tracks whether trust ever ticked upward post-collapse
]


;; --- Setup & World Initialization ---

to init-constants
  if NUM-FEATURES = 0 [ set NUM-FEATURES 15 ]
  if NUM-STAKEHOLDERS = 0 [ set NUM-STAKEHOLDERS 500 ]
  if SPONSOR-EXTRA-LINKS = 0 [ set SPONSOR-EXTRA-LINKS 10 ]
  if CLUSTER-SIZE = 0 [ set CLUSTER-SIZE 10 ]
  if CLUSTER-NOISE = 0 [ set CLUSTER-NOISE 0.1 ]
  if INITIAL-TRUST-SCORE = 0 [ set INITIAL-TRUST-SCORE 0.5 ]
  if SECONDHAND-OBS-PROB = 0 [ set SECONDHAND-OBS-PROB 1.0 ]
  if RECORD-WINDOW = 0 [ set RECORD-WINDOW 20 ]
  if REVERSAL-TICK = 0 [ set REVERSAL-TICK 100 ]
  if EVALUATION-WINDOW = 0 [ set EVALUATION-WINDOW 500 ]
  if RECOVERY-WINDOW = 0 [ set RECOVERY-WINDOW 500 ]
  if TRUST-GAIN = 0 [ set TRUST-GAIN 0.01 ]
  if ACCEPTANCE-THRESHOLD = 0 [ set ACCEPTANCE-THRESHOLD 0.6 ]
  if SEED-SHARE = 0 [ set SEED-SHARE 0.10 ]
  if CATEGORY-SCALAR = 0 [ set CATEGORY-SCALAR 1.0 ]
  if MISMATCH-PENALTY = 0 [ set MISMATCH-PENALTY 2.0 ]
  set SHOW-LABELS false
end

to setup
  clear-all
  init-constants
  setup-world
end

; Kept separate from `setup` so BehaviorSpace and `verify` can tweak constants
; right after `init-constants` without `clear-all` wiping them out.
to setup-world
  if NUM-STAKEHOLDERS = 0 [ init-constants ]
  clear-turtles
  set shock-tick -1
  set reread-trigger? true

  if REREADING-THRESHOLD > EVALUATION-THRESHOLD [
    print "WARNING: REREADING-THRESHOLD should not exceed EVALUATION-THRESHOLD."
  ]

  create-stakeholders (NUM-STAKEHOLDERS + 1) [
    setxy random-xcor random-ycor
  ]
  setup-network
  place-sponsor
  assign-values
  ask stakeholders [ init-stakeholder ]
  if EXPERIMENT-MODE = "H1b-seed-standing" [ apply-high-standing-seed ]

  ask the-sponsor [
    set stated-policy 1
    set last-action -1
  ]
  set phase "build"

  ; Quick spring layout just so the view isn't a total hairball on startup
  repeat 30 [ layout-spring turtles links 0.5 10 1.0 ]
  ask turtles [ update-appearance ]
  reset-ticks
end

; Watts-Strogatz small-world ring lattice (k = 6, rewiring p = 0.10)
to setup-network
  let k 6
  let rewire-prob 0.1
  let node-list sort turtles
  let n length node-list

  foreach range n [ i ->
    ask item i node-list [
      foreach range (k / 2) [ j ->
        let buddy item ((i + j + 1) mod n) node-list
        if buddy != self and not link-neighbor? buddy [ create-link-with buddy ]
      ]
    ]
  ]

  ask links [
    if random-float 1 < rewire-prob [
      let t1 end1
      let new-buddy one-of turtles with [ self != t1 and not link-neighbor? t1 ]
      if new-buddy != nobody [
        ask t1 [ create-link-with new-buddy ]
        die
      ]
    ]
  ]
end

; Put the agency on the highest-degree hub node and give it 10 extra reach links
to place-sponsor
  let hub max-one-of turtles [ count link-neighbors ]
  ask hub [
    set breed sponsors
    repeat SPONSOR-EXTRA-LINKS [
      let buddy one-of other turtles with [ not link-neighbor? myself ]
      if buddy != nobody [ create-link-with buddy ]
    ]
  ]
  set the-sponsor hub
end

to assign-values
  ask the-sponsor [ set value-vector n-values NUM-FEATURES [ random 2 ] ]
  let s-vec [value-vector] of the-sponsor

  ifelse VALUE-LAYOUT = "mixed" [
    ask stakeholders [ set value-vector draw-vector s-vec ]
  ] [
    ; "clustered": blocks of 10 neighbors share a base draw with 10% bit noise
    let ordered sort stakeholders
    let base draw-vector s-vec
    foreach range length ordered [ i ->
      if i mod CLUSTER-SIZE = 0 [ set base draw-vector s-vec ]
      let fresh draw-vector s-vec
      ask item i ordered [
        set value-vector (map [ [b f] -> ifelse-value (random-float 1 < CLUSTER-NOISE) [f] [b] ] base fresh)
      ]
    ]
  ]

  ask stakeholders [ set fit compute-fit self the-sponsor ]
end

to-report draw-vector [s-vec]
  report map [ v -> ifelse-value (random-float 1 < VALUE-MATCH-PROB) [v] [1 - v] ] s-vec
end

to-report compute-fit [a b]
  let va [value-vector] of a
  let vb [value-vector] of b
  report (length filter [ i -> item i va = item i vb ] (range NUM-FEATURES)) / NUM-FEATURES
end

to init-stakeholder
  set trust-score INITIAL-TRUST-SCORE
  set observed-record []
  set standing random-float 1
  set peer-support 0
  set evaluation 0
  set next-trust-score trust-score
  set accepted? (trust-score >= ACCEPTANCE-THRESHOLD)
  set ticks-since-collapse -1
  set rose-during-recovery? false
end

; H1b treatment: seed top SEED-SHARE of stakeholders by standing at the acceptance threshold
to apply-high-standing-seed
  let n-seed round (SEED-SHARE * count stakeholders)
  if n-seed > 0 [
    let ranked reverse sort-on [standing] stakeholders
    foreach sublist ranked 0 (min (list n-seed length ranked)) [ s ->
      ask s [
        set trust-score ACCEPTANCE-THRESHOLD
        set next-trust-score trust-score
        set accepted? true
      ]
    ]
  ]
end


;; --- Main Step & Policy Reversal ---

to go
  if phase = "recovery" and ticks >= shock-tick + RECOVERY-WINDOW [ stop ]
  if phase != "recovery" and ticks >= REVERSAL-TICK + EVALUATION-WINDOW [ stop ]

  tick
  ifelse ticks = REVERSAL-TICK [
    reverse-policy
  ] [
    ask the-sponsor [ act ]
    ask stakeholders [ observe-sponsor ]
  ]

  if phase = "evaluate" or phase = "recovery" [
    evaluate-sponsor
    if reread-trigger? [ check-collapse ]
    update-recovery-stats
  ]

  ask turtles [ update-appearance ]
end

to act
  set last-action ifelse-value (random-float 1 < CONSISTENCY-RATE) [1] [0]
end

; At REVERSAL-TICK, flip policy without recording a -1 in stakeholder memory (see D6).
; In H3-newcomer mode, wipe memory clean so the incoming sponsor starts from scratch.
to reverse-policy
  ask the-sponsor [
    set stated-policy 1 - stated-policy
    set last-action -1
  ]
  if EXPERIMENT-MODE = "H3-newcomer" [
    ask stakeholders [ set observed-record [] ]
  ]
  set phase "evaluate"
end

to observe-sponsor
  let p ifelse-value (link-neighbor? the-sponsor) [1] [SECONDHAND-OBS-PROB]
  if random-float 1 < p [
    set observed-record lput ([last-action] of the-sponsor) observed-record
    if length observed-record > RECORD-WINDOW [
      set observed-record but-first observed-record
    ]
  ]
end

to-report track-record
  report ifelse-value (empty? observed-record) [0] [mean observed-record]
end


;; --- Evaluation Logic (H1, H2, H3) ---

to-report using-categorical-prior?
  report (EXPERIMENT-MODE = "H3-newcomer") and (length observed-record < RECORD-WINDOW)
end

to evaluate-sponsor
  ; Stage 1: synchronous evaluation using current neighbor trust scores
  ask stakeholders [
    set peer-support compute-peer-support
    let peer-term (EPSILON + (1 - EPSILON) * peer-support)

    ifelse EXPERIMENT-MODE = "H1-mimicry-only" [
      set evaluation peer-support
    ] [
      ifelse using-categorical-prior? [
        set evaluation CATEGORY-SCALAR * (fit ^ MISMATCH-PENALTY) * peer-term
      ] [
        set evaluation track-record * fit * peer-term
      ]
    ]

    set next-trust-score ifelse-value (evaluation >= EVALUATION-THRESHOLD)
      [ trust-score + TRUST-GAIN ]
      [ trust-score - TRUST-GAIN * LOSS-TO-GAIN-RATIO ]
  ]

  ; Stage 2: commit trust updates and check acceptance
  ask stakeholders [
    let prev-trust trust-score
    set trust-score precision (max (list 0 (min (list 1 next-trust-score)))) 10
    set accepted? (trust-score >= ACCEPTANCE-THRESHOLD)
    if ticks-since-collapse >= 0 and trust-score > prev-trust [
      set rose-during-recovery? true
    ]
  ]
end

to-report compute-peer-support
  let peers link-neighbors with [ breed = stakeholders ]
  if not any? peers [ report 0 ]
  let total-standing sum [standing] of peers
  if total-standing = 0 [ report 0 ]
  report (sum [standing * trust-score] of peers) / total-standing
end


;; --- Reappraisal & Recovery (H2a / H2b) ---

to check-collapse
  ask stakeholders [
    if ticks-since-collapse = -1 and evaluation < REREADING-THRESHOLD [
      trigger-collapse self COLLAPSE-MODE
    ]
  ]
end

to trigger-collapse [agent mode]
  ask agent [
    set ticks-since-collapse 0
    set rose-during-recovery? false
    ifelse mode = "erase" [
      set observed-record []
    ] [
      ; Reread past kept promises as insincere (-1)
      set observed-record map [ a -> ifelse-value (a = 1) [-1] [a] ] observed-record
    ]
  ]
end

; Exogenous shock used in H2a/H2b: slash everyone's trust by 90% and trigger collapse
to force-collapse-all
  ask stakeholders [
    set trust-score precision (trust-score * 0.1) 10
    set accepted? (trust-score >= ACCEPTANCE-THRESHOLD)
    trigger-collapse self COLLAPSE-MODE
  ]
  set reread-trigger? false
  set shock-tick ticks
  set phase "recovery"
  ask turtles [ update-appearance ]
end

to update-recovery-stats
  ask stakeholders with [ ticks-since-collapse >= 0 ] [
    set ticks-since-collapse ticks-since-collapse + 1
  ]
end


;; --- View Styling ---

to update-appearance
  ifelse breed = sponsors [
    set shape "star"
    set color yellow
    set size 2.5
    set label ""
  ] [
    set shape "circle"
    set color ifelse-value accepted? [ green ] [ scale-color blue trust-score 0 1 ]
    set size 0.5 + fit
    ifelse SHOW-LABELS
      [ set label precision fit 2 ]
      [ set label "" ]
  ]
end


;; --- Reporters (Plots, Monitors & BehaviorSpace) ---

to-report uptake
  report (count stakeholders with [accepted?]) / (count stakeholders)
end

to-report mean-trust-score
  report mean [trust-score] of stakeholders
end

to-report mean-track-record
  report mean [track-record] of stakeholders
end

to-report mean-fit
  report mean [fit] of stakeholders
end

to-report sponsor-degree
  report [count link-neighbors] of the-sponsor
end

to-report neighbor-value-similarity
  report mean [ ifelse-value (any? link-neighbors with [breed = stakeholders])
    [ mean [compute-fit self myself] of link-neighbors with [breed = stakeholders] ]
    [ 0 ] ] of stakeholders
end

to-report moderate-fit-uptake
  let grp stakeholders with [fit >= 0.4 and fit <= 0.6]
  if not any? grp [ report 0 ]
  report (count grp with [accepted?]) / (count grp)
end

to-report low-fit-uptake
  let grp stakeholders with [fit < 0.25]
  if not any? grp [ report 0 ]
  report (count grp with [accepted?]) / (count grp)
end

to-report share-collapsed
  report (count stakeholders with [ticks-since-collapse >= 0]) / (count stakeholders)
end

to-report share-never-rose-in-recovery
  let collapsed stakeholders with [ticks-since-collapse > 0]
  if not any? collapsed [ report 0 ]
  report (count collapsed with [not rose-during-recovery?]) / (count collapsed)
end

; OLS slope of binary acceptance (0/1) on stakeholder Fit
to-report acceptance-fit-slope
  let mean-x mean [fit] of stakeholders
  let mean-y uptake
  let num sum [ (fit - mean-x) * ((ifelse-value accepted? [1] [0]) - mean-y) ] of stakeholders
  let den sum [ (fit - mean-x) ^ 2 ] of stakeholders
  if den = 0 [ report 0 ]
  report num / den
end


;; --- Self-Test Suite (50 checks across 9 subsystems; type `verify` in Command Center) ---

to verify
  let saved (list EXPERIMENT-MODE VALUE-LAYOUT VALUE-MATCH-PROB CONSISTENCY-RATE
    EPSILON EVALUATION-THRESHOLD LOSS-TO-GAIN-RATIO COLLAPSE-MODE REREADING-THRESHOLD)
  let f 0
  let n 0

  print "=== VERIFY: Policy Reversal ABM (Streamlined, 50 checks) ==="

  print "-- A. Structure --"
  verify-defaults
  random-seed 1 setup-world
  set f f + check "A1 one sponsor and NUM-STAKEHOLDERS stakeholders"
    (count sponsors = 1 and count stakeholders = NUM-STAKEHOLDERS)
  set f f + check "A2 link count = 3 x (N + 1) + SPONSOR-EXTRA-LINKS"
    (count links = 3 * (NUM-STAKEHOLDERS + 1) + SPONSOR-EXTRA-LINKS)
  set f f + check "A3 sponsor has the highest degree"
    ([count link-neighbors] of the-sponsor = max [count link-neighbors] of turtles)
  set f f + check (word "A4 mean stakeholder degree about 6 (" precision mean [count link-neighbors] of stakeholders 2 ")")
    (abs (mean [count link-neighbors] of stakeholders - 6) < 0.2)
  set f f + check "A5 Fit takes only the 16 levels"
    (all? stakeholders [ near? (fit * NUM-FEATURES) (round (fit * NUM-FEATURES)) ])
  set f f + check (word "A6 (stat) mixed: neighbor similarity about 0.5 (" precision neighbor-value-similarity 3 ")")
    (abs (neighbor-value-similarity - 0.5) < 0.05)

  set VALUE-MATCH-PROB 1 random-seed 2 setup-world
  set f f + check "A7 VALUE-MATCH-PROB 1 gives Fit 1 for everyone" (all? stakeholders [fit = 1])
  set VALUE-MATCH-PROB 0 random-seed 2 setup-world
  set f f + check "A8 VALUE-MATCH-PROB 0 gives Fit 0 for everyone" (all? stakeholders [fit = 0])

  set VALUE-MATCH-PROB 0.5 set VALUE-LAYOUT "clustered" random-seed 3 setup-world
  set f f + check (word "A9 (stat) clustered: neighbor similarity 0.7-0.9 (" precision neighbor-value-similarity 3 ")")
    (neighbor-value-similarity > 0.7 and neighbor-value-similarity < 0.9)
  set f f + check (word "A10 (stat) clustered: mean Fit still near 0.5 (" precision mean-fit 3 ")")
    (abs (mean-fit - 0.5) < 0.05)
  set n n + 10

  print "-- B. Build phase --"
  verify-defaults
  random-seed 4 setup-world
  run-to (REVERSAL-TICK - 1)
  set f f + check "B1 still in build phase with stated policy 1"
    (phase = "build" and [stated-policy] of the-sponsor = 1)
  set f f + check "B2 Trust Score unchanged before the reversal (D4)"
    (all? stakeholders [trust-score = INITIAL-TRUST-SCORE])
  set f f + check "B3 every record is full (RECORD-WINDOW long)"
    (all? stakeholders [length observed-record = RECORD-WINDOW])
  set f f + check "B4 records hold only 0s and 1s"
    (all? stakeholders [ empty? filter [a -> a != 0 and a != 1] observed-record ])
  set f f + check "B5 at SECONDHAND-OBS-PROB 1, everyone has the same record (D3)"
    (length remove-duplicates [observed-record] of stakeholders = 1)
  set n n + 5

  print "-- C. Reversal and first evaluation --"
  set REREADING-THRESHOLD 0
  let before map [s -> [observed-record] of s] sort stakeholders
  go
  set f f + check "C1 reversal at REVERSAL-TICK: policy flipped, phase = evaluate"
    (ticks = REVERSAL-TICK and [stated-policy] of the-sponsor = 0 and phase = "evaluate")
  set f f + check "C2 reversal is not recorded (D6)"
    (before = map [s -> [observed-record] of s] sort stakeholders)
  set f f + check "C3 Peer Support = starting trust for all (synchronous snapshot)"
    (all? stakeholders [near? peer-support INITIAL-TRUST-SCORE])
  set f f + check "C4 evaluation = Track Record x Fit x [eps + (1 - eps) x Peer Support]"
    (all? stakeholders [ near? evaluation (track-record * fit * (EPSILON + (1 - EPSILON) * peer-support)) ])
  set f f + check "C5 trust moved by exactly +gain or -gain x ratio"
    (all? stakeholders [ ifelse-value (evaluation >= EVALUATION-THRESHOLD)
      [ near? trust-score (INITIAL-TRUST-SCORE + TRUST-GAIN) ]
      [ near? trust-score (INITIAL-TRUST-SCORE - TRUST-GAIN * LOSS-TO-GAIN-RATIO) ] ])
  set f f + check "C6 both gains and losses occur"
    (any? stakeholders with [evaluation >= EVALUATION-THRESHOLD] and
     any? stakeholders with [evaluation < EVALUATION-THRESHOLD])
  set n n + 6

  print "-- D. End of run --"
  run-to (REVERSAL-TICK + EVALUATION-WINDOW)
  set f f + check "D1 Trust Score stays within 0-1"
    (min [trust-score] of stakeholders >= 0 and max [trust-score] of stakeholders <= 1)
  set f f + check "D2 accepted? matches Trust Score >= ACCEPTANCE-THRESHOLD"
    (not any? stakeholders with [accepted? != (trust-score >= ACCEPTANCE-THRESHOLD)])
  let t-end ticks
  go
  set f f + check "D3 run stops at REVERSAL-TICK + EVALUATION-WINDOW"
    (t-end = REVERSAL-TICK + EVALUATION-WINDOW and ticks = t-end)
  set n n + 3

  print "-- E. Extreme cases --"
  verify-defaults set VALUE-MATCH-PROB 1 set CONSISTENCY-RATE 1
  random-seed 5 setup-world run-to (REVERSAL-TICK - 1)
  set f f + check "E1 CONSISTENCY-RATE 1 gives Track Record 1" (mean-track-record = 1)
  run-to (REVERSAL-TICK + EVALUATION-WINDOW)
  set f f + check "E2 perfect Fit and record: uptake = 1" (uptake = 1)

  verify-defaults set VALUE-MATCH-PROB 0
  random-seed 6 setup-world run-to (REVERSAL-TICK + EVALUATION-WINDOW)
  set f f + check "E3 Fit 0: uptake = 0 (mismatch cannot be offset)" (uptake = 0)

  verify-defaults set EVALUATION-THRESHOLD 0 set REREADING-THRESHOLD 0
  random-seed 7 setup-world run-to (REVERSAL-TICK + EVALUATION-WINDOW)
  set f f + check "E4 threshold 0: uptake = 1" (uptake = 1)

  verify-defaults set EPSILON 1 set REREADING-THRESHOLD 0
  random-seed 8 setup-world run-to REVERSAL-TICK
  set f f + check "E5 EPSILON 1: Peer Support has no effect (evaluation = TR x Fit)"
    (all? stakeholders [ near? evaluation (track-record * fit) ])

  verify-defaults set EPSILON 0 set INITIAL-TRUST-SCORE 0
  random-seed 9 setup-world run-to (REVERSAL-TICK + EVALUATION-WINDOW)
  set f f + check "E6 EPSILON 0 with no peer trust: nobody can gain"
    (uptake = 0 and max [trust-score] of stakeholders = 0)
  set n n + 6

  print "-- F. D10 observation --"
  verify-defaults set SECONDHAND-OBS-PROB 0
  random-seed 10 setup-world run-to RECORD-WINDOW
  set f f + check "F1 at 0, only the sponsor's direct neighbors have a record"
    (all? stakeholders [ (not empty? observed-record) = link-neighbor? the-sponsor ])
  set f f + check "F2 direct neighbors see every action"
    (all? stakeholders with [link-neighbor? the-sponsor] [length observed-record = RECORD-WINDOW])

  verify-defaults set SECONDHAND-OBS-PROB 0.5
  random-seed 11 setup-world run-to RECORD-WINDOW
  let far mean [length observed-record] of stakeholders with [not link-neighbor? the-sponsor]
  set f f + check (word "F3 (stat) at 0.5, others see about half (" precision far 2 " of " RECORD-WINDOW ")")
    (abs (far - RECORD-WINDOW / 2) < 0.1 * RECORD-WINDOW)
  set n n + 3

  print "-- G. Collapse & recovery (H2a) --"
  verify-defaults set COLLAPSE-MODE "erase" set REREADING-THRESHOLD 0.15
  random-seed 12 setup-world run-to REVERSAL-TICK
  set f f + check "G1 erase mode clears observed-record for collapsed stakeholders"
    (all? stakeholders with [evaluation < REREADING-THRESHOLD] [empty? observed-record and ticks-since-collapse = 1])
  set f f + check "G2 stakeholders above REREADING-THRESHOLD do not collapse"
    (all? stakeholders with [evaluation >= REREADING-THRESHOLD] [ticks-since-collapse = -1])

  verify-defaults set COLLAPSE-MODE "reread" set CONSISTENCY-RATE 1 set REREADING-THRESHOLD 0.15
  random-seed 13 setup-world run-to REVERSAL-TICK
  set f f + check "G3 reread mode flips 1s to -1s"
    (all? stakeholders with [evaluation < REREADING-THRESHOLD] [near? track-record -1])

  let collapsed-sample one-of stakeholders with [ticks-since-collapse = 1]
  go
  set f f + check "G4 cooldown (D2): collapsed stakeholder increments timer instead of resetting"
    ([ticks-since-collapse] of collapsed-sample = 2)

  verify-defaults set COLLAPSE-MODE "reread" set CONSISTENCY-RATE 1
  random-seed 14 setup-world run-to (REVERSAL-TICK + 10)
  let pre-shock-trust map [s -> [trust-score] of s] sort stakeholders
  force-collapse-all
  let post-shock-trust map [s -> [trust-score] of s] sort stakeholders
  set f f + check "G5 force-collapse-all cuts every stakeholder's trust to 10%"
    (and-list (map [ [a b] -> near? b (precision (a * 0.1) 10) ] pre-shock-trust post-shock-trust))
  set f f + check "G6 force-collapse-all sets phase = recovery and turns off reread-trigger?"
    (phase = "recovery" and not reread-trigger? and all? stakeholders [near? track-record -1])

  set RECOVERY-WINDOW 25
  run-to (shock-tick + RECOVERY-WINDOW)
  set f f + check "G7 after RECORD-WINDOW new actions, reread -1s age out (track-record -> 1)"
    (near? mean-track-record 1)
  let t-rec ticks
  go
  set f f + check "G8 recovery run stops at shock-tick + RECOVERY-WINDOW"
    (t-rec = shock-tick + RECOVERY-WINDOW and ticks = t-rec)
  set n n + 8

  print "-- H. Newcomer categorical prior (H3) --"
  verify-defaults
  random-seed 15 setup-world run-to REVERSAL-TICK
  set f f + check "H1 baseline sponsor never uses categorical prior"
    (count stakeholders with [using-categorical-prior?] = 0)

  verify-defaults set EXPERIMENT-MODE "H3-newcomer" set REREADING-THRESHOLD 0
  random-seed 16 setup-world run-to REVERSAL-TICK
  set f f + check "H2 newcomer wipes observed-record at reversal"
    (all? stakeholders [empty? observed-record and using-categorical-prior?])
  set f f + check "H3 categorical prior formula: scalar x Fit^penalty x floored Peer Support"
    (all? stakeholders [ near? evaluation (CATEGORY-SCALAR * (fit ^ MISMATCH-PENALTY) * (EPSILON + (1 - EPSILON) * peer-support)) ])

  run-to (REVERSAL-TICK + RECORD-WINDOW)
  set f f + check "H4 once RECORD-WINDOW actions are seen, all stakeholders exit the prior"
    (count stakeholders with [using-categorical-prior?] = 0)

  verify-defaults set EXPERIMENT-MODE "H3-newcomer" set SECONDHAND-OBS-PROB 0
  random-seed 17 setup-world run-to (REVERSAL-TICK + RECORD-WINDOW)
  set f f + check "H5 (D10) direct neighbors exit prior after RECORD-WINDOW ticks"
    (all? stakeholders with [link-neighbor? the-sponsor] [not using-categorical-prior?])
  set f f + check "H6 (D10) non-neighbors stay on prior when SECONDHAND-OBS-PROB = 0"
    (all? stakeholders with [not link-neighbor? the-sponsor] [using-categorical-prior?])
  set n n + 6

  print "-- I. H1 & H1b Experiment Modes --"
  verify-defaults set EXPERIMENT-MODE "H1-mimicry-only" set REREADING-THRESHOLD 0
  random-seed 18 setup-world run-to REVERSAL-TICK
  set f f + check "I1 H1 mimicry-only sets evaluation = peer-support alone"
    (all? stakeholders [near? evaluation peer-support])

  verify-defaults set EXPERIMENT-MODE "H1b-seed-standing"
  random-seed 19 setup-world
  let seeded stakeholders with [accepted?]
  let unseeded stakeholders with [not accepted?]
  set f f + check "I2 H1b seed activates exact SEED-SHARE of stakeholders"
    (count seeded = round (SEED-SHARE * NUM-STAKEHOLDERS))
  set f f + check "I3 H1b seeded stakeholders all have higher Standing than unseeded ones"
    (min [standing] of seeded >= max [standing] of unseeded)
  set n n + 3

  print (word "=== " (n - f) " of " n " passed, " f " failed ===")
  init-constants
  set EXPERIMENT-MODE item 0 saved    set VALUE-LAYOUT item 1 saved
  set VALUE-MATCH-PROB item 2 saved   set CONSISTENCY-RATE item 3 saved
  set EPSILON item 4 saved            set EVALUATION-THRESHOLD item 5 saved
  set LOSS-TO-GAIN-RATIO item 6 saved set COLLAPSE-MODE item 7 saved
  set REREADING-THRESHOLD item 8 saved
  print "Settings restored. Press Setup before your next run."
end

to verify-defaults
  init-constants
  set EXPERIMENT-MODE "baseline"
  set VALUE-LAYOUT "mixed"
  set VALUE-MATCH-PROB 0.5
  set CONSISTENCY-RATE 0.9
  set SECONDHAND-OBS-PROB 1.0
  set EPSILON 0.5
  set EVALUATION-THRESHOLD 0.3
  set LOSS-TO-GAIN-RATIO 2
  set COLLAPSE-MODE "reread"
  set REREADING-THRESHOLD 0.15
  set INITIAL-TRUST-SCORE 0.5
  ; Shortened windows to keep the 50-check suite fast
  set RECORD-WINDOW 10
  set REVERSAL-TICK 60
  set EVALUATION-WINDOW 60
end

to-report check [msg ok?]
  print (word (ifelse-value ok? ["PASS "] ["FAIL "]) msg)
  report ifelse-value ok? [0] [1]
end

to-report near? [a b]
  report abs (a - b) < 1e-9
end

to-report and-list [bools]
  report empty? filter [ b -> not b ] bools
end

to run-to [t]
  while [ticks < t] [
    let prev-ticks ticks
    go
    if ticks = prev-ticks [ stop ]
  ]
end
@#$#@#$#@
GRAPHICS-WINDOW
342
10
779
448
-1
-1
13.0
1
10
1
1
1
0
1
1
1
-16
16
-16
16
0
0
1
ticks
30.0

BUTTON
10
10
85
43
Setup
setup
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

BUTTON
95
10
170
43
Go
go
T
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

BUTTON
180
10
255
43
Step
go
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

CHOOSER
10
130
230
175
VALUE-LAYOUT
VALUE-LAYOUT
"mixed" "clustered"
0

SLIDER
10
180
230
213
VALUE-MATCH-PROB
VALUE-MATCH-PROB
0
1
0.5
0.05
1
NIL
HORIZONTAL

SWITCH
10
330
160
363
SHOW-LABELS
SHOW-LABELS
1
1
-1000

MONITOR
10
375
110
420
Mean Fit
mean-fit
3
1
11

MONITOR
115
375
230
420
Sponsor degree
sponsor-degree
0
1
11

MONITOR
10
425
230
470
Neighbor value similarity
neighbor-value-similarity
3
1
11

SLIDER
790
10
1010
43
CONSISTENCY-RATE
CONSISTENCY-RATE
0.5
1
0.9
0.05
1
NIL
HORIZONTAL

MONITOR
790
200
895
245
Phase
phase
0
1
11

MONITOR
900
200
1010
245
Stated policy
[stated-policy] of the-sponsor
0
1
11

MONITOR
790
250
1010
295
Mean Track Record
mean-track-record
3
1
11

PLOT
342
455
779
620
Fit Distribution
Matching features (of 15)
Stakeholders
0.0
16.0
0.0
10.0
true
false
"" ""
PENS
"fit" 1.0 1 -13345367 true "" "histogram [round (fit * NUM-FEATURES)] of stakeholders"

PLOT
790
305
1150
500
Mean Track Record
Tick
Track Record
0.0
400.0
0.0
1.0
true
false
"" ""
PENS
"track record" 1.0 0 -16777216 true "" "plot mean-track-record"

SLIDER
789
52
1009
85
EVALUATION-THRESHOLD
EVALUATION-THRESHOLD
0
1
0.3
0.01
1
NIL
HORIZONTAL

SLIDER
789
89
1009
122
EPSILON
EPSILON
0
1
0.5
0.05
1
NIL
HORIZONTAL

SLIDER
789
163
1009
196
LOSS-TO-GAIN-RATIO
LOSS-TO-GAIN-RATIO
1
5
2.0
0.1
1
NIL
HORIZONTAL

MONITOR
1020
200
1125
245
Uptake
uptake
3
1
11

MONITOR
1019
254
1129
299
Mean Trust Score
mean-trust-score
3
1
11

PLOT
791
509
1151
704
Trust and Uptake
Tick
Share
0.0
400.0
0.0
1.0
true
true
"" ""
PENS
"mean Trust Score" 1.0 0 -13345367 true "" "plot mean-trust-score"
"uptake" 1.0 0 -10899396 true "" "plot uptake"

CHOOSER
15
508
153
553
COLLAPSE-MODE
COLLAPSE-MODE
"erase" "reread"
0

SLIDER
14
555
212
588
REREADING-THRESHOLD
REREADING-THRESHOLD
0
0.30
0.15
0.01
1
NIL
HORIZONTAL

CHOOSER
17
67
173
112
EXPERIMENT-MODE
EXPERIMENT-MODE
"baseline" "H1-mimicry-only" "H1b-seed-standing" "H3-newcomer"
0

BUTTON
21
226
149
259
NIL
force-collapse-all
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

BUTTON
20
262
171
295
Force Collapse (H2a)
force-collapse-all
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

@#$#@#$#@
## WHAT IS IT?

**Permission to Change Course: How Stakeholders Judge Government Policy Reversals**
Shannon Left | Computational and Data Sciences | George Mason University | 2026

This agent-based model explores when stakeholders accept or reject a public agency's decision to revise nonbinding advisory guidance (Hood's 1983 *nodality* instrument). Because the agency has no legal mandate or financial incentives to force compliance, its guidance works only if people believe it.

Each stakeholder evaluates the agency by multiplying three factors: **Track Record** (whether the agency has kept its word recently), **Fit** (how closely the agency's values match the stakeholder's values), and **Peer Support** (how much respected neighbors trust the agency).

Adapted from the Selective Trust ABM (`selective-trust-abm`, tag v2).

## MODEL STATUS

Complete (verified across 50 automated checks in the `verify` suite). The model includes a Watts–Strogatz small-world network, 15-feature binary value vectors (producing 16 discrete Fit levels), direct vs. second-hand observation, standing-weighted peer influence, asymmetric trust updates, one-time memory reappraisal (`erase` and `reread`), a newcomer categorical prior, and all hypothesis experiment modes (`H1-mimicry-only`, `H1b-seed-standing`, `H2a`/`H2b` recovery sweeps, and `H3-newcomer`).

## HOW IT WORKS

**1. Build Phase (Ticks 1 to `REVERSAL-TICK` − 1, default Tick 99)**
Each tick, the sponsor takes an action matching its initial `stated-policy` (`1`) with probability `CONSISTENCY-RATE` (default `0.90`). Direct neighbors of the agency always observe its moves, while all other stakeholders observe moves with probability `SECONDHAND-OBS-PROB` (default `1.00`). Stakeholders log what they see into a rolling memory (`observed-record`) of up to `RECORD-WINDOW` (20) actions, while **Trust Score** (`trust-score`) stays frozen at `INITIAL-TRUST-SCORE` (`0.50`).

**2. The Reversal (`REVERSAL-TICK`, default Tick 100)**
The sponsor flips `stated-policy` from `1` to `0` and logs an unscored marker (`last-action = -1`) that stakeholders ignore, so changing course is not penalized by itself. The simulation switches from `"build"` to `"evaluate"`. In `H3-newcomer` mode only, everyone's `observed-record` is wiped blank so the incoming leadership starts with no track record.

**3. Evaluation Phase (`EVALUATION-WINDOW`, default 500 ticks, stopping at Tick 600)**
Every tick, each stakeholder updates its memory and calculates a multiplicative evaluation score:

    evaluation = Track Record * Fit * [EPSILON + (1 - EPSILON) * Peer Support]

**Peer Support** is the **Standing**-weighted average **Trust Score** of a stakeholder's linked neighbors (excluding the sponsor), while `EPSILON` (default `0.50`) anchors half of judgment in the stakeholder's own direct view.

If `evaluation` clears `EVALUATION-THRESHOLD` (`0.30`), **Trust Score** rises by `+TRUST-GAIN` (`+0.01`); otherwise, it drops twice as fast (`-0.02`, set by `LOSS-TO-GAIN-RATIO = 2.0`). Stakeholders accept the guidance (`accepted? = true`) whenever `trust-score >= ACCEPTANCE-THRESHOLD` (`0.60`).

If `evaluation` drops below `REREADING-THRESHOLD` (`0.15`) for the first time, the stakeholder undergoes a one-time **reappraisal**—either wiping its memory clean (`erase`) or reinterpreting past kept promises as insincere (`reread`, flipping prior `1`s to `-1`s). In `H3-newcomer` mode, `Fit^2` replaces `Track Record * Fit` until a stakeholder has observed 20 new actions (`RECORD-WINDOW`).

## HOW TO USE IT

Click **SETUP** to build the network. The yellow star is the sponsor at the network's most connected hub (+10 extra links). Stakeholder circles are sized by **Fit**, shaded blue by **Trust Score**, and turn green once they accept the policy (`accepted? = true`).

Click **GO** to run the simulation. On the **Mean Track Record** plot, perceived consistency settles around `CONSISTENCY-RATE` once memories fill and does not dip at `REVERSAL-TICK`. On the **Trust and Uptake** plot, adoption splits after the reversal—under default settings, roughly two-thirds of stakeholders accept (about 63–71%), led by larger (higher-Fit) circles, while low-Fit stakeholders stay near 0%.

To run a controlled shock experiment (`H2a`/`H2b`), click **FORCE-COLLAPSE-ALL** after the reversal (for example, at Tick 110) to slash everyone's **Trust Score** by 90% simultaneously and track recovery over the next 500 ticks (`RECOVERY-WINDOW`). To run the 50 automated checks across all 9 parts of the model, type `verify` in the Command Center.

## KEY PARAMETERS

**VALUE-MATCH-PROB** (default `0.50`): Expected stakeholder–sponsor value alignment (**Fit**, 0.0 to 1.0).

**VALUE-LAYOUT** (default `"mixed"`): `"mixed"` scatters values randomly (~0.50 neighbor similarity); `"clustered"` groups blocks of 10 neighbors (~0.80 alike).

**CONSISTENCY-RATE** (default `0.90`): Probability each sponsor action matches its active `stated-policy`.

**SECONDHAND-OBS-PROB** (default `1.00`): Probability non-neighbors observe a sponsor action.

**EPSILON** (default `0.50`): Direct-judgment weight (`1.0` = pure own judgment; `0.0` = pure peer reliance).

**EXPERIMENT-MODE** (default `"baseline"`): Switches between `"baseline"`, `"H1-mimicry-only"`, `"H1b-seed-standing"`, and `"H3-newcomer"`.

**COLLAPSE-MODE** (default `"reread"`): Sets post-reappraisal memory reaction (`"reread"` flips `1`s to `-1`s; `"erase"` clears memory).

## CREDITS AND REFERENCES

Axelrod, R. (1997). The dissemination of culture: A model with local convergence and global polarization. *Journal of Conflict Resolution*, 41(2), 203–226.

Cash, D. W., Clark, W. C., Alcock, F., Dickson, N. M., Eckley, N., & Jäger, J. (2002). *Salience, credibility, legitimacy and boundaries: Linking research, assessment and decision making* (Faculty Research Working Paper No. RWP02-046). Harvard University, John F. Kennedy School of Government.

Centola, D., & Macy, M. (2007). Complex contagions and the weakness of long ties. *American Journal of Sociology*, 113(3), 702–734.

Feltovich, N., Harbaugh, R., & To, T. (2002). Too cool for school? Signalling and countersignalling. *RAND Journal of Economics*, 33(4), 630–649.

Friedkin, N. E., & Johnsen, E. C. (1990). Social influence and opinions. *Journal of Mathematical Sociology*, 15(3–4), 193–206.

Granovetter, M. (1978). Threshold models of collective behavior. *American Journal of Sociology*, 83(6), 1420–1443.

Grimm, V., et al. (2005). Pattern-oriented modeling of agent-based complex systems: Lessons from ecology. *Science*, 310(5750), 987–991.

Grimm, V., et al. (2020). The ODD protocol for describing agent-based and other simulation models: A second update. *JASSS*, 23(2), 7.

Hood, C. (1983). *The tools of government*. Macmillan.

Ostrom, E. (1998). A behavioral approach to the rational choice theory of collective action. *American Political Science Review*, 92(1), 1–22.

Oswald, Y., Malleson, N., & Suchak, K. (2024). An agent-based model of the 2020 international policy diffusion in response to the COVID-19 pandemic with particle filter. *JASSS*, 27(2), Article 3.

Ridgeway, C. L. (2014). Why status matters for inequality. *American Sociological Review*, 79(1), 1–16.

Sabatier, P. A. (1988). An advocacy coalition framework of policy change and the role of policy-oriented learning therein. *Policy Sciences*, 21(2–3), 129–168.

Slovic, P. (1993). Perceived risk, trust, and democracy. *Risk Analysis*, 13(6), 675–682.

Watts, D. J., & Strogatz, S. H. (1998). Collective dynamics of 'small-world' networks. *Nature*, 393, 440–442.

Weick, K. E. (1993). The collapse of sensemaking in organizations: The Mann Gulch disaster. *Administrative Science Quarterly*, 38(4), 628–652.

Left, S. (2026). *Permission to change course: How stakeholders judge government policy reversals*. George Mason University[cite: 1, 2, 3].
@#$#@#$#@
default
true
0
Polygon -7500403 true true 150 5 40 250 150 205 260 250

airplane
true
0
Polygon -7500403 true true 150 0 135 15 120 60 120 105 15 165 15 195 120 180 135 240 105 270 120 285 150 270 180 285 210 270 165 240 180 180 285 195 285 165 180 105 180 60 165 15

arrow
true
0
Polygon -7500403 true true 150 0 0 150 105 150 105 293 195 293 195 150 300 150

box
false
0
Polygon -7500403 true true 150 285 285 225 285 75 150 135
Polygon -7500403 true true 150 135 15 75 150 15 285 75
Polygon -7500403 true true 15 75 15 225 150 285 150 135
Line -16777216 false 150 285 150 135
Line -16777216 false 150 135 15 75
Line -16777216 false 150 135 285 75

bug
true
0
Circle -7500403 true true 96 182 108
Circle -7500403 true true 110 127 80
Circle -7500403 true true 110 75 80
Line -7500403 true 150 100 80 30
Line -7500403 true 150 100 220 30

butterfly
true
0
Polygon -7500403 true true 150 165 209 199 225 225 225 255 195 270 165 255 150 240
Polygon -7500403 true true 150 165 89 198 75 225 75 255 105 270 135 255 150 240
Polygon -7500403 true true 139 148 100 105 55 90 25 90 10 105 10 135 25 180 40 195 85 194 139 163
Polygon -7500403 true true 162 150 200 105 245 90 275 90 290 105 290 135 275 180 260 195 215 195 162 165
Polygon -16777216 true false 150 255 135 225 120 150 135 120 150 105 165 120 180 150 165 225
Circle -16777216 true false 135 90 30
Line -16777216 false 150 105 195 60
Line -16777216 false 150 105 105 60

car
false
0
Polygon -7500403 true true 300 180 279 164 261 144 240 135 226 132 213 106 203 84 185 63 159 50 135 50 75 60 0 150 0 165 0 225 300 225 300 180
Circle -16777216 true false 180 180 90
Circle -16777216 true false 30 180 90
Polygon -16777216 true false 162 80 132 78 134 135 209 135 194 105 189 96 180 89
Circle -7500403 true true 47 195 58
Circle -7500403 true true 195 195 58

circle
false
0
Circle -7500403 true true 0 0 300

circle 2
false
0
Circle -7500403 true true 0 0 300
Circle -16777216 true false 30 30 240

cow
false
0
Polygon -7500403 true true 200 193 197 249 179 249 177 196 166 187 140 189 93 191 78 179 72 211 49 209 48 181 37 149 25 120 25 89 45 72 103 84 179 75 198 76 252 64 272 81 293 103 285 121 255 121 242 118 224 167
Polygon -7500403 true true 73 210 86 251 62 249 48 208
Polygon -7500403 true true 25 114 16 195 9 204 23 213 25 200 39 123

cylinder
false
0
Circle -7500403 true true 0 0 300

dot
false
0
Circle -7500403 true true 90 90 120

face happy
false
0
Circle -7500403 true true 8 8 285
Circle -16777216 true false 60 75 60
Circle -16777216 true false 180 75 60
Polygon -16777216 true false 150 255 90 239 62 213 47 191 67 179 90 203 109 218 150 225 192 218 210 203 227 181 251 194 236 217 212 240

face neutral
false
0
Circle -7500403 true true 8 7 285
Circle -16777216 true false 60 75 60
Circle -16777216 true false 180 75 60
Rectangle -16777216 true false 60 195 240 225

face sad
false
0
Circle -7500403 true true 8 8 285
Circle -16777216 true false 60 75 60
Circle -16777216 true false 180 75 60
Polygon -16777216 true false 150 168 90 184 62 210 47 232 67 244 90 220 109 205 150 198 192 205 210 220 227 242 251 229 236 206 212 183

fish
false
0
Polygon -1 true false 44 131 21 87 15 86 0 120 15 150 0 180 13 214 20 212 45 166
Polygon -1 true false 135 195 119 235 95 218 76 210 46 204 60 165
Polygon -1 true false 75 45 83 77 71 103 86 114 166 78 135 60
Polygon -7500403 true true 30 136 151 77 226 81 280 119 292 146 292 160 287 170 270 195 195 210 151 212 30 166
Circle -16777216 true false 215 106 30

flag
false
0
Rectangle -7500403 true true 60 15 75 300
Polygon -7500403 true true 90 150 270 90 90 30
Line -7500403 true 75 135 90 135
Line -7500403 true 75 45 90 45

flower
false
0
Polygon -10899396 true false 135 120 165 165 180 210 180 240 150 300 165 300 195 240 195 195 165 135
Circle -7500403 true true 85 132 38
Circle -7500403 true true 130 147 38
Circle -7500403 true true 192 85 38
Circle -7500403 true true 85 40 38
Circle -7500403 true true 177 40 38
Circle -7500403 true true 177 132 38
Circle -7500403 true true 70 85 38
Circle -7500403 true true 130 25 38
Circle -7500403 true true 96 51 108
Circle -16777216 true false 113 68 74
Polygon -10899396 true false 189 233 219 188 249 173 279 188 234 218
Polygon -10899396 true false 180 255 150 210 105 210 75 240 135 240

house
false
0
Rectangle -7500403 true true 45 120 255 285
Rectangle -16777216 true false 120 210 180 285
Polygon -7500403 true true 15 120 150 15 285 120
Line -16777216 false 30 120 270 120

leaf
false
0
Polygon -7500403 true true 150 210 135 195 120 210 60 210 30 195 60 180 60 165 15 135 30 120 15 105 40 104 45 90 60 90 90 105 105 120 120 120 105 60 120 60 135 30 150 15 165 30 180 60 195 60 180 120 195 120 210 105 240 90 255 90 263 104 285 105 270 120 285 135 240 165 240 180 270 195 240 210 180 210 165 195
Polygon -7500403 true true 135 195 135 240 120 255 105 255 105 285 135 285 165 240 165 195

line
true
0
Line -7500403 true 150 0 150 300

line half
true
0
Line -7500403 true 150 0 150 150

pentagon
false
0
Polygon -7500403 true true 150 15 15 120 60 285 240 285 285 120

person
false
0
Circle -7500403 true true 110 5 80
Polygon -7500403 true true 105 90 120 195 90 285 105 300 135 300 150 225 165 300 195 300 210 285 180 195 195 90
Rectangle -7500403 true true 127 79 172 94
Polygon -7500403 true true 195 90 240 150 225 180 165 105
Polygon -7500403 true true 105 90 60 150 75 180 135 105

plant
false
0
Rectangle -7500403 true true 135 90 165 300
Polygon -7500403 true true 135 255 90 210 45 195 75 255 135 285
Polygon -7500403 true true 165 255 210 210 255 195 225 255 165 285
Polygon -7500403 true true 135 180 90 135 45 120 75 180 135 210
Polygon -7500403 true true 165 180 165 210 225 180 255 120 210 135
Polygon -7500403 true true 135 105 90 60 45 45 75 105 135 135
Polygon -7500403 true true 165 105 165 135 225 105 255 45 210 60
Polygon -7500403 true true 135 90 120 45 150 15 180 45 165 90

sheep
false
15
Circle -1 true true 203 65 88
Circle -1 true true 70 65 162
Circle -1 true true 150 105 120
Polygon -7500403 true false 218 120 240 165 255 165 278 120
Circle -7500403 true false 214 72 67
Rectangle -1 true true 164 223 179 298
Polygon -1 true true 45 285 30 285 30 240 15 195 45 210
Circle -1 true true 3 83 150
Rectangle -1 true true 65 221 80 296
Polygon -1 true true 195 285 210 285 210 240 240 210 195 210
Polygon -7500403 true false 276 85 285 105 302 99 294 83
Polygon -7500403 true false 219 85 210 105 193 99 201 83

square
false
0
Rectangle -7500403 true true 30 30 270 270

square 2
false
0
Rectangle -7500403 true true 30 30 270 270
Rectangle -16777216 true false 60 60 240 240

star
false
0
Polygon -7500403 true true 151 1 185 108 298 108 207 175 242 282 151 216 59 282 94 175 3 108 116 108

target
false
0
Circle -7500403 true true 0 0 300
Circle -16777216 true false 30 30 240
Circle -7500403 true true 60 60 180
Circle -16777216 true false 90 90 120
Circle -7500403 true true 120 120 60

tree
false
0
Circle -7500403 true true 118 3 94
Rectangle -6459832 true false 120 195 180 300
Circle -7500403 true true 65 21 108
Circle -7500403 true true 116 41 127
Circle -7500403 true true 45 90 120
Circle -7500403 true true 104 74 152

triangle
false
0
Polygon -7500403 true true 150 30 15 255 285 255

triangle 2
false
0
Polygon -7500403 true true 150 30 15 255 285 255
Polygon -16777216 true false 151 99 225 223 75 224

truck
false
0
Rectangle -7500403 true true 4 45 195 187
Polygon -7500403 true true 296 193 296 150 259 134 244 104 208 104 207 194
Rectangle -1 true false 195 60 195 105
Polygon -16777216 true false 238 112 252 141 219 141 218 112
Circle -16777216 true false 234 174 42
Rectangle -7500403 true true 181 185 214 194
Circle -16777216 true false 144 174 42
Circle -16777216 true false 24 174 42
Circle -7500403 false true 24 174 42
Circle -7500403 false true 144 174 42
Circle -7500403 false true 234 174 42

turtle
true
0
Polygon -10899396 true false 215 204 240 233 246 254 228 266 215 252 193 210
Polygon -10899396 true false 195 90 225 75 245 75 260 89 269 108 261 124 240 105 225 105 210 105
Polygon -10899396 true false 105 90 75 75 55 75 40 89 31 108 39 124 60 105 75 105 90 105
Polygon -10899396 true false 132 85 134 64 107 51 108 17 150 2 192 18 192 52 169 65 172 87
Polygon -10899396 true false 85 204 60 233 54 254 72 266 85 252 107 210
Polygon -7500403 true true 119 75 179 75 209 101 224 135 220 225 175 261 128 261 81 224 74 135 88 99

wheel
false
0
Circle -7500403 true true 3 3 294
Circle -16777216 true false 30 30 240
Line -7500403 true 150 285 150 15
Line -7500403 true 15 150 285 150
Circle -7500403 true true 120 120 60
Line -7500403 true 216 40 79 269
Line -7500403 true 40 84 269 221
Line -7500403 true 40 216 269 79
Line -7500403 true 84 40 221 269

wolf
false
0
Polygon -16777216 true false 253 133 245 131 245 133
Polygon -7500403 true true 2 194 13 197 30 191 38 193 38 205 20 226 20 257 27 265 38 266 40 260 31 253 31 230 60 206 68 198 75 209 66 228 65 243 82 261 84 268 100 267 103 261 77 239 79 231 100 207 98 196 119 201 143 202 160 195 166 210 172 213 173 238 167 251 160 248 154 265 169 264 178 247 186 240 198 260 200 271 217 271 219 262 207 258 195 230 192 198 210 184 227 164 242 144 259 145 284 151 277 141 293 140 299 134 297 127 273 119 270 105
Polygon -7500403 true true -1 195 14 180 36 166 40 153 53 140 82 131 134 133 159 126 188 115 227 108 236 102 238 98 268 86 269 92 281 87 269 103 269 113

x
false
0
Polygon -7500403 true true 270 75 225 30 30 225 75 270
Polygon -7500403 true true 30 75 75 30 270 225 225 270
@#$#@#$#@
NetLogo 6.4.0
@#$#@#$#@
@#$#@#$#@
@#$#@#$#@
<experiments>
  <experiment name="calibration" repetitions="10" runMetricsEveryStep="true">
    <setup>setup-world</setup>
    <go>go</go>
    <exitCondition>ticks &gt;= REVERSAL-TICK + EVALUATION-WINDOW</exitCondition>
    <metric>uptake</metric>
    <metric>mean-trust-score</metric>
    <metric>mean-track-record</metric>
    <enumeratedValueSet variable="EVALUATION-WINDOW">
      <value value="500"/>
      <value value="1000"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="RECORD-WINDOW">
      <value value="20"/>
      <value value="30"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="H1_and_H1b" repetitions="30" runMetricsEveryStep="true">
    <setup>setup</setup>
    <go>go</go>
    <exitCondition>ticks &gt;= REVERSAL-TICK + EVALUATION-WINDOW</exitCondition>
    <metric>uptake</metric>
    <metric>moderate-fit-uptake</metric>
    <metric>low-fit-uptake</metric>
    <metric>acceptance-fit-slope</metric>
    <metric>mean-trust-score</metric>
    <enumeratedValueSet variable="EXPERIMENT-MODE">
      <value value="&quot;baseline&quot;"/>
      <value value="&quot;H1-mimicry-only&quot;"/>
      <value value="&quot;H1b-seed-standing&quot;"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="CONSISTENCY-RATE">
      <value value="0.5"/>
      <value value="0.7"/>
      <value value="0.9"/>
      <value value="1"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="VALUE-MATCH-PROB">
      <value value="0.3"/>
      <value value="0.5"/>
      <value value="0.7"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="H2a_collapse_recovery" repetitions="30" runMetricsEveryStep="true">
    <setup>setup
run-to (REVERSAL-TICK + 10)
force-collapse-all</setup>
    <go>go</go>
    <exitCondition>ticks &gt;= shock-tick + RECOVERY-WINDOW</exitCondition>
    <metric>mean-trust-score</metric>
    <metric>uptake</metric>
    <metric>share-never-rose-in-recovery</metric>
    <metric>mean-track-record</metric>
    <metric>acceptance-fit-slope</metric>
    <enumeratedValueSet variable="COLLAPSE-MODE">
      <value value="&quot;erase&quot;"/>
      <value value="&quot;reread&quot;"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="EPSILON">
      <value value="0"/>
      <value value="0.25"/>
      <value value="0.5"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="H2b_fit_cutoff" repetitions="30" runMetricsEveryStep="false">
    <setup>setup
run-to (REVERSAL-TICK + 10)
force-collapse-all</setup>
    <go>go</go>
    <exitCondition>ticks &gt;= shock-tick + RECOVERY-WINDOW</exitCondition>
    <metric>acceptance-fit-slope</metric>
    <metric>uptake</metric>
    <metric>moderate-fit-uptake</metric>
    <metric>low-fit-uptake</metric>
    <metric>share-never-rose-in-recovery</metric>
    <metric>map [s -&gt; (list [fit] of s [accepted?] of s)] sort stakeholders</metric>
    <enumeratedValueSet variable="COLLAPSE-MODE">
      <value value="&quot;reread&quot;"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="EVALUATION-THRESHOLD">
      <value value="0.2"/>
      <value value="0.3"/>
      <value value="0.4"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="LOSS-TO-GAIN-RATIO">
      <value value="1"/>
      <value value="2"/>
      <value value="3"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="EPSILON">
      <value value="0"/>
      <value value="0.25"/>
      <value value="0.5"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="H3_newcomer" repetitions="30" runMetricsEveryStep="true">
    <setup>setup</setup>
    <go>go</go>
    <exitCondition>ticks &gt;= REVERSAL-TICK + EVALUATION-WINDOW</exitCondition>
    <metric>acceptance-fit-slope</metric>
    <metric>uptake</metric>
    <metric>moderate-fit-uptake</metric>
    <metric>low-fit-uptake</metric>
    <metric>mean-trust-score</metric>
    <metric>neighbor-value-similarity</metric>
    <enumeratedValueSet variable="EXPERIMENT-MODE">
      <value value="&quot;baseline&quot;"/>
      <value value="&quot;H3-newcomer&quot;"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="CONSISTENCY-RATE">
      <value value="0.55"/>
      <value value="0.95"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="VALUE-LAYOUT">
      <value value="&quot;mixed&quot;"/>
      <value value="&quot;clustered&quot;"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="sensitivity_check" repetitions="30" runMetricsEveryStep="true">
    <setup>setup-world</setup>
    <go>go</go>
    <exitCondition>ticks &gt;= REVERSAL-TICK + EVALUATION-WINDOW</exitCondition>
    <metric>uptake</metric>
    <metric>mean-trust-score</metric>
    <metric>mean-track-record</metric>
    <metric>acceptance-fit-slope</metric>
    <metric>moderate-fit-uptake</metric>
    <metric>low-fit-uptake</metric>
    <enumeratedValueSet variable="EXPERIMENT-MODE">
      <value value="&quot;baseline&quot;"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="INITIAL-TRUST-SCORE">
      <value value="0.3"/>
      <value value="0.5"/>
      <value value="0.7"/>
    </enumeratedValueSet>
    <enumeratedValueSet variable="SECONDHAND-OBS-PROB">
      <value value="0.25"/>
      <value value="0.5"/>
      <value value="1"/>
    </enumeratedValueSet>
  </experiment>
  <experiment name="case_scenarios" repetitions="30" runMetricsEveryStep="false">
    <setup>init-constants
if CASE-ID = 1 [
  ; Case 1: Cholesterol 2015 (consistent established sponsor, mixed values)
  set EXPERIMENT-MODE "baseline"
  set CONSISTENCY-RATE 0.95
  set VALUE-MATCH-PROB 0.50
  set VALUE-LAYOUT "mixed"
]
if CASE-ID = 2 [
  ; Case 2: ACIP 2026 (newcomer, low value alignment, clustered network)
  set EXPERIMENT-MODE "H3-newcomer"
  set CONSISTENCY-RATE 0.90
  set VALUE-MATCH-PROB 0.30
  set VALUE-LAYOUT "clustered"
]
if CASE-ID = 3 [
  ; Case 3: CDC Testing 2020 (reread collapse mode, moderate consistency)
  set EXPERIMENT-MODE "baseline"
  set COLLAPSE-MODE "reread"
  set CONSISTENCY-RATE 0.70
  set VALUE-MATCH-PROB 0.50
  set VALUE-LAYOUT "mixed"
]
setup-world</setup>
    <go>go</go>
    <exitCondition>ticks &gt;= REVERSAL-TICK + EVALUATION-WINDOW</exitCondition>
    <metric>uptake</metric>
    <metric>mean-trust-score</metric>
    <metric>mean-track-record</metric>
    <metric>acceptance-fit-slope</metric>
    <metric>moderate-fit-uptake</metric>
    <metric>low-fit-uptake</metric>
    <metric>share-collapsed</metric>
    <metric>share-never-rose-in-recovery</metric>
    <enumeratedValueSet variable="CASE-ID">
      <value value="1"/>
      <value value="2"/>
      <value value="3"/>
    </enumeratedValueSet>
  </experiment>
</experiments>
@#$#@#$#@
@#$#@#$#@
default
0.0
-0.2 0 0.0 1.0
0.0 1 1.0 0.0
0.2 0 0.0 1.0
link direction
true
0
Line -7500403 true 150 150 90 180
Line -7500403 true 150 150 210 180
@#$#@#$#@
0
@#$#@#$#@
