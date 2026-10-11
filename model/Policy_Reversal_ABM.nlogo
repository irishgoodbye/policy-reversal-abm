; =============================================================
; POLICY REVERSAL ABM
; Permission to Change Course: How Stakeholders Judge Government Policy Reversals
; Shannon Left | George Mason University | 2026
;
; Adapted from the Selective Trust ABM (selective-trust-abm, tag v2).
; Build stages of docs/model-adaptation-plan.md completed so far:
;   1. old signaling/prestige mechanisms removed
;   2. one sponsor + stakeholders, 15-feature value vectors, Fit,
;      small-world network with the sponsor at the hub
;   3. sponsor actions, policy reversal, Track Record, run phases
;   4. evaluation (Track Record x Fit x floored Peer Support), Trust Score,
;      acceptance
; Stages 5-8 (collapse, newcomer prior, experiments) are added in later
; commits.
; =============================================================

globals [
  NUM-FEATURES        ; length of every value vector: 15 binary features -> 16 Fit levels
  the-sponsor         ; the single sponsor agent (agency or administration running the program)
  phase               ; "build" before the reversal, "evaluate" after it
]

breed [sponsors sponsor]
breed [stakeholders stakeholder]

turtles-own [
  value-vector        ; NUM-FEATURES binary values (Axelrod 1997)
]

sponsors-own [
  stated-policy       ; the policy the sponsor currently says it follows (0 or 1)
  last-action         ; 1 if the latest action matched stated-policy, 0 if not
  newcomer?           ; stage 6: true if the sponsor took over with no record
]

stakeholders-own [
  fit                    ; share of value features matching the sponsor's (0 to 1, 16 levels)
  trust-score            ; trust in the sponsor, 0 to 1
  peer-support           ; standing-weighted mean trust-score of stakeholder neighbors
  evaluation             ; latest Track Record x Fit x floored Peer Support
  next-trust             ; trust-score after this tick's update (applied synchronously)
  observed-record        ; sponsor actions this stakeholder has seen, newest last (1 = matched, 0 = not)
  standing               ; how much this stakeholder's view counts for its neighbors (decision D1)
  accepted?              ; true while trust-score is at or above ACCEPT-THRESHOLD
  ticks-since-collapse   ; stage 5: -1 if never collapsed, else counts up
  rose-during-recovery?  ; stage 5: did trust-score ever rise after a collapse?
]

; =============================================================
; SETUP
; =============================================================

to setup
  clear-all
  set NUM-FEATURES 15

  ; one extra node becomes the sponsor once the network exists
  create-stakeholders (NUM-STAKEHOLDERS + 1) [
    setxy random-xcor random-ycor
  ]

  setup-network
  place-sponsor
  assign-values
  ask stakeholders [ init-stakeholder ]
  ask the-sponsor [
    set stated-policy 1
    set last-action -1          ; no action yet
    set newcomer? false
  ]
  set phase "build"

  repeat 30 [ layout-spring turtles links 0.5 10 1.0 ]
  ask turtles [ update-appearance ]
  reset-ticks
end

; -------------------------------------------------------------
; Watts-Strogatz small-world network (Watts & Strogatz 1998)
; Ring lattice: each node links to its K / 2 nearest nodes on each
; side (degree K), then each link is rewired with probability
; REWIRE-PROB. The new link is created BEFORE the old one dies:
; a dying link stops running code, so the reverse order (as in
; selective-trust v2) deleted links instead of rewiring them.
; -------------------------------------------------------------

to setup-network
  let k 6
  let rewire-prob 0.1
  let node-list sort turtles
  let n length node-list

  foreach range n [ i ->
    ask item i node-list [
      foreach range (k / 2) [ j ->
        let buddy item ((i + j + 1) mod n) node-list
        if not link-neighbor? buddy [ create-link-with buddy ]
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

; -------------------------------------------------------------
; The sponsor sits at the most connected node (proposal section III).
; Watts-Strogatz degrees are nearly equal, so the sponsor also gets
; SPONSOR-EXTRA-LINKS random links to make it a real hub (decision D5).
; -------------------------------------------------------------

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

; -------------------------------------------------------------
; Value vectors and Fit
; The sponsor's vector is random. Each stakeholder feature matches the
; sponsor's with probability VALUE-MATCH-PROB, so expected Fit equals
; VALUE-MATCH-PROB in both layouts; only the spatial arrangement differs.
;   mixed:     every stakeholder drawn independently
;   clustered: consecutive blocks of CLUSTER-SIZE stakeholders around the
;              ring share a base vector; each feature is redrawn with
;              probability CLUSTER-NOISE (decision D8)
; -------------------------------------------------------------

to assign-values
  ask the-sponsor [ set value-vector n-values NUM-FEATURES [ random 2 ] ]
  let s-vec [value-vector] of the-sponsor

  ifelse VALUE-LAYOUT = "mixed" [
    ask stakeholders [ set value-vector draw-vector s-vec ]
  ] [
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

; share of matching value features between two agents
to-report compute-fit [a b]
  let va [value-vector] of a
  let vb [value-vector] of b
  report (length filter [ i -> item i va = item i vb ] (range NUM-FEATURES)) / NUM-FEATURES
end

to init-stakeholder
  set trust-score INITIAL-TRUST
  set observed-record []
  ; Standing is a fixed attribute, independent of trust and network
  ; position, so the effect of high-Standing neighbors (H1) can be
  ; isolated (decision D1).
  set standing random-float 1
  set peer-support 0
  set evaluation 0
  set next-trust trust-score
  set accepted? (trust-score >= ACCEPT-THRESHOLD)
  set ticks-since-collapse -1
  set rose-during-recovery? false
end

; =============================================================
; MAIN LOOP
; Phases (proposal section III):
;   build    ticks 1 .. REVERSAL-TICK - 1: the sponsor holds its policy and
;            stakeholders build a Track Record
;   evaluate the sponsor reverses at REVERSAL-TICK; stakeholders then
;            judge it for EVAL-WINDOW ticks
; Trust Score updates only in the evaluate phase (decision D4): the
; reversal is what opens judgment. Stage 5 adds the collapse check and
; the recovery phase.
; =============================================================

to go
  if ticks >= REVERSAL-TICK + EVAL-WINDOW [ stop ]
  tick

  ifelse ticks = REVERSAL-TICK [
    reverse-policy
  ] [
    ask the-sponsor [ act ]
    ask stakeholders [ observe-sponsor ]
  ]

  if phase = "evaluate" [ evaluate-sponsor ]

  ask turtles [ update-appearance ]
end

; The sponsor's action matches its stated policy with probability
; CONSISTENCY-RATE.
to act
  set last-action ifelse-value (random-float 1 < CONSISTENCY-RATE) [1] [0]
end

; The reversal resets the stated policy. It is not an action and is not
; recorded, so it never counts against the record (decision D6). Later
; actions are scored against the new policy.
to reverse-policy
  ask the-sponsor [
    set stated-policy 1 - stated-policy
    set last-action -1
  ]
  set phase "evaluate"
end

; Each stakeholder sees each action with probability
; OBSERVATION-PROBABILITY (decision D3). The default of 1.0 gives every
; stakeholder the same record, so differences in verdicts come only from
; Fit and Peer Support; values below 1 are a robustness check. The record keeps the RECORD-WINDOW most recent actions.
to observe-sponsor
  if random-float 1 < OBSERVATION-PROBABILITY [
    set observed-record lput ([last-action] of the-sponsor) observed-record
    if length observed-record > RECORD-WINDOW [
      set observed-record but-first observed-record
    ]
  ]
end

; Track Record: share of observed actions that matched the stated policy.
; 0 for an empty record (a newcomer's prior replaces it in stage 6).
to-report track-record
  report ifelse-value (empty? observed-record) [0] [mean observed-record]
end

; =============================================================
; EVALUATION (proposal section III)
;   Peer Support = standing-weighted mean trust-score of stakeholder
;                  neighbors (the sponsor is excluded)
;   evaluation   = Track Record x Fit x (PEER-FLOOR + (1 - PEER-FLOOR) x Peer Support)
; PEER-FLOOR is the proposal's epsilon: the weight a stakeholder puts on
; its own direct judgment, so it can still recover when its neighbors
; have lost trust.
; If the evaluation clears EVAL-THRESHOLD, trust-score rises by
; TRUST-GAIN; otherwise it falls by TRUST-GAIN x LOSS-GAIN-RATIO.
; All stakeholders evaluate against the same snapshot of their
; neighbors' trust, then update together, so the order in which agents
; are asked does not matter.
; =============================================================

to evaluate-sponsor
  ask stakeholders [
    set peer-support compute-peer-support
    set evaluation track-record * fit * (PEER-FLOOR + (1 - PEER-FLOOR) * peer-support)
    set next-trust ifelse-value (evaluation >= EVAL-THRESHOLD)
      [ trust-score + TRUST-GAIN ]
      [ trust-score - TRUST-GAIN * LOSS-GAIN-RATIO ]
  ]
  ask stakeholders [
    set trust-score max (list 0 (min (list 1 next-trust)))
    set accepted? (trust-score >= ACCEPT-THRESHOLD)
  ]
end

to-report compute-peer-support
  let peers link-neighbors with [ breed = stakeholders ]
  if not any? peers [ report 0 ]
  let total-standing sum [standing] of peers
  if total-standing = 0 [ report 0 ]
  report (sum [standing * trust-score] of peers) / total-standing
end

; =============================================================
; APPEARANCE
; Sponsor: yellow star. Stakeholders: green once they accept the policy,
; otherwise a shade of blue by trust-score (darker = less trust).
; Size shows Fit.
; =============================================================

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

; =============================================================
; REPORTERS
; =============================================================

to-report uptake
  report (count stakeholders with [accepted?]) / (count stakeholders)
end

to-report mean-trust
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

; Mean value similarity between each stakeholder and its stakeholder
; neighbors. Should be clearly higher under "clustered" than "mixed".
to-report neighbor-value-similarity
  report mean [ ifelse-value (any? link-neighbors with [breed = stakeholders])
    [ mean [compute-fit self myself] of link-neighbors with [breed = stakeholders] ]
    [ 0 ] ] of stakeholders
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

SLIDER
10
55
230
88
NUM-STAKEHOLDERS
NUM-STAKEHOLDERS
50
1000
500.0
10
1
NIL
HORIZONTAL

SLIDER
10
92
230
125
SPONSOR-EXTRA-LINKS
SPONSOR-EXTRA-LINKS
0
50
10.0
1
1
NIL
HORIZONTAL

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

SLIDER
10
217
230
250
CLUSTER-SIZE
CLUSTER-SIZE
2
50
10.0
1
1
NIL
HORIZONTAL

SLIDER
10
254
230
287
CLUSTER-NOISE
CLUSTER-NOISE
0
1
0.1
0.05
1
NIL
HORIZONTAL

SLIDER
10
292
230
325
INITIAL-TRUST
INITIAL-TRUST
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
0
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

SLIDER
790
47
1010
80
OBSERVATION-PROBABILITY
OBSERVATION-PROBABILITY
0.1
1
1.0
0.05
1
NIL
HORIZONTAL

SLIDER
790
84
1010
117
RECORD-WINDOW
RECORD-WINDOW
5
50
10.0
1
1
actions
HORIZONTAL

SLIDER
790
121
1010
154
REVERSAL-TICK
REVERSAL-TICK
10
1000
200.0
10
1
NIL
HORIZONTAL

SLIDER
790
158
1010
191
EVAL-WINDOW
EVAL-WINDOW
10
1000
200.0
10
1
ticks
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
1020
10
1240
43
EVAL-THRESHOLD
EVAL-THRESHOLD
0
1
0.3
0.01
1
NIL
HORIZONTAL

SLIDER
1020
47
1240
80
PEER-FLOOR
PEER-FLOOR
0
1
0.5
0.05
1
NIL
HORIZONTAL

SLIDER
1020
84
1240
117
TRUST-GAIN
TRUST-GAIN
0.001
0.1
0.01
0.001
1
NIL
HORIZONTAL

SLIDER
1020
121
1240
154
LOSS-GAIN-RATIO
LOSS-GAIN-RATIO
1
5
2.0
0.1
1
NIL
HORIZONTAL

SLIDER
1020
158
1240
191
ACCEPT-THRESHOLD
ACCEPT-THRESHOLD
0
1
0.6
0.05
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
1130
200
1240
245
Mean trust
mean-trust
3
1
11

PLOT
1160
305
1520
500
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
"mean trust" 1.0 0 -13345367 true "" "plot mean-trust"
"uptake" 1.0 0 -10899396 true "" "plot uptake"

@#$#@#$#@
## WHAT IS IT?

Permission to Change Course: How Stakeholders Judge Government Policy Reversals
Shannon Left | Computational and Data Sciences | George Mason University | 2026

When does a stakeholder give a government sponsor permission to change course? Each stakeholder judges the sponsor by its Track Record, by Fit (how closely the sponsor's values match its own), and by Peer Support (how much its network neighbors trust the sponsor). See docs/proposal.md.

Adapted from the Selective Trust ABM (selective-trust-abm, tag v2).

## BUILD STATUS

Stages 1-4 of docs/model-adaptation-plan.md are in place: one sponsor and NUM-STAKEHOLDERS stakeholders on a small-world network, 15-feature value vectors and Fit, the sponsor's actions and policy reversal, each stakeholder's Track Record, and the evaluation that moves Trust Score and acceptance. Collapse and rereading, the newcomer prior and the experiments come in later stages.

## HOW IT WORKS

Each tick the sponsor acts. The action matches its stated policy with probability CONSISTENCY-RATE. Each stakeholder sees the action with probability OBSERVATION-PROBABILITY and keeps the RECORD-WINDOW most recent actions it has seen. Track Record is the share of those that matched.

At REVERSAL-TICK the sponsor reverses its policy. The reversal itself is not recorded. From then on, each tick every stakeholder evaluates the sponsor:

evaluation = Track Record x Fit x (PEER-FLOOR + (1 - PEER-FLOOR) x Peer Support)

Peer Support is the standing-weighted mean Trust Score of the stakeholder's neighbors, not counting the sponsor. If the evaluation clears EVAL-THRESHOLD, Trust Score rises by TRUST-GAIN; otherwise it falls by TRUST-GAIN x LOSS-GAIN-RATIO. A stakeholder accepts the policy while its Trust Score is at or above ACCEPT-THRESHOLD. The run stops EVAL-WINDOW ticks after the reversal.

## HOW TO USE IT

Press SETUP. The yellow star is the sponsor, at the most connected node. Stakeholder circles are sized by Fit, shaded blue by Trust Score, and turn green once they accept the policy.

- VALUE-MATCH-PROB sets the expected Fit.
- VALUE-LAYOUT "clustered" groups similar values on the network; "mixed" scatters them. Compare the "Neighbor value similarity" monitor between the two.
- Press GO and watch the Mean Track Record plot. Once records fill, it hovers around CONSISTENCY-RATE, with visible swings because every stakeholder watches the same sponsor. The reversal at REVERSAL-TICK should NOT dent it: a reversal is not counted as inconsistency.
- After the reversal, watch the Trust and Uptake plot. With the defaults, roughly half the stakeholders end up accepting, mostly the larger (higher-Fit) circles.

## CREDITS AND REFERENCES

Axelrod, R. (1997). The dissemination of culture. Journal of Conflict Resolution, 41(2), 203-226.
Watts, D. J., & Strogatz, S. H. (1998). Collective dynamics of small-world networks. Nature, 393, 440-442.
Left, S. (2026). Permission to deviate: How audiences grant and withdraw prestige through selective trust. Unpublished manuscript, George Mason University.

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
