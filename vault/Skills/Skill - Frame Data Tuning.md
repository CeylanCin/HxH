---
status: living
area: Skills
updated: 2026-11-11
source: .claude/skills/frame-data-tuning/SKILL.md
---
> [!info] Mirror of the project skill `frame-data-tuning` (the SKILL.md file is the source of truth; regenerate with `python tools/vault/mirror_skills.py`). Map of content: [[00_Index]].
> **When to use:** Read, compare and tune combat frame data (startup, active, recovery, hitstun, blockstun, advantage, cancel windows). Use when the owner says a move feels slow, unsafe, too strong, or when a combo drops or should not connect.

# Frame-data tuning

One frame = 1/60 s. Everything is in `src/shared/Nen/CombatMoves.luau`; global rules (buffer,
parry window, stamina, combo scaling, lag compensation) are in `Config.Combat`.

## Read the numbers
In a playtest (the Edit datamodel caches modules and returns stale numbers):
```bash
python tools/studio/push.py --play start
python tools/studio/push.py --dm Server --run "return game.ServerScriptService.Nen.NenStudioDebug:Invoke([[Combat]], [[Dump]], [[Light1]])"
python tools/studio/push.py --dm Server --run "return game.ServerScriptService.Nen.NenStudioDebug:Invoke([[Combat]], [[DumpAll]])"
```
`Dump` gives one move with every field and derived value; `DumpAll` the whole table (it goes into
`vault/Combat/FrameData.md`). In game (Studio or admin) the overlay (F3) prints the dump of the
last move you used, with the live frame meter, the last advantage and the buffer.

## The maths
- Total = Startup + Active + Recovery. First active frame = Startup + 1.
- On hit = HitStun - (Active - 1) - Recovery. On block = BlockStun - (Active - 1) - Recovery.
  (Hit on the first active frame; hit-stop freezes both sides, so it cancels out.)
- A cancel into move B at frame c **combos** when `c + B.Startup <= hitFrame + HitStun` (B is on
  its frame 1 at c, so its first active frame is c + B.Startup; the stun covers the frames after the hit).
  It is a **true blockstring** with BlockStun in place of HitStun.
- A move is **punishable on block** when `-(on block) >= fastest startup + 1` of the defender
  (Light1). Whiff punish: the whole Recovery is open.
- Reaction: about 13 to 15 frames for a trained human, plus the viewer's ping. A Startup under
  16 frames is a read, not a reaction. Heavies and grabs must stay reactable.

## Tuning rules of thumb
| Symptom | Turn this |
|---|---|
| String drops on hit | raise HitStun or open `Cancel.Hit.From` earlier |
| Mashing wins | more whiff Recovery, later `Cancel.Free.From`, higher stamina cost |
| Blocking is too safe | GuardDamage up, grab startup down (keep it reactable) |
| Parry too easy / too hard | `Config.Combat.Parry.WindowFrames` (and `RearmFrames` against mashing) |
| Dodge spam | stamina cost up, i-frame window shorter, recovery longer |
| Feels laggy on input | overlay "input>anim" (should be 0 ms), `Buffer.Frames`; never shorten Startup to hide latency |
| A Nen ability is too strong for other types | `Config.Hatsu.AffinityBySteps`, not the move |
| Hits feel weak | HitStop frames and `Weight` (shake, spark size), not Damage |

## After a change
1. Dump again and compare with `vault/Combat/FrameData.md`.
2. Run `FrameDataSuite` and `CancelSuite` (they recompute advantage and combo routes from the
   table, so an accidental infinite or a broken route fails).
3. Update FrameData.md, add a decision-log line with the reason, and put the change in the
   owner's feel checklist so they test exactly that.
