---
status: living
area: Combat
updated: 2026-11-10
---
# Netcode: prediction, buffering, lag compensation

Companion of [[CombatDesign]]. Map of content: [[00_Index]].

## The model in one paragraph
Roblox already lets each client own its character's physics, so movement is instant. Combat v2
extends that to **actions**: the local player's move starts on the press (animation, lunge, soft
lock), using the same shared rules (`CombatRules`, `CombatMoves`) the server uses. The server
receives the intent `{ Op, Seq, Dir? }`, validates it against its own state and clock, and is the
only one that decides hits, damage, stamina and state. Its public state attributes and combat
events then confirm or correct what the client showed.

## What is predicted, what is not
| Thing | Predicted on the own client? |
|---|---|
| Own move start (animation, trail, lunge, facing) | Yes, same frame as the press |
| Own cancels and buffered follow-ups | Yes (local contact test with the shared hitbox maths decides hit / whiff windows) |
| Own dodge travel | Yes (physics is client-owned) |
| Hits, damage, hit-stop, stuns, guard, stamina values | **No.** Shown when the server says so |
| Other fighters | Never. They are drawn from replicated state |

A prediction the server does not confirm within `PredictionConfirmSeconds` + ping is rolled back
(the animation and its effects stop). A server state that contradicts it (you were hit first)
overrides it at once. Every action carries the `Seq` of the press that started it
(`CombatActionSeq` attribute), so a confirmation is matched to the exact press.

## Input buffering and coyote time
- **Buffer (8 f):** a press that cannot start yet is kept for 8 frames, on the client (to predict)
  and on the server (to decide). It starts on the first legal frame. One press at a time; a newer
  one replaces it.
- **Coyote (3 f):** the server accepts a cancel up to 3 frames after its window closed, because
  the request left the client inside the window. Jitter does not drop combos.
- The server never trusts client timestamps: the buffer and the coyote are counted on
  `CombatClock` from the moment the request arrives.

## Lag compensation for hits
The attacker's request and position reach the server together (same latency), so the attacker's
side of the hit test is already consistent. What the attacker *saw* of the target, however, was
the server's view from one round trip (plus interpolation) earlier. So:

1. `PositionHistory` records every fighter's root position each server step (0.5 s kept).
2. When a **player's** move is active, each target is tested where it was at
   `now - min(attacker ping + 0.05 s, 0.20 s)`. NPC attackers use the present.
3. A contact found there must still pass the present-time sanity checks in
   `CombatService.ReportHit` (alive, within `MaxHitDistance`, not a duplicate).
4. Defence is judged at **server time**: a dodge i-frame, parry window or guard that is up now
   beats a rewound hit. Favour the shooter on position, the defender on state.

The cap (0.20 s) bounds how far "behind cover" a defender can be hit. Above it the attacker has to
lead targets; that is the price of high ping, paid by the high-ping player.

## Latency budget
`up` / `down` = one-way latencies, RTT = up + down. Interpolation is about 50 ms.

| Moment | Delay after the press |
|---|---|
| Attacker sees own animation | 0 (same frame) |
| Server starts the move | attacker `up` |
| Defender sees the move start | attacker `up` + defender `down` + interp |
| Server detects the hit | attacker `up` + Startup |
| Attacker sees the hit confirm (spark, hit-stop) | Startup + attacker RTT |
| Defender's parry press reaches the server | when pressed + defender `up` |

Consequences, stated honestly:
- **Reacting** to a move means: (its Startup) - (your view delay) - (your `up`) must exceed human
  reaction (about 220 ms) minus the parry window (133 ms). Heavy (367 ms) stays reactable up to
  roughly 150 ms RTT on both sides; Grab (233 ms) up to about 60 ms, beyond that it is a read.
  Lights are never reactions, at any ping: parrying them is a read. This is by design.
- **Hit confirms** into Heavy from Light4: the confirm arrives RTT after the hit; the cancel
  window is 16 f (267 ms) plus 5 f of hit-stop, so the route works up to about 200 ms RTT.
- Predicted strings feel identical at any ping; only the confirm effects arrive later.
- No defensive latency grace is given (v1 decision m-5 kept): backdating a parry would mean
  un-hitting a player. Revisit only if playtests at real ping say parry is unusable.

## What the server refuses to believe
Positions outside the speed envelope (`MovementGuard`), sequence numbers that go backwards, more
than the rate limit, any field that is not the expected type or is NaN / infinite, and anything
that claims a result. See [[CombatDesign]] section 12.
