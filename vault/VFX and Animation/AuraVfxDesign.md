---
status: living
area: VFX and Animation
updated: 2026-11-29
migrated: 2026-11-10
source: AURA_VFX_DESIGN.md
---
> [!info] Aura visuals (Ten, Ren, Zetsu): the owner-approved style guide (section S), pipeline and budget.
> Map of content: [[00_Index]]. Migrated unchanged from `AURA_VFX_DESIGN.md` (only file references became wikilinks).

# Aura VFX (Ten, Ren, Zetsu): Tooling Check and Visual Design

Status (2026-10-30): **Ten is built** (public state + look; owner decisions Q1–Q4, Q9, Q10 approved; second round lifted the no-Highlight rule and forbade trails). **Ren at 100% output was approved at round 10 (2026-10-30), then the owner asked for a new look the same day (rounds 11-12; round 12 pending review): big spiky see-through domes around the body + spikes coming out of it, [[ProjectStatusArchive]] §3u-§3v.** Round 10 was: a fire-shaped flame envelope rendered in Blender, white edge fading to clear inside, tight to the body, one camera-facing picture, + a little body smoke; Ten hidden while Ren is on (`NenAuraOutput` published; 25/50/75% are a placeholder; [[ProjectStatusArchive]] §3k-§3t). **Its style is the default for every future aura look: section S below.** Zetsu, uploads and the settings option are not built. What was built and tested: [[ProjectStatusArchive]] §3i and [[TechnicalDecisions]] §4.19; where they differ from this design, they win.

Scope: the aura look of **Ten**, the aura look of **Ren** (it follows the 4 output steps and Ren mastery), and the semi-invisibility of **Zetsu**. Ken, Gyo, In, En, Shu, Ko and Ryu are out of scope; §b.4 shows where they plug in later.

Builds on: [[NenTrainingDesign]] §g (the refinement value, the public tiers, the first budget; this file refines it and says where it differs), [[TechnicalDecisions]] §4.7 (lifecycle), §4.18 (Ren output), §5.6 (Nen colour), [[AnimationGuide]] §5 (no full-body glow).

---

## P) Picture style (owner brief 2026-11-29; **Ten and Ren approved the same day**, D-022): the baseline

**Every new aura look starts here.** The particle renderer of sections S and a-h was removed on
2026-11-29 (git history keeps it); those sections stay as background only.

**The owner rejected the mesh style of section M on 2026-11-29 ("they don't even look slightly the
same") and described Ren as "multiple pictures that change every second or half second, like a gif".**
Decision: [[DecisionLog]] D-019.
- **What it is:** one camera-facing picture (`BillboardGui` + `ImageLabel`, `AlwaysOnTop` off) behind
  the body, showing the cells of one sheet in turn (`ImageRectOffset`, `FrameRate` 12). Ren uses the
  round-10 flame sheet (`art/vfx/aura_ren_flame`, section S.1): the owner sent it back on 2026-11-29,
  "it has to look like flames, similar to this" (D-020). A spike-burst set of frames tried first the
  same day was rejected and removed.
- **Placement:** `StudsOffset` is in camera space, so `Z = -Depth x height` keeps the picture behind
  the body from every angle. A wide picture needs depth (legs vanish behind it from above with
  1.2 studs); a tight outline needs little (0.3 body heights) plus the size correction
  (camera distance + depth) / camera distance, or it shrinks inside the body. `Brightness` 2 (1 reads grey). Size, burst height and frame rate: `Config.Ui.Aura.Pictures.Ren`.
- **Ten** (D-021): round glow pictures (`art/vfx/aura_ten_glow`) behind every body part, hair and hat,
  1 to 4 per part on attachments along it. Each pass: half width of the part across its on-screen axis
  (`extent` of the box along that direction), picture radius = (half width + Margin) / Core, spread along
  the part only as far as its ends stay inside, depth = the part's extent along the view + DepthPad.
  Their union outlines the silhouette in any pose; the body hides the middle.
- **To make another technique this way:** copy the generator, change its shape tables, add a
  `Pictures` entry, and give it a picture in `AuraFx` like Ren's.
- **Preview in Studio:** the PNGs go into Studio's `content/textures/nen/` (wiped by Studio updates);
  the published game needs the frames uploaded (ask the owner first).

## M) Mesh style (owner references 2026-11-12, built 2026-11-13): rejected 2026-11-29

**Rejected by the owner (section P). Both shapes and `AuraMesh` are removed (D-019, D-021).** Decision and reasons: [[DecisionLog]] D-018.

- **What it is:** auras are 3D geometry generated on the client (`AuraMesh`), drawn unlit (Neon) in
  the one aura colour, near white. No particle, texture, Highlight or upload. Switch:
  `Config.Ui.Aura.Style` (`"Mesh"`, or `"Particles"` for the looks of section S).
- **Two shapes to build every technique from:**
  - **Crown** (Ren): thin closed spikes (root point, belly, tip) in a bowl around the feet, flat
    ones along the ground and steep ones behind the body, each main spike with a tuft of shorter
    ones. Lengths in body heights. One mesh shared by every character.
  - **Hull** (Ten): the rounded box of a body part, slightly inflated, faces turned inside out, so
    only the strip beyond the silhouette shows; an outer shell is pushed out by noise that climbs.
    One hull per body part, one around the head and its hair, one per layered-clothing accessory.
- **Motion:** vertices move in steps (`FrameHz`), like drawn animation. Ren hides Ten (as before).
- **Tuning:** only `Config.Ui.Aura.Mesh`. Sizes that worked on the owner avatar (about 7 studs
  tall): crown half-width about 1.3 body heights, rim 0.04 to 0.09 studs plus wisps up to 0.4.
- **Engine facts (tested 2026-11-13):** a client holds about 8 growable EditableMeshes but about
  100 fixed-size ones (700 vertices each); a fixed-size copy keeps vertex ids and its vertices can
  move; destroying an EditableMesh blanks its MeshPart; a MeshPart keeps the mesh origin (no
  recentring) and scales by `Size`; a zero-area triangle across the bounds keeps `MeshSize` fixed
  while vertices move; `SetPosition` costs about 0.1 microseconds; avatars here use
  `AnimationConstraint` joints; Studio renders nothing (captures time out) while minimized.
- **New technique look:** add a table next to `Ten` / `Ren` in `Config.Ui.Aura.Mesh` and draw it
  with a crown (bursts, flares) or hulls (anything hugging the body, e.g. Ken thicker, Ko on the
  arm parts only).

---

## S) Aura style guide (owner-approved 2026-10-30, after the Ren rounds): the default for every new aura look

**Ren V4 (owner, 2026-10-31, pending review): the round-10 flame (S.1) is back as the base, with layers of aura coming out (flame waves drawn with a soft, outline-free glow of the flame so they blend, blade bursts, smoke, speed lines, splash; no sparks); [[ProjectStatusArchive]] §3zb-§3zc. Layering rule learned: an extra layer of the same crisp texture stacks outlines; a layer meant to blend needs its own soft version of the shape. Ren V3 (owner, 2026-10-30, kept as `Look = "V3"`) layers a Blender glow fan (one camera-facing picture, as in S.1) under the v2 blade volume, after an owner drawing ("the aura is weak"); [[ProjectStatusArchive]] §3za. Ren v2 (owner brief, 2026-10-30, rounds 1-4, kept as `Look = "V2"`) follows that brief, not S.1:** a 3D volume of many thin sharp Blender blades (particles along their motion: ground splash, blades out of the body, plume and top spike above the head, sparks), generator `art/vfx/aura_ren_blades`, behind the switch `Layers.Ren.Look` (`Round12` keeps the previous look); S.2 still applies in full ([[ProjectStatusArchive]] §3w, [[TechnicalDecisions]] §4.19). Two engine facts for S.4: a `Sphere` emitter shape is radial and ignores `EmissionDirection` (use `Box` + `Surface` to fire along a direction); with `EmissionDirection = "Right"`, `SpreadAngle.Y` spins around the vertical axis. Ren's look was approved after 10 rounds ([[ProjectStatusArchive]] §3k-§3t). **Rounds 11-12 (2026-10-30, owner, new reference): Ren itself now uses particles (camera-facing spiky domes around the body + grainy spikes, §3v; generator `art/vfx/aura_ren_shard`) instead of the flame billboard; S.1-S.3 describe the round-10 style and stay valid for other techniques until the owner says which style future auras follow (open question).** The S.4 engine facts still hold; new: with `Orientation = "VelocityParallel"`, Roblox aligns the texture's horizontal axis with the motion, so an upright texture needs `Rotation = -90` to point its top forward (measured). This section is what to reuse so the next technique (Ken, Ko, Gyo, Hatsu auras...) starts from the approved style instead of from scratch. Where it differs from sections a-h above, this section wins for aura **looks** (sections d-f still hold for replication, Zetsu and budgets).

### S.1 The look (what the owner approved and why)
- **Anime Nen aura, read as fire:** one envelope around the character, white at its outline and fading to **clear near the body** (like Killua and Gon's Ren in the anime). Not needles, not separate rays, not soft smoke, not a solid cut-out.
- **Shape:** tight to the body and following it (Ren: about 0.45-0.5 body heights out from the centre each side, about 1.38 body heights tall); **one continuous edge** with flame teeth along it: a pointed top with a few upright spiky teeth, sawtooth flames down the sides to the feet. **No deep notches or hooks curling inward, no gaps between separate spikes** (both rejected).
- **Edge:** crisp ("fierce"): a narrow bright band inside the outline, almost no glow outside it.
- **Motion:** lively flicker (the tongues change length, lean and width), a 16-frame seamless loop played at 20 fps.
- **Extras:** a little smoke leaking off the body (the Blender wisp `art/vfx/aura_wisp_soft`, in front of the body) is welcome; it stays subtle.
- **Same from every camera angle:** one camera-facing picture (`FacingCamera`). Never switch pictures by camera angle and never lay a picture flat on the ground (round 5's top view was rejected: "the aura is on the ground", it swapped during fights).
- **Colour:** one source, `Config.Ui.Aura.DefaultColor`, with a fixed HSV offset per technique (`ColorShift`); the texture itself is white.

### S.2 Hard rules from the owner
- **No Roblox base effects or textures** (no built-in smoke/fire/sparkles as the look, and no built-in fallback). Every texture is made in **Blender** (live through the Blender MCP or headless) from a script in `art/vfx/<asset>/`.
- **Never copy another game's or show's artwork** (no cutting pixels out of reference videos): match the reference with our own render.
- One technique's aura does not stack on another's: Ren hides Ten's look while it is drawn (Ten's layers x `1 - RenPresence`) and Ten comes back when Ren ends. Do the same for later auras unless the owner says otherwise.
- Every layer is locked to the character (no trail, nothing left in the air). Only awakened viewers see others' auras.
- Do not upload textures without asking (Q7 still open). Until uploaded, the look is a Studio-only preview and the published game shows nothing for that layer.

### S.3 How to make a new aura in this style
1. **Generator:** copy `art/vfx/aura_ren_flame/aura_ren_flame.py` to `art/vfx/aura_<technique>/` and change only the shape tables: `CORE` (ellipsoids around the body: the continuous envelope) and `TONGUES` (flame cones: base, lean, length, radius; each is a wide base cone plus a tip cone curving back up, `TIP`). Keep the look settings unless the owner asks: `EDGE_WIDTH` 0.04, `EDGE_POWER` 1.6, `FILL` 0.07, `HALO` (0.004, 0.2), `CLOSE_PX` 3.5, `LOOP` (0.22, 10 degrees, 0.1), `VOXEL` 0.011, `SMOOTH` (0.5, 3), 16 frames of 256 px in a 1024 px 4x4 sheet (the largest size Roblox keeps for an upload).
2. **How the generator works:** the shapes are merged into one mesh (voxel Remesh + light Smooth), cut at the ground, rendered as a silhouette by an orthographic camera tilted 8 degrees down (EEVEE, transparent film); numpy then fills enclosed holes, closes narrow notches (`close_notches`), and turns the silhouette into a white edge fading to clear inside with a 1-px halo. Only `SPAN`/`CENTRE_Y` set the frame (body heights, feet at 0).
3. **Shape tips learned the hard way:** root flames **on or inside** the core edge with wide bases; a cone that leans out from outside the core leaves an overhang pocket (a round notch) under it. Very upright flames on a vertical edge disappear into it; lean the side flames 30-45 degrees and let the tip cone bring them back up. Separate tall spikes above the shoulders read as gaps: use a dome ellipsoid with teeth instead.
4. **In game (`AuraFx` + `Config.Ui.Aura.Layers.<Technique>`):** reuse Ren's layer pattern: one `Persistent` emitter (exactly one particle, `FlipbookMode = "Loop"`, `FlipbookFramerate` 20, `Orientation = "FacingCamera"`, `ZOffset` about -0.6 so it sits just behind the body) on its own anchor part at `Offset` body heights above the feet, `Size` = `SPAN` x `ReferenceHeight` / 2 (a particle quad is 2 x `Size` studs), plus the optional `Smoke` emitter on the body box. Lengths scale with the character's height; output or tier changes tween.
5. **Review loop with the owner:** render a preview sheet over a background close to the reference, compare side by side at the same scale **before** going to Studio; then a Studio capture of the owner's avatar next to their reference or drawing. Keep each round small; the owner often draws the wanted outline over a screenshot: follow that line.

### S.4 Engine facts this style relies on (tested)
- A ParticleEmitter quad is **2 x `Size`** studs wide.
- Particle lifetime is capped at **20 s**: a persistent particle is re-emitted every `PersistentRefreshSeconds` (15).
- A `LockedToPart` particle does **not** follow its part when the part's weld `C0` changes: re-emit it when its anchor moves (`PersistentMoveTolerance`).
- `FacingCameraWorldUp` sprites go edge-on from above; `FacingCamera` does not.
- A `Cylinder` emitter shape sends particles along `EmissionDirection`; use `Sphere` for radial emission.
- Studio caches `rbxasset://` textures for the whole session: preview a regenerated texture under a new file name, and restart Studio to see it under its real name.

---

## 0. Tooling check (2026-10-28, one harmless real call each)

| Tool | Result | Evidence | What the owner must do |
|---|---|---|---|
| **(a) Roblox Studio MCP** | **Works** | `list_roblox_studios` → one instance, "Hxh proto (placeId: 112377685848522)". `get_studio_state` → Edit mode. `execute_luau` (Edit) returned Studio version 0.745.0.7451137 and read CoreGui / PluginGuiService. `screen_capture` (Edit) returned an image of the baseplate. Play mode was not started in this task (earlier sessions: play-mode capture sometimes times out; fallback is a PowerShell capture of the Studio window). | Nothing. Keep the Studio window visible during visual tests. |
| **(b) Blender MCP** | **Does not work (yet)** | The `blender-mcp.exe` server process is running and its tools are listed, but `get_addon_status` and `get_scene_info` both return "Could not connect to Blender. Make sure the Blender addon is running." No `blender.exe` process was running. | Only if we want live Blender work: open Blender 5.2, enable the MCP addon and start its connection, then tell me. Not needed for the planned sprite sheets (next row). |
| (b') **Blender headless (command line)** | **Works** | Blender **5.2.3 LTS** at `C:\Program Files\Blender Foundation\Blender 5.2\`. `blender -b --python` rendered a 24-frame H.264 MP4 and then extracted 4 PNG frames from it, which I opened and read. So Blender can render sprite sheets and extract video frames **without** the MCP and without the owner. | Nothing. |
| **(c) Figma MCP** | **Works partially** | `whoami` succeeds (handle `cey`, two Starter plans), but the seat on both plans is **View**. Read calls should work on files you share; creating or editing designs needs an editor seat, so it is **Untested and probably blocked**. | Optional: only if you want me to author textures in Figma, give the account an editor seat (Starter plans allow 3 editable files). Blender is enough for aura textures, so I do not recommend relying on Figma. |
| **(d) VFX STUDIO plugin** | **Installed; not drivable programmatically** | Its UI exists in Studio (`PluginGuiService` "VFX Studio" with 1845 instances, CoreGui `VFXStudioDockedUndockedContainer`, `VFXStudio_FloatingPanels_Container`, `VFXStudio_AdornmentContainer`). I scanned them: **no BindableEvent, BindableFunction, ModuleScript or ObjectValue**, so there is no API. Labels show a preset library (Fire, Energy, Smoke, Swirl, Flare, Beam, …), "Insert/Replace", "Create Preset", "Emit Once". Clicking it through MCP mouse input is technically possible but blind and fragile: I will not do it. | **Use it by hand**: insert a preset you like into `Workspace.VfxLab` (a folder I will create, Edit mode only), tell me its name, and I read every emitter property with `execute_luau` and copy the values into `Config.Ui.Aura` as data. The plugin's instances never ship in the game. |
| **ffmpeg** | **Does not work** (not installed) | `ffmpeg` / `ffprobe` not on PATH; no `cv2`, `imageio_ffmpeg` or `PIL` in Python 3.12. | Nothing: headless Blender extracts frames (row b'). Optional: `winget install Gyan.FFmpeg` if you want faster extraction. |
| **Image formats I can read** | **Works** | PNG read and seen (an extracted frame). The file reader also takes JPG/JPEG, GIF (first frame), WebP. Videos: MP4/H.264 tested through Blender; MOV/WebM/MKV should decode the same way (Blender's ffmpeg) but are **Untested**. | Send PNG or JPG for pictures, MP4 for videos if you can. |
| **Roblox image upload** | **Untested, two routes** | (1) The existing Open Cloud route (`ROBLOX_API_KEY` user environment variable, Assets read+write, IP-restricted, revoke after export), as in [[AnimationGuide]] §6b. (2) The Studio MCP tool `upload_image` uploads images served by a local HTTP server to Roblox, apparently through Studio's signed-in session (no API key; which account and group owns the asset is unverified). Neither was called: an upload creates a public asset, so I will ask you first. | Choose a route when textures are ready (§h open question 7). Never paste the key in chat. |

---

## a) Current state (from the code, not the docs)

**How techniques publish state**
- `TechniqueService` owns phase records (`Activating` / `Active`, generation tokens). It fires `Changed(entity)` on every phase change. For Ren's output ramp it fires `Changed` **only when the ramp reaches its target step** (`rampTick`), not on every ramp step.
- The technique state reaches **only the owner**: `NenServer` sends the `Techniques` view (phases, mastery, output, reopen delay) through `Remotes.Sync` to that player. `GetClientView` includes the exact mastery %.
- **No public technique attribute exists.** The server writes only the combat attributes on characters: `CombatState`, `CombatMove`, `CombatPhase`, `CombatStateSince` (`CombatState`), `NenGuard` (`GuardService`), and the `NenCombatant` tag.
- **So today, other clients see nothing** of anyone's Ten, Ren or Zetsu. The only cross-player Nen presentation is **Ren pressure**: the server samples Ren users (`RenPressure`, 0.5 s) and sends an intensity to *unawakened* players nearby, who see darkened screen edges, a tint and a cue (`PressureFx`). It never shows on the Ren user.

**What exists for effects**
- `CombatFx`: every emitter, ring and sound is **pooled** (built once on anchored, invisible, non-colliding parts; `emitter()` helper; `Emit(n)` bursts; sizes and counts clamped by `Config.Ui.Combat.M2Impact.Caps`). Driven by attribute change signals, de-duplicated by `CombatStateSince`. Textures are Roblox built-ins (`rbxasset://textures/particles/...`). No uploaded textures exist yet.
- `GuardBar`: one controller per combat character, reacting to a public attribute. This is the pattern for a per-character aura controller.
- The owner's UI colours Zetsu purple (`Ui.Colors.Zetsu`) and Ten/Ren aura blue (`Colors.Aura`); those are UI colours, not the aura colour.
- **No aura VFX controller and no `Config.Ui.Aura` exist.** The Settings tab has no graphics option.
- Shared `Mastery` gives `Clamp`, `GetDisplay`, `Interpolate`; there is no refinement function yet.

---

## b) Pipeline

### b.1 Which tool makes what
| Asset | Tool | Why |
|---|---|---|
| Soft flame-wisp flipbook (beginner leaks, Ren flare) | **Blender headless**: a noise-driven volume or curve wisp rendered on black, packed into a 4×4 grid PNG (1024×1024, 256 px cells) | Repeatable from a script; matches the reference motion; Roblox `ParticleEmitter.FlipbookLayout = Grid4x4` plays it |
| Thin skin wisp (master Ten) | Blender headless, 2×2 or single frame, a thin elongated streak | Must read as "thin and disciplined" when squashed along velocity |
| Mist puff (beginner fuzz) | Roblox built-in `smoke_main.dds` first; a Blender soft puff only if the built-in looks wrong | Smallest step first |
| Emitter values (rates, speeds, lifetimes, curves) | **Hand-built** in Config, or **copied from a VFX STUDIO preset** the owner inserted (values only) | All tuning lives in Config |
| Reference stills from videos | Blender headless frame extraction (`tools/vfx/extract_frames.py`, to be added in phase 0) | ffmpeg is not installed |
| Figma | Not used unless the owner gets an editor seat | View seat |

### b.2 Naming and storage
- **Sources in the repo:** `art/vfx/<asset>/` holds the generating script (`<asset>.py`, the real source, re-runnable), the output PNG and, only if hand-edited, the `.blend`. Example: `art/vfx/aura_wisp_soft/aura_wisp_soft_4x4.png`.
- **Names:** `aura_<role>_<variant>[_<grid>]`, roles `wisp`, `mist`, `skin`, `flare`. Lower case, no spaces.
- **Uploaded ids:** `tools/vfx/texture_ids.json` (asset name → `rbxassetid://…`, content hash, upload date), written by an uploader shaped like `tools/animation/upload_animations.py` (dry run unless `--upload`, idempotent by hash).
- **Config:** `Config.Ui.Aura.Textures = { WispSoft = { Id = "rbxassetid://…", Fallback = "rbxasset://textures/particles/smoke_main.dds", Grid = "Grid4x4" }, … }`. The client uses `Fallback` while `Id` is `""`, so every phase works before any upload.
- **VFX STUDIO presets:** their textures may belong to other creators. Before shipping one, I check it loads in a published test and you confirm you are allowed to use it; otherwise we re-make the texture in Blender.

### b.3 Client structure (proposal)
- **Server, new module `NenPresence`** (small, presentation data only): listens to `TechniqueService.Changed` and `NenProfiles.Changed` and writes the public attributes of §d on the character. It requires `TechniqueService`, `NenProfiles`, `Mastery`; nothing requires it except `NenServer`. `TechniqueService` stays unchanged and unaware of visuals.
- **Shared:** `Mastery.GetRefinement(percent)` (the single formula, §c) and `Mastery.GetPublicTier(percent)`.
- **Client, new module `AuraFx`:** one controller per character carrying the attributes (players and NPCs), like `GuardBar`. Emitters are created **once per character** and pooled (enabled or disabled, never created per activation). One `Heartbeat` pass updates flicker and fades for the visible set only, at `Config.Ui.Aura.UpdateHz` (proposal 15 Hz), not every frame.
- **Client, new module `ZetsuFx`:** the transparency fade (§e). Separate from `AuraFx` because it changes the body, not particles.
- Both read only attributes and `Config.Ui.Aura`; neither sends a request or touches gameplay.

### b.4 How later techniques plug in
Each technique look is a **layer spec** in `Config.Ui.Aura.Layers[id]`: which body parts emit (`Parts`), beginner and master values for each parameter, and how output scales it. `AuraFx` draws whatever layers the `NenActive` attribute lists. Then:
- **Ken** = a new layer (thicker, even shell); **Ko** = a layer with `Parts = { "LeftHand", "RightHand" }`; **Gyo** = a layer on the head only; **Ryu** = a layer whose per-part intensity comes from a future allocation attribute. None needs a new controller.
- **Gyo** additionally changes how *the local viewer* draws others (Zetsu, later In): a `ViewerRules` hook in `ZetsuFx` (§e).

---

## c) Parameter model

### c.1 Refinement
- One value **`r` in [0, 1] per technique**, from that technique's stored mastery: `r = (mastery / 100) ^ 0.8` (`Config.Ui.Aura.RefinementExponent`), as proposed in [[NenTrainingDesign]] §g. The exponent makes the first stars visibly matter.
- **Other players never receive mastery.** They receive a public tier 0–3 (§d) and map it to a fixed `r` per tier: `TierRefinement = { 0, 0.4, 0.7, 1 }`.
- Every look parameter is `lerp(Beginner, Master, r)`; for Ren the volume parameters are also scaled by output (c.3).

### c.2 Layers and parameters (provisional values; references will change them)
Three layers per character, each a few pooled emitters:
1. **Skin** (Ten, and Ren's base): surface emitters on the body parts (emitting from the part's surface, `ShapeStyle = Surface`, `LockedToPart = true` so it hugs while moving).
2. **Leak** (beginner only): one volume emitter around the body, **not** locked to the part, so the leaks trail behind a moving beginner and visibly "escape". Rate goes to 0 as `r → 1`.
3. **Flare** (Ren only): one or two tall emitters around the body for Ren's volume and height.

| Parameter | Meaning (Roblox property) | Ten beginner (r=0) | Ten master (r=1) | Ren beginner @100% | Ren master @100% |
|---|---|---|---|---|---|
| Edge softness | Texture choice + `Size` spread and envelope | Soft mist, size 0.9–1.6 | Thin wisp, 0.25–0.4 | Soft wisp flipbook, 1.2–2.4 | Wisp, 0.6–1.0, crisp |
| Flicker | Noise on rate and transparency, frequency | ±50 %, 6–9 Hz, irregular | ±5 %, 1 Hz breathing | ±60 %, 7–10 Hz | ±10 %, 1.5 Hz |
| Leak particles | Leak layer rate, life, upward speed | 18/s, 0.9 s, speed 3, drift away | 0 | 30/s, 1.0 s, speed 5 | 0 |
| Density | Transparency at mid-life | 0.8 (thin, patchy) | 0.45 (dense) | 0.75 | 0.35 |
| Hug distance | Outward speed × life (studs from skin) | ≈ 0.5 (speed 1.5) | ≈ 0.06 (speed 0.1, life 0.25 s) | ≈ 0.9 | ≈ 0.25 |
| Height | Flare upward speed × life above the head | — | — | up to 3.5 studs, ragged | up to 4.5 studs, even column |
| Intensity | `LightEmission` / `Brightness` | 0.3 / 1 | 0.45 / 1 | 0.4 / 1.2 | 0.55 / 1.3 |
| Unevenness | Per-part rate multiplier noise | ±50 % per part | ±5 % | ±60 % | ±10 % |
| Colour | One hue (c.4) | aura colour | aura colour | aura colour | aura colour |

- **No glow rules (owner):** `LightInfluence = 0`, `LightEmission` capped at `Config.Ui.Aura.Caps.MaxLightEmission` (0.6, never 1 like the hit flash), no `Highlight`, no `SelectionBox`, no body tint or material change, no `PointLight`. Particles only, small and near the skin.
- **Ten + Ren together:** both layers draw; Ren's skin layer reuses Ten's emitters with the higher of the two values (no double emitters).

### c.3 Ren output (4 steps) scales volume and height
With `o` the published effective output (0.25, 0.5, 0.75, 1):
- `volume(o) = VolumeMin + (1 − VolumeMin) × o`, with `VolumeMin = 0.35`: multiplies flare and skin **rate**.
- `height(o) = lerp(HeightMin, HeightMax, o)` for the flare (1.0 → full value of the table).
- Refinement still comes from Ren mastery, so a master at 25 % is a small, tight shell, a beginner at 100 % a big ragged flare (the beginner lock means a beginner is always at 100 %).

### c.4 Colour: exactly one setting
- `Config.Ui.Aura.DefaultColor` is the only colour. Every layer derives its colour sequence from it through fixed HSV offsets in Config (core slightly lighter, edge slightly darker), never from its own colour.
- Later, the Nen colour feature (§5.6) writes a public `NenColor` attribute; `AuraFx` uses `NenColor or DefaultColor`. Changing a character's colour then touches exactly that one value.

### c.5 Tiers vs continuous, and no popping
- **Published:** tiers (privacy). **Drawn:** continuous, because the client **tweens** every parameter from its current value to the new target over `Config.Ui.Aura.BlendSeconds` (1.0 s for tier changes, 0.4 s for output steps).
- Because `Changed` fires only when the Ren ramp ends, the client also tweens the activation ramp itself (from 25 % to the step) over `OutputBlendSeconds`. That is a presentation approximation of the server ramp (0.25–1 s depending on mastery). Alternative, if you want an exact match: fire `Changed` on each ramp tick (a server change, ~3 lines, more attribute writes). Recommended: the tween.
- **Start and stop:** aura appears when the technique becomes **Active** (fade-in `FadeInSeconds` 0.25 s Ten, 0.4 s Ren) and fades out when it ends (`FadeOutSeconds` 0.3 s; particles already alive finish their life). Nothing is shown to others while Activating (§d).

---

## d) Public replication

### d.1 Attributes needed (written by `NenPresence` on the character)
| Attribute | Value | Written when |
|---|---|---|
| `NenActive` | String of the presentation-visible **Active** techniques with their public tier, in Config order: `"Ten:2,Ren:1"`, `"Zetsu:0"`, `""` | Any phase change, or a mastery change that crosses a tier |
| `NenAuraOutput` | Ren effective output rounded to 0.25 (the published step), absent when Ren is off | Ren activation and each `Changed` |
| `NenColor` | Later, with the Nen colour feature | — |

- One string instead of one attribute per technique: it changes atomically (no frame where Ren is on but its tier is missing), and new techniques add no attributes.
- **Zetsu must be published** (this differs from [[NenTrainingDesign]] §g, which said Zetsu publishes nothing): other clients cannot fade a Zetsu user without knowing it is on.
- **Public tier:** `[0, 25)`, `[25, 50)`, `[50, 75)`, `[75, 100]` % of that technique's mastery → 0–3 (2 bits, never the percent). The owner's own character uses the same tier, so everyone sees the same picture (option below).
- **Activating is not published** (it would reveal activation timing, i.e. part of mastery). Optional later: an owner-only "gathering" cue from the owner's own `Techniques` sync.

### d.2 Privacy trade-off
- Publishing reveals (1) which techniques someone has on and (2) a 2-bit skill band per visible technique. Exploit clients can read attributes even when nothing is drawn.
- (1) is visible on screen anyway once drawn; canonically Nen users see aura. (2) is coarse. Exact mastery, the output floor and the reopen delay stay owner-only.

### d.3 Options (you decide)
**Who sees whose aura**
- **A. Only awakened viewers (recommended default).** A viewer who is not NEN_AWAKENED sees no aura of others (canon: they feel Ren pressure instead, which already exists). Rule on the client: `ClientState.Profile.State == NEN_AWAKENED`. `Config.Ui.Aura.VisibleTo = "Awakened"`, switchable to `"Everyone"` for testing.
- B. Everyone sees every aura (simplest; less canon; unawakened testers see more).
- C. Awakened viewers see it; unawakened viewers see only a faint Ren flare at high output (a "felt" cue). More work, more tuning.

**Own refinement on your own character**
- **Same tier as others (recommended):** consistent, no hidden information on screen.
- Continuous from your exact mastery: you see progress between tiers, but your screen and others' screens differ.

**Mastery bands**
- **4 tiers (recommended)**, or 3 (less information, bigger visual jumps), or 6 aligned with half the star tiers (more information).

---

## e) Zetsu semi-invisibility (client presentation)

### e.1 Building blocks (all local to each viewer's client, nothing replicates)
| Piece | How | Default |
|---|---|---|
| Body fade | `LocalTransparencyModifier` on every `BasePart` of the character and its accessories (and the face `Decal`), updated on `DescendantAdded` | Others: 0.7 (semi-invisible, still readable at close range) |
| Shadow | `CastShadow = false` on those parts on that client, restored on exit | On |
| Name and health | `Humanoid.DisplayDistanceType = None` on that client; `GuardBar` hidden | On |
| Aura | All aura layers already off (Zetsu is exclusive with every aura technique) | — |
| Shimmer | A few very faint distortion-like particles at the silhouette | **Off** (it would reveal the user; available as an option) |
| Distance | Beyond `Zetsu.FullHideDistance` (proposal 60 studs) fade to 0.9 | On |

### e.2 Own view vs others' view
- **The Zetsu user** sees their own body at **0.35** (`Zetsu.SelfTransparency`) so the camera stays usable and aiming is easy, plus a subtle desaturation of the screen edges (`ColorCorrection` vignette, not a body effect). The existing purple technique slot and reopen bar stay.
- Roblox's camera scripts already set `LocalTransparencyModifier` on the local character when zoomed in. `ZetsuFx` must not fight them: it runs after the camera (`BindToRenderStep` at camera priority + 1) and applies `max(cameraValue, zetsuValue)`.

### e.3 Gyo, NPCs, exploits
- **Gyo (later):** `ZetsuFx` asks a `ViewerRules` function "how much does the local viewer see through Zetsu?". Today it returns "not at all". When Gyo exists, a local viewer with Gyo Active gets `Zetsu.GyoTransparency` (proposal 0.25) instead of 0.7. Gyo's state is the viewer's own `Techniques` sync, so nothing new is published.
- **NPC detection (later):** decided **only on the server** from `TechniqueService.IsActive(entity, "Zetsu")` with Config ranges. The visual never feeds detection.
- **Exploit clients can ignore the fade** and see the Zetsu user fully. Real invisibility per viewer is impossible in Roblox without hiding the character from replication. **Recommendation: accept it**, and keep every real advantage of Zetsu (NPC and En detection) server-side. Your decision.

### e.4 Timing tied to the lifecycle
- **Activating** (0.6–1.5 s): nothing for others (not published). The Zetsu user's own view may start fading during activation (owner-only sync) — default **no**, keep it simple and identical.
- **Active:** fade to the target over `Zetsu.FadeInSeconds` (0.6 s).
- **End** (any reason, also a hit cancel): the server ends Zetsu at once; the client fades back over `Zetsu.FadeOutSeconds` (0.8 s). The **node reopen period** (1.2–2.5 s) is owner-only today; tying the fade to it would mean publishing the reopen time (it reveals a mastery band). Default: fixed fade, not published.
- Optional, your choice: Zetsu mastery could make the fade stronger (beginner 0.6, master 0.85). Default: **same look at every tier** (the brief asked for mastery looks only on Ten and Ren).

---

## f) Budget, culling, low graphics, measurement

### f.1 Budget per character (proposal; differs from §g's "6 emitters" because surface emission must be per body part to hug the skin)
| Item | Cap |
|---|---|
| Emitters | **≤ 14**: skin on 11 parts (Head, UpperTorso, LowerTorso, upper and lower arms and legs; hands and feet share their lower limb's), 1 leak, 2 flare. Created once, pooled |
| Spawn rate (all layers) | Ten master ≤ 50/s, Ten beginner ≤ 90/s, Ren master @100% ≤ 110/s, Ren beginner @100% ≤ 160/s |
| Alive particles (rate × life) | ≤ 200 per character |
| Scene | At most **6 characters** at full detail (the nearest), **800** alive aura particles total |
| Update | One Heartbeat pass at 15 Hz on the visible set; target cost ≤ 0.3 ms per frame for 6 characters |

### f.2 Distance culling (`Config.Ui.Aura.Lod`)
- 0–40 studs: full.
- 40–100: skin rate × 0.5, no leaks, no flicker noise.
- 100–150: Ren flare only, rate × 0.3; Ten off.
- Beyond 150 (the combat cull distance): nothing.

### f.3 Low-graphics mode
- A Settings-tab option **"Aura effects: Full / Reduced / Off"** (default Full), saved like the other menu settings.
- `Reduced` = the 40–100 LOD everywhere. Also used automatically when `UserGameSettings().SavedQualityLevel` is 1–3. "Automatic" (0) cannot be read as a level, so it counts as Full.
- Zetsu's fade stays in every mode (it is cheap and it carries information).

### f.4 Measurement plan
| What | How | Where |
|---|---|---|
| Emitter count, configured rates, estimated alive particles | Client-VM script sums `Rate × Lifetime` per character | MCP, Tested values |
| Our update cost | `os.clock()` around the Heartbeat pass, averaged over 600 frames | MCP |
| Frame time with 1, 4, 8 aura characters at 10 / 40 / 100 studs | Dummies with test attributes; `RenderStepped` delta averaged over 10 s; on vs off | MCP (desktop GPU only, so it is a relative number) |
| Visual checks | Screenshots of 4 dummies side by side at tiers 0–3, Ren at 25/50/75/100 %, Zetsu at near and far | MCP |
| Real low-end cost | You play on a phone (Roblox menu → Settings → Performance Stats) with 4+ auras on, and report FPS | **Needs a real device**; MCP cannot emulate one |

---

## g) Reference pictures and videos: what I need from you

**For each of Ten, Ren and Zetsu, ideally:**
- [ ] **Beginner** and **master** (or "the look I want" if only one): at least one picture each.
- [ ] **Angle:** front and side; one **close-up** (upper body) and one **at a distance** (whole body, ~20 studs feel).
- [ ] **Colour:** the hue you want as the default aura colour (a picture, a hex code, or "like this one").
- [ ] **Speed:** a video or a description: slow drifting / fast licking flames / pulsing.
- [ ] **Size:** how far from the body (thin skin, a hand's width, a full flame), how tall above the head for Ren.
- [ ] **Start and stop:** does it burst on, grow, or fade in? Does it snap off or die down?
- [ ] **What you dislike** in the references (so I do not copy it).
- **Ren only:** the look at low output (25 %) versus full output (100 %), if your references show it.
- **Zetsu only:** how visible the user should be to others (barely, half, a ghost), and on your own screen.

**How I use them:** pictures are read directly (PNG/JPG). Videos: you put them in `art/vfx/references/<technique>/` (or tell me the path); headless Blender extracts frames (for example every 4th frame, plus a contact sheet) into the scratchpad; I compare my Studio screenshots with them at the same angle and distance. Reference files are not committed unless you want them in git (they may be copyrighted; I suggest a `.gitignore` entry for `art/vfx/references/`).

---

## h) Phased build plan

Each phase ends with screenshots and measured values in [[ProjectStatusArchive]], and needs your go-ahead to start.

| Phase | What | Test | Suggested model / effort |
|---|---|---|---|
| **0. Tooling** | `tools/vfx/extract_frames.py`; `Workspace.VfxLab` (Edit only, not shipped); extract frames of your videos | Frames read | Sonnet, low |
| **1. Public state** | `NenPresence` + `Mastery.GetRefinement` / `GetPublicTier`; no visuals | Server suite: attribute value for every lifecycle path (activate, complete, cancel, end, death, Zetsu exclusivity, tier crossing, output steps); no exact mastery anywhere public; existing suites unchanged | Opus, medium |
| **2. Ten** | `AuraFx` skeleton, pooled emitters, skin + leak layers, refinement lerp, tier tween, built-in textures | Screenshots of 4 dummies at tiers 0–3, moving and still; emitter counts; 0 `Highlight`/`PointLight` | Opus, high (design-heavy) |
| **3. Ren** | Flare layer, output scaling, ramp tween, Ten+Ren merge | Screenshots at 25/50/75/100 % × beginner/master; tween has no pop (sampled values) | Opus, high |
| **4. Zetsu** | `ZetsuFx`: fade, shadows, name, own view, camera priority, `ViewerRules` stub | Screenshots own view / other view, near / far; transparency values sampled during fade-in, cancel and end | Opus, medium |
| **5. Textures** | Blender sprite sheets from your references; upload (route chosen by you, asked first) | Side-by-side with references; published-game load check | Opus, high |
| **6. Performance** | LOD, nearest-6 limit, Settings option, low-quality detection | §f.4 measurements; your phone test | Sonnet, medium |
| **7. Approval** | Your review, tuning in Config only; colour change test (one setting) | Your approval | — |

### Open questions (recommended default first)
1. Who sees aura: **only awakened viewers** / everyone / awakened + a faint felt cue for others (§d.3).
2. Your own refinement: **same public tier as others** / continuous.
3. Number of public tiers: **4** / 3 / 6.
4. Publishing Zetsu as active: **yes, needed for the fade** / no (then Zetsu has no visible effect for others).
5. Exploit clients ignoring the Zetsu fade: **accepted, real advantages stay server-side** / not accepted (then Zetsu visibility must change design).
6. Ren ramp visual: **client tween** / server fires each ramp step.
7. Texture upload route: **Studio `upload_image` (no API key)** / Open Cloud with `ROBLOX_API_KEY`. Either one only after I ask you.
8. Zetsu strength by mastery: **no (same look)** / yes.
9. Default aura colour: **from your references** (placeholder: a pale blue `Color3.fromRGB(150, 215, 255)`, the current UI aura colour).
10. Budget numbers of §f: **accept as a starting point, measured in phase 6** / give your own.
