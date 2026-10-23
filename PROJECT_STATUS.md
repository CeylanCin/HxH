# HxH Nen Game: Project Status

The living project report, updated after every implementation task. Design rules and the reasoning behind them live in `TECHNICAL_DECISIONS.md`. The independent audit of the Nen foundation is in `AUDIT_REPORT.md`.

- Roblox place: **Hxh proto** (placeId 112377685848522)
- Repository: **https://github.com/CeylanCin/HxH** (private, branch `main`)
- Last updated: **2026-10-23**, after *Stabilization (H1, M1, L4) + combat design proposal*. Earlier the same day: the technique UI rework, the audit, the GitHub setup, and the core technique lifecycle (Ten, Zetsu, Ren).
- **Roadmap change (owner-approved 2026-10-23):** combat now comes **before** the Hatsu framework, because the Nen techniques need combat to be tested. See `TECHNICAL_DECISIONS.md` §9.
- **Current milestone:** the stabilization pass is done (H1, M1, L4 fixed and tested). Combat is designed in **`COMBAT_DESIGN.md`** and **waits for the owner's approval**. No combat code exists yet.
- **Next recommended task:** answer the decisions in `COMBAT_DESIGN.md` §m, then **combat phase 1** (M1 combo, HitStun, test dummies).

**Status vocabulary:** **Implemented** · **Tested-pass** · **Tested-fail** · **Untested** · **Planned**.

> **Studio notes**
> - Studio changes live in the open place until it is saved or published. Save the place (File → Save / Publish).
> - **Studio API access is ON.** Playtests read and write the real `NenProfiles` DataStore. Your key `player_135157861` holds **test data**: NEN_AWAKENED, Ten ≈15.2%, Zetsu ≈14.4%, Ren ≈5.9%.
>   - At the start of this task it was Ten 14.73, Zetsu 14.36, Ren 5.47 (your own play since the last task).
>   - This task's real key presses after respawning ran Ten and Ren for about 23 s in total, which banked about +0.45 on each.
>   - The tests also killed your character 3 times. Nothing else in the profile was touched.

---

## 1. Features

| Feature | Status | Evidence |
|---|---|---|
| New characters start without Nen | Tested-pass | Playtests 2026-10-22/23 |
| Natural awakening (NodePulse) | Tested-pass (earlier tasks) | Not re-run this task; its code is unchanged |
| Exercise anti-cheat (nonce, server-clock timing, rate limit) | Tested-pass (2026-10-22) | Bots can still play the exercises (accepted L2) |
| Forced awakening through a validated Ren hit | **Tested-pass with Ren alone** (this task) | NPC → NPC and NPC → your player: raw 10 → 12.5, target FORCED_AWAKENING |
| Aura-leak emergency, exhaustion, emergency Ten exercise | Tested-pass | This task: emergency banner, vignette, leaking aura bar and the Hold-Your-Aura panel shown on your real player |
| Aura resources, depletion (**H1 fixed**) | **Tested-pass** (this task) | Regression test reproducing the audit's three runs; the bad read happened and the techniques still ended (§3) |
| Technique lifecycle, no activation while dead (**M1 fixed**) | **Tested-pass** (this task) | NPC (both checks) and player path (debug call, and real T/Z/R presses while dead) |
| Permanent server loops survive errors (**L4 fixed**, `SafeLoop`) | **Tested-pass** (this task) | Deliberate errors in a test loop and in a test copy of the aura tick; the loops kept running and the log was throttled |
| Combat (M1, M2, block, weave) | **Planned** (design proposal, awaiting approval) | `COMBAT_DESIGN.md`. No code |
| Ten / Zetsu / Ren effects | Tested-pass (earlier task) | Modifier values re-checked live this task (see §3) |
| **Ren without Ten** (rule change) | **Tested-pass** | Real R key with Ten inactive → Ren Active, Ten stays Inactive; ending Ten leaves Ren Active |
| Ren pressure on characters without Nen | Tested-pass | This task: overlay and cue shown on your unawakened player near an NPC with Ren alone |
| **Status bars** (health, aura, stamina placeholder) | **Tested-pass on desktop** | Screenshots; health trail after a hit |
| **Technique slots** (kanji, translation, key, states) | **Tested-pass on desktop** | Real keys and screenshots; layout simulated at 6 sizes |
| **Technique wheel** (Hold and Toggle) | **Tested-pass** (keyboard/mouse; simulated gamepad buttons) | Request log on the server |
| **Session key bindings** | **Tested-pass** | Assign, replace, reserved key, clear; request log |
| **3D menu** (curved world-space panels; Nen / Stats / Settings; stars only; Info) | **Tested-pass on desktop** | Playtest 2026-10-23: placement, sway, settings; capture needed AlwaysOnTop off |
| **Settings tab** (menu colours, opacity, curve, sway, bar numbers, wheel mode) | **Tested-pass on desktop** | Values applied live |
| Touch and real gamepad controls | **Untested** | Not possible through MCP; layout only simulated |
| Save-data validation and DataStore save/load | Tested-pass (earlier task) | Not re-tested; no schema change in this task |
| NPC Nen entities | Tested-pass | Used again in this task's tests |

---

## 2. Architecture and locations
Full responsibilities and interfaces are in `TECHNICAL_DECISIONS.md` §2.
```
ReplicatedStorage.Nen
  Config (now also Input and Ui sections), AwakeningStates, Mastery, Signal; Remotes/Request, Remotes/Sync
ServerScriptService.Nen
  NenServer (Script)
  NenProfiles, AuraService, TechniqueService, RenPressure, MeditationService, AwakeningService,
  CombatService, Persistence, NenEntities, EntityUtil, Net, SafeLoop* (stabilization)
  Exercises/NodePulse, Exercises/TenCirculation
StarterPlayer.StarterPlayerScripts.NenClient (LocalScript)
  ClientState, Ui, Bindings*, StatusHud*, TechniqueBar (rewritten), TechniqueWheel*, Menu*,
  MenuTabs/Nen*, MenuTabs/Stats*, MeditationUi, PressureFx, Views/NodePulse, Views/TenCirculation
(* = new on 2026-10-23; AuraHud was replaced by StatusHud)
```
35 scripts in total. Studio and `src/` match byte for byte (length + Adler-32, 35/35, checked after this task).

**Tests (not part of the place):** `tests/NenRegression.luau` is a Studio-only regression script for H1, M1 and L4. It is outside `default.project.json`, so it is never built into the game. How to run it is written at the top of the file.

### UI structure
`PlayerGui.NenGui` is built once (`ResetOnSpawn = false`, `ScreenInsets = CoreUISafeInsets`). It contains:
- **`StatusHud`** (top left): three thin bars with a diamond cap.
  - Health (red, with a pale trail that holds lost health briefly, then shrinks).
  - Aura (blue; shown only while you have an aura pool; turns red with "LEAKING" during the emergency).
  - Stamina (yellow, **visual placeholder**: always full, no number; there is no stamina system yet).
  - Bar length grows with the maximum. Roblox's default health bar is hidden.
- `EmergencyBanner` (top centre, under the bars) and `EmergencyVignette`.
- `RenPressure` overlay. `Meditation` panel (unchanged). `Notices` (under the banner).
- **`TechniqueBar`** (bottom centre): one square slot per available technique.
  - Contents: large kanji, the English translation under it, the bound key (top left, keyboard only) and a timer (top right).
  - States: Ready (gold-grey frame) · Activating (gold fill rising, time left) · waiting for nodes to reopen after Zetsu (purple fill and frame) · Active (blue frame and tint, purple for Zetsu) · Cooldown (dark shade, time left). A reopen countdown line appears above the bar.
  - Sizing: slots shrink from 68 to 56 px to fit, wrap to at most 2 rows, then scroll sideways.
- **`TechniqueWheel`**: a full-screen overlay with a ring of techniques.
- **`NenMenu`**: docked on the left, below the bars and above the technique bar; slides in from the left on N and out again. Three columns marked with diamonds: categories (NEN, STATS) → sections (TECHNIQUES, `???` = Hatsu, locked) → technique list showing **only earned stars** (no percent anywhere), with an **Info** block under it (name, translation, description, key binding).
- **`NenControls`**: Meditate, Techniques (wheel) and Menu buttons. Bottom right on desktop; right middle on touch, clear of the jump button.

### Input (defaults in `Config.Input`)
| Action | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Meditate / stop | M | Y | Meditate button |
| Technique wheel | G (hold, aim, release) | L1 (hold; stick or d-pad; release), A confirm, B cancel | Techniques button, then tap |
| Menu | N | D-pad Up (B closes) | Menu button |
| Techniques | T / Z / R (rebindable per session) | via the wheel | tap a slot |

Key labels follow the player's keyboard layout (`GetStringForKeyCode`). On your AZERTY keyboard the default keys show as **T, W, R** and Meditate as **","**. These are the physical keys you press, because Roblox key codes are physical positions.

---

## 3. Tests run in this task (2026-10-23, stabilization)
**How they were run:** one Studio playtest with your player (Natsu_Game).
- The automated checks are `tests/NenRegression.luau`, run in the Server datamodel through MCP. They drive the live services through `NenStudioDebug` and create their own NPCs far from spawn. All were destroyed afterwards (leftover check: 0).
- The real-input check used MCP keyboard input on the client, a server-side request log, and a client-side log of the `TechniqueRejected` messages.

| Check | Result | What actually happened |
|---|---|---|
| H1 Control (no reads during depletion) | **Tested-pass** | Ten and Ren Inactive after 3 s; modifiers back to 1.000; aura regenerating (+2.00/s) |
| H1 Spam (`GetSnapshot` every 0.03 s) | **Tested-pass** | A read **did** return 0 aura while Ren was still Active (the exact audit bug window). Both techniques still ended **0.07 s** after that read |
| H1 Single read (one `GetSnapshot` 0.22 s after the drain started) | **Tested-pass** | The read hit the window (0 aura, Ren Active). Both ended **0.20 s** later, within one 0.25 s tick. The audit had seen them stay Active for 10 s+ |
| M1 NPC: Activate while dead | **Tested-pass** | `false, "NotAlive"`; phase Inactive |
| M1 NPC: completion after the entity stops being alive | **Tested-pass** | Ten Activating → Humanoid removed (no Died event) → Inactive at completion time |
| M1 player: Activate while dead (debug call) | **Tested-pass** | `false, "NotAlive"`; phase Inactive |
| M1 player: Activate after respawn | **Tested-pass** | Accepted (Activating), then cancelled at no cost |
| M1 player: **real T, Z, R presses while dead** | **Tested-pass** | The server received all 3 requests; the client got `Ten:NotAlive, Zetsu:NotAlive, Ren:NotAlive`; all stayed Inactive. The notice "You cannot use techniques right now." was seen on screen once; later reads came after the 4 s notice lifetime |
| L4 `SafeLoop` survives errors | **Tested-pass** | A test loop errored on its first 10 runs and kept going (19 runs in 1.2 s) |
| L4 log throttle | **Tested-pass** | 10 errors → 1 warning |
| L4 real aura tick recovers | **Tested-pass** | A **test copy** of AuraService (the MCP VM's own `require`, checked not to be the live module) was broken by removing a Config value: 0 publishes while broken, 1 warning, publishing resumed after the value was restored |

**Output window:** the only warnings were the two deliberate test errors, exactly:
- `[Nen] NenTestLoop loop error (0 repeats suppressed): AssistantCommand:217: deliberate test error 1`
- `[Nen] AuraTick loop error (0 repeats suppressed): ServerScriptService.Nen.AuraService:229: attempt to compare nil <= number`

The second one came from the test copy, not from the live aura tick.

**Not tested here:**
- The autosave, Ren pressure and exhaustion loops were not deliberately broken. They use the same `SafeLoop` wrapper that was tested.
- No DataStore round trip was run (no schema change).

### Tests of the UI rework task (2026-10-23)
All tests used Studio playtests with real key and mouse input through MCP (`user_keyboard_input` / `user_mouse_input`). A test-only listener on the server logged every request. Server state was read through `NenStudioDebug`.

**Kanji rendering (pass).** 纏 絶 練 render in GothamBold, BuilderSans, SourceSans, Arial and Highway through Roblox's automatic CJK fallback font (screenshot). GothamBold was kept. This was checked on Windows Studio only, not on a phone.

**Ren without Ten (pass)**
- Real R press with nothing active → server: Ren Activating, then Active; Ten Inactive.
- NPC: Ren alone Active; then Ten activated and ended → Ren still Active.
- Live modifiers with Ten + Ren (Ten 13.1%, Ren 3.5%): physical ×1.258, damage taken 0.7713, aura damage taken 0.7087, which matches multiplying the two techniques.

**Forced awakening with Ren alone (pass)**
- NPC attacker with only Ren Active hits an UNAWAKENED NPC for 10 → damage 12.5 → FORCED_AWAKENING.
- The same against your player: your profile was saved, you were reloaded as UNAWAKENED, Ren pressure overlay shown, hit → FORCED_AWAKENING. Banner, vignette and leaking aura bar shown; pressing M opened the Hold-Your-Aura exercise; the menu could not open during it. Your profile was then restored and compared byte-identical.

**Slots (pass, desktop).** Screenshots: Ready, Activating with countdown, Active (Ten + Ren both blue), Zetsu cooldown shade, the Zetsu → Ten reopen transition (purple "1.8s" on Ten, "Reopening aura nodes… 1.8s" line), and the key hint moving after rebinding.

**Wheel (pass)**
- Hold G, move the mouse to Ren, release → exactly one `Technique Ren true`; wheel closed and its items were cleaned up.
- Toggle mode via the Techniques button, click Ten → exactly one `Technique Ten true`.
- Simulated gamepad: hold L1, d-pad right ×3 (highlight Ten → Zetsu → Ren), release → one `Technique Ren true`.

**Key bindings (pass after one fix)**
- Bind Ten to R: notice "R moved from Ren to Ten.", Ren row shows "Key: none", the R slot hint moved, and no request was sent while capturing.
- Reserved key refused with a notice.
- Backspace cleared Zetsu's key.
- Unbound T and Z sent nothing; R then sent `Technique Ten true`.
- The first run failed: the Ren row kept showing "Key: R". It was fixed and passed on the re-run.

**Menu (pass, desktop)**
- Opens and closes with N and the close button; Nen tab (mastery %, bar, white/gold stars with visible half stars) and Stats placeholder screenshots.
- Simulated D-pad Up opens it and B closes it.
- Death with the menu open → closed.
- Starting meditation (M) closes it; N and G do nothing during a session.

**Respawn (pass).** Before and after death: one `NenGui`, 366 descendants both times. The health text reset to 100/100.

**Layout at several sizes (pass after one fix)**
- MCP cannot switch Studio's device emulator, so the real components were mounted in frames sized like each device's safe area (top bar removed) in a test-only copy of the client modules. Every element's bounds were then measured.
- Sizes: phone landscape 667×375, small phone 568×320, phone portrait 375×667, tablet 1024×768, laptop 1280×720 and desktop 1920×1080. Each was run with 3 and with 12 techniques.
- Checked: slots, translations fit, bars, banner, menu, wheel and side buttons inside the screen and not overlapping each other.
- The first run failed in 2 of 12 cases (12 techniques on small phones: hotbar over the bars, or under the side buttons). The fix was a 2-row cap with sideways scrolling; 12/12 then passed.
- Touch control positions (jump button, thumbstick) were compared by calculation only.

**Console:** no errors or warnings from game scripts during the playtests.

**Not caused by game code:** at the start of the first playtest, Ten/Zetsu requests and an opened menu appeared that the test did not send. They stopped when nothing was touched and look like someone using the Studio window at the same time.

### Earlier tests (core technique task)
These remain valid, except two statements that the rule change superseded: "Ren is rejected during Zetsu (`RequiresTen`)" and "Ending Ten ends Ren". Ren started from Zetsu now ends Zetsu and waits for the reopen delay; ending Ten no longer touches Ren.

---

## 4. Known bugs and limitations
| ID | Issue | Status |
|---|---|---|
| H1 | Aura depletion could be skipped | **Fixed and tested** (2026-10-23) |
| M1 | Techniques could be started while dead | **Fixed and tested** (2026-10-23) |
| L4 | Server loops had no error protection | **Fixed and tested** (2026-10-23, `SafeLoop`) |
| L1 | NPCs removed without `Destroy` keep Nen state | Open. Not needed for the planned combat dummies, which are always destroyed (`COMBAT_DESIGN.md` §j) |
| M2–M4, L2, L3, L5–L9 | See `AUDIT_REPORT.md` | Open |
| B2 / B3 | ForceField-blocked hits; post-modifier forced-awakening threshold | Open; recommendations in `COMBAT_DESIGN.md` §m (m-12, m-1) |
| U1 | Touch and real gamepad play untested; layout only simulated | Untested |
| U2 | During simulated gamepad input, Roblox's top bar and player list appeared over a darkened view until L1 was released | Cause unknown; check with a real controller |
| U3 | The meditation panel still says "Stop [M]" and "Release pulse [Space]" (unchanged module). On AZERTY the Meditate key is "," | Cosmetic; MeditationUi was left untouched |
| U4 | Key bindings are session-only | By design; saving needs the versioned schema (audit M3) |
| U5 | Stamina bar is a placeholder (always full) | By design until a stamina system exists |
| U6 | The emergency Ten exercise is still hard on phones (small node buttons) and has no gamepad path | Open (audit M4); not part of this task |
| U7 | Notices can briefly sit over the menu title | Cosmetic (4 s) |
| L3 | No real technique unlock progression (development rule) | By design |
| L8 | Mastery gain rates need tuning | Pending decision |
| L12 | Ren↔Ken handoff designed, not implemented | With Ken |

---

## 5. Next work
**Combat** (now before Hatsu): the full proposal is `COMBAT_DESIGN.md`. It has 6 phases, each independently testable, and stops for approval before phase 1.

**Remaining core techniques** (after combat phases 1–4, if decision m-15 is approved):
1. **Ken:** Ren unlock prerequisite; RequiresActive Ten; ExclusiveWith Ren (optionally `HandoffFrom = {"Ren"}`); strong `DamageTakenMultiplier`; heavy sustain; talent activation-source hook.
2. **Gyo + In:** a minimal per-viewer aura-visibility layer.
3. **En:** sustained radius detection, sampled by the server, with owner-only results.
4. **Shu, Ko, Ryu:** deferred to the combat phase.

New techniques need only a `Config.Techniques` entry (with `Kanji` and `Translation`) to appear on the slots, the wheel and the menu.

---

## 6. Decisions needed from the owner
1. **Ren alone vs Ten:** with the rule change, Ren alone (damage taken 0.85, outgoing ×1.25) protects more than Ten alone (0.92) at a higher cost. Ten + Ren together is the same stacking as before (0.782 at 0% mastery → 0.6375 at 100%). Options:
   - (a) keep as is;
   - (b) Ren's damage reduction applies only while Ten is also Active (needs a small "modifier condition" feature);
   - (c) lower Ren's own damage-taken values so Ten stays the defensive base.

   Nothing was rebalanced.
2. **Default keys:**
   - Wheel G / L1, menu N / D-pad Up, meditate gamepad Y.
   - On AZERTY the defaults appear as T, **W**, R, and Meditate as **","**. Keep physical-position defaults, or pick different ones?
3. **Wheel default mode:** Hold (keyboard/gamepad) and Toggle (touch). Keep?
4. **Saving key bindings** later: needs schema v2 with a `Settings` section, a version guard and migration (audit M3).
5. Still open from before: B2, B3, mastery gain rates, Ren↔Ken switching, Ren pressure effects, the test DataStore key reset, interruption rules.
6. ~~Audit: approve fixing H1, M1 and L4~~: done in this task.
7. **Combat:** the 16 decisions in `COMBAT_DESIGN.md` §m (forced-awakening threshold, M2 guard damage, keys, weave rules and more), and approval to start phase 1.

---

## 7. Outstanding tests
- A real phone, tablet and gamepad: touch slots, the wheel by touch and stick, gamepad menu selection, safe areas and notches.
- Kanji rendering on mobile devices.
- Natural awakening UI (NodePulse) after this task. Its code is unchanged and it was not re-run.
- The earlier list: disconnect during meditation or emergency, two real players, session locking, long-session performance, real combat.
- Deliberately breaking the autosave, Ren pressure and exhaustion loops (they share the tested `SafeLoop`).

---

## 8c. Changes in the stabilization task (2026-10-23)
- **H1:** in the `AuraService` tick, a pool at 0 that has not yet fired `Depleted` is now published even when it looks idle (a read had settled it between ticks). Depletion now always ends techniques within one tick (0.25 s).
- **M1:** `TechniqueService.Activate` and `completeActivation` reject an entity that is not alive (`NotAlive`). `TechniqueService` now requires `EntityUtil` (no new cycle). New client text `Config.Ui.Text.Rejections.NotAlive`.
- **L4:** new `SafeLoop` module (`Run(name, interval, body)`).
  - Each iteration runs in `xpcall`.
  - Errors are logged with a traceback at most once per `Config.Loops.ErrorLogIntervalSeconds` (10 s), with a count of suppressed repeats.
  - Used by the aura tick, Ren pressure, exhaustion and autosave loops.
- **Tests:** new `tests/NenRegression.luau` (Studio only, not shipped).
- **Docs:** `COMBAT_DESIGN.md` (proposal, no code); the roadmap change in `TECHNICAL_DECISIONS.md` §9 and `CLAUDE.md`.
- **Not changed:** balance values, saved data (schema v1), client modules, L1.

## 8b. 3D menu, Settings tab, bigger bars (2026-10-23, owner reference video)
- **Menu** is now 3D, in the style of the reference video ("How To Make A Dynamic 3D Menu GUI"): three world-space panels (SurfaceGuis on invisible parts under the camera, client-only) on a gentle arc around the camera, leaning back slightly, swaying with the mouse, swinging in from the left on N and out again. Columns: NEN / STATS / SETTINGS → sections → content.
- **Settings tab** (new `MenuTabs/Settings`, client `Settings` module, session-only): menu text colour (5 swatches), accent colour (5), panel opacity, curved 3D on/off, sway on/off, numbers on bars on/off, technique wheel Hold/Toggle; Audio "coming soon".
- **Bars bigger:** health 18 px, aura and stamina 14 px, longer; banner and notices moved down to match.
- Tested (desktop playtest): bars, menu opening/closing state, panel placement, sway, settings applied (accent colour, opacity, curve off), no console errors. **Note:** Studio's MCP screen capture does not record `AlwaysOnTop` SurfaceGuis; the panels were captured with it temporarily off. Untested: phones, gamepad selection on 3D panels, VR.

## 8a. Menu redesign (2026-10-23, owner sketch, superseded by 8b)
- Mastery percent removed from the UI entirely; the menu shows earned stars only.
- `Menu` rewritten as a left-docked sliding panel; `MenuTabs/Nen` rewritten as Techniques / ??? sections, star list and Info; `Ui.entry` diamond helper; `Config.Ui.Menu` and texts updated; `Description` added per technique (provisional wording).
- Tested: desktop screenshot, open/close slide. Untested: phone sizes for the new layout (the panel is at least 340 px wide; on a 375 px portrait phone the columns are narrow).

## 8. Changes in the UI rework task (2026-10-23, UI rework + Ren without Ten)
- **Rule change (approved by the owner):** `Config.Techniques.Ren.RequiresActive = {}`. Ren is still learned after Ten (`Requires = {"Ten"}`). No server code change was needed: nothing else assumed "Ren needs Ten". Forced awakening checks only Ren Active (verified).
- **Config:**
  - `Kanji` and `Translation` per technique (Ten 纏 Envelop, Zetsu 絶 Suppress, Ren 練 Temper; translations provisional).
  - New `Config.Input` (keys, wheel modes, reserved keys).
  - New `Config.Ui` (sizes, colours stay in `Ui`, timings and all UI text).
- **Client:**
  - New: `Bindings`, `StatusHud` (replaces `AuraHud`), `TechniqueWheel`, `Menu`, `MenuTabs/Nen`, `MenuTabs/Stats`.
  - `TechniqueBar` rewritten as kanji slots.
  - `Ui`: palette, outline, input-mode and key-text helpers.
  - `ClientState.Stamina` placeholder.
  - `NenClient`: wiring, controls, keys, closing overlays on death and meditation; rejection texts come from Config; Roblox's health bar hidden.
- **Fixes found during testing:** bind row text, half-star visibility, the 2-row cap with scrolling, banner and notices moved under the bars, and a capture-flag race in `Bindings`.
- **Server scripts:** unchanged.

## 9. Earlier tasks
- **Audit (2026-10-23):** `AUDIT_REPORT.md`; no code changed.
- **GitHub repository (2026-10-23):** private repo, Rojo layout export, README, `.gitignore`, `.gitattributes`.
- **Core techniques (2026-10-23):** technique lifecycle, Ten, Zetsu, Ren, Ren pressure, data-driven technique bar (now replaced), NPC death cleanup (B1).

**Workflow:** Studio is where code is edited and tested. After every task, re-export the changed scripts to `src/`, verify them, update these docs, then commit and push.
