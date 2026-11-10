---
status: living
area: Handoff
updated: 2026-11-10
---
# Next steps (handoff)

Rewritten after every milestone. If a session is cut off, start here. Map: [[00_Index]].

## Where we are
- **Brief:** the owner's 2026-11-10 brief (vault, then combat v2, then Nen on top). [[DecisionLog]] D-001.
- **Phase 0 (vault): done.** Vault created, eight docs migrated, six skills, CLAUDE.md rewritten.
- **Phase 1 (combat v2): starting.** Design note first ([[CombatDesign]]), then slice A.
- **Phase 2 (Nen on v2): not started.**

## Done in this brief
| Milestone | State | Commit |
|---|---|---|
| Checkpoint of the pending aura / animation work | Committed | `3405eb1` |
| Phase 0: vault, skills, sync tooling | Done | (this commit) |

## State of the game right now
- The Studio place MYGAMEE matched `src/` byte for byte at the start of this brief
  (49 scripts, digest `736626401`). Combat v1 is still what runs.
- v1 suite counts (last run 2026-10-28, not re-run today): NenRegression 10/10, Suite 34/34,
  BlockSuite 28/28, M2Suite 35/35, WeaveSuite 40/40, RenOutput Main 30/30 / Matrix 16/16 /
  Pressure 6/6, AuraPresence Npc 17/17 / Player 7/7.

## Next
1. Write [[CombatDesign]] (design, frame data, feel targets, netcode budget).
2. Slice A: move data + shared rules, server runner on the manual clock, Light string, block,
   parry, dodge, client prediction; suites; commit.
3. Slice B: heavy + feint, grab, stamina, combo scaling, lag compensation, hardening; commit.
4. Slice C: juice, training room, overlay, frame-data dump; commit; feel checklist.

## Needs the owner
- **Open the vault:** in Obsidian, "Open folder as vault" and pick `HxH/vault`. Start at `00_Index`.
- **Rojo (optional but recommended):** it is not installed. With Rojo + its Studio plugin, syncing
  is automatic. Until then the agent pastes scripts through MCP; you can sync yourself with
  `python tools/studio/serve.py` and the loader at the top of `tools/studio/sync.luau`.
- **Revoke the old Open Cloud key** that was pasted in chat on 2026-10-25 (P4), if not done yet.
- Carried over, still open: Ren look V4 review, Ren output tuning (0d), texture upload (Q7).
  Details in [[ProjectStatusArchive]] section 6. The aura looks are not touched by this brief.

## Known bugs and limits (carried over; combat ones will be re-evaluated in v2)
See [[ProjectStatusArchive]] section 4. The ones v2 is meant to remove: C2 (no real buffer),
C3 (no lag compensation), A2 / G1 (attacker of a hit not replicated), W2 (weave at ping),
C5 / C6 (flaky timer-based suites).
