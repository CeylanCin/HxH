---
status: living
area: Index
updated: 2026-11-10
---
# HxH: map of content

The single source of truth for project knowledge. Code lives in `src/`, this vault explains it.
**New session? Read [[NextSteps]] first, then the note for the area you touch.**

## Handoff (start here)
- [[NextSteps]]: current phase, what is done, what is next, known bugs, things only the owner can supply.
- [[ProjectStatusArchive]]: the full task-by-task report up to 2026-10-31 (frozen).

## Game Design
- [[GameOverview]]: what the game is, the pillars, the controls.
- [[Roadmap]]: the phase order and where we are.

## Architecture
- [[ArchitectureOverview]]: module map, data flow, rules that never bend.
- [[TechnicalDecisions]]: rules, data structures and Nen mechanics agreed up to 2026-10-31.
- [[AuditReport]]: the independent audit of the Nen foundation.

## Combat
- [[CombatDesign]]: the current design (combat v2): tools, frame data, netcode, feel targets.
- [[FrameData]]: the generated frame-data table (dump of `Config.Combat.Moves`).
- [[Netcode]]: prediction, buffering, lag compensation and the latency budget.
- [[CombatDesignV1]]: the first design (M1, M2, block, weave). Superseded.

## Nen
- [[NenSystem]]: techniques, aura model and Hatsu framework as built on combat v2.
- [[NenTrainingDesign]]: training, mastery sources, aura capacity (training itself is parked).

## VFX and Animation
- [[AnimationGuide]]: how combat animations are made and checked. Read before touching one.
- [[AnimationSlots]]: every slot, its timing source and pose values.
- [[AuraVfxDesign]]: the aura style guide and pipeline (aura looks are reworked separately).

## Decisions
- [[DecisionLog]]: every non-trivial choice since 2026-11-10, with reasoning and alternatives.
- Older decisions: [[TechnicalDecisions]] section 8 (design change log) and [[CombatDesignV1]] section m.

## Tests
- [[TestSuites]]: every suite, what it covers, how to run it, the last counts.

## Skills (how we repeat things)
Each has an executable version in `.claude/skills/<name>/SKILL.md`.
- [[Skill - Studio Sync]]
- [[Skill - Run Test Suites]]
- [[Skill - Luau and Rojo Conventions]]
- [[Skill - Animation Export Pipeline]]
- [[Skill - Combat Move Authoring]]
- [[Skill - Frame Data Tuning]]

## Conventions for this vault
- Every note has frontmatter: `status` (living, reference, superseded, archive), `area`, `updated`.
- Status words for features: **Implemented**, **Tested-pass**, **Tested-fail**, **Untested**, **Planned**. Code existing is not a test.
- A choice that someone could reasonably have made differently goes in [[DecisionLog]].
- [[NextSteps]] is rewritten after every milestone, so a cut-off session loses nothing.
