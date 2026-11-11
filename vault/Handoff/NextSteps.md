---
status: living
area: Handoff
updated: 2026-11-11
---
# Next steps (handoff)

Rewritten after every milestone. If a session is cut off, start here. Map: [[00_Index]].

## Where we are
- **Brief:** the owner's 2026-11-10 brief (vault, then combat v2, then Nen on top). [[DecisionLog]] D-001.
- **Phase 0 (vault): done** and committed on `main`.
- **Phase 1 (combat v2): in progress on the branch `combat-v2`.** `main` still holds the working
  v1 game. The branch is merged into `main` only when the suites are green and the client plays.
- **Phase 2 (Nen on v2): not started.**

## Branch `combat-v2`: exact state
| Piece | State |
|---|---|
| Design: [[CombatDesign]], [[Netcode]] | Written |
| Shared: `CombatMoves`, `FrameData`, `CombatRules`, `HitGeometry`, `CombatMotion`, new `Config.Combat` | Implemented, **Untested** |
| Server: `CombatClock`, `CombatState` (rewritten), `ActionService` (replaces `MeleeService`), `HitResolver`, `PositionHistory`, `StaminaService`, `TestRunner`, `GuardService` on the clock, `NenServer` / `NenEntities` / `Net` wiring | Implemented, **Untested** (never run in Studio yet) |
| Suites: `Harness`, `FrameDataSuite`, `StringSuite`, `CancelSuite` | Written, **never run** |
| Suites still to write: `DefenceSuite`, `HitDetectionSuite`, `HardeningSuite`, `tests/Manifest.luau` | Planned |
| Client (`CombatInput`, `CombatAnimator`, `CombatAnimations`, `CombatFx`, HUD stamina) | **Not adapted yet: still reads the v1 Config keys, so the branch does not run as a game yet** |
| `MovementGuard`, training room dummy modes, overlay, panel, `/framedata` | Planned |
| New animation slots `DodgeF`, `DodgeB`, `Grab` (poses) | Planned (moves name them; nothing plays for them yet) |

**The Studio place still holds combat v1** (untouched, equal to `main` at commit `3405eb1` for the
three script roots). Nothing of v2 has been pushed to Studio.

## Next, in order
1. Write the missing suites and the manifest; push server + shared + tests to Studio
   (skill `studio-sync`); run the suites on the manual clock; fix until green.
2. Adapt the client: `CombatPredictor` (shared rules), new `CombatInput` ops (`Light`, `Heavy`,
   `Grab`, `Dodge`, `Block` + `Seq`), `CombatAnimations` durations from frames, `CombatAnimator`
   states (Dodging, Staggered, stun length from `CombatStateFrames`), `CombatFx` from
   `CombatEvent`, stamina bar from the `NenStamina` attribute, `CombatMotion` for lunges and dodges.
3. Play it through MCP input, fix, merge `combat-v2` into `main`, commit.
4. `MovementGuard`, training room, overlay, dump command, new poses; suites; commit.
5. Feel checklist for the owner; migrate and run NenRegression, RenOutputSuite, AuraPresenceSuite.

## Needs the owner
- **Rojo (optional but recommended):** not installed. The Studio assistant refuses localhost HTTP,
  so the agent pastes every script through MCP (slow). With Rojo + its plugin syncing is automatic.
  You can also sync yourself: `python tools/studio/serve.py`, then paste the loader from the top
  of `tools/studio/sync.luau` into Studio's command bar.
- **Revoke the old Open Cloud key** pasted in chat on 2026-10-25 (P4), if not done yet.
- Carried over, still open: Ren look V4 review, Ren output tuning (0d), texture upload (Q7).
  Details in [[ProjectStatusArchive]] section 6. The aura looks are not touched by this brief.

## Known bugs and limits
- v1 list: [[ProjectStatusArchive]] section 4. v2 is meant to remove C2 (no real buffer), C3 (no
  lag compensation), A2 / G1 (attacker of a hit not replicated), W2 (weave at ping), C5 / C6
  (flaky timer-based suites).
- v1 suite counts (last run 2026-10-28, on v1 code): NenRegression 10/10, Suite 34/34,
  BlockSuite 28/28, M2Suite 35/35, WeaveSuite 40/40, RenOutput Main 30/30 / Matrix 16/16 /
  Pressure 6/6, AuraPresence Npc 17/17 / Player 7/7. **None re-run on v2.**
