# THE ETERNAL SAKURA REALM — Phase 1 Development Assessment

**Project:** The Eternal Sakura Realm (Godot 4.7 fork of fellowgeek/museum-of-u)
**Assessed:** 2026-11-28, work copy at the v5.4 state (video TVs + TV Room +
Japanese theme + butterflies + GLB characters + Japanese graphics upgrade).
**Basis:** the files actually in this repo — `project.godot`, the 5 scenes,
the 56 scripts, `MANIFEST.md`, `docs/CHARACTER_AND_MAP.md`,
`docs/GLB_CHARACTERS.md`, `docs/JAPANESE_GRAPHICS.md` — read directly, not
guessed. Headless Godot 4.7 runs verify behaviour by numbers only; how
things LOOK still needs Pro's visual playtest on Kali (see §12).

**Private two-person rule (governing):** single-player only. No
multiplayer, no networking of any kind — none exists in the repo (a code
search for multiplayer/ENet/WebSocket/RPC/HTTP clients finds nothing but
one false-positive word). One active player at a time. Two local profiles
(Profile 1 / Profile 2) are **Phase 8 work — not built yet** (see §9 and
§11). The entrance companion (the unchosen character standing at the
entrance) is an **NPC companion, not a second player — preserved as-is**;
each profile simply plays one character. No conflict with the private
vision was found.

## 1. Godot version

- **Working and must be preserved.** Godot **4.7**, Forward Plus renderer
  (`config/features = ["4.7", "Forward Plus"]`, `config_version=5`),
  viewport 1600×900 with a 1920×1080 window override. Export templates
  4.7 installed; a Linux export preset (preset.2, x86_64) was added in
  v5.3 and a full headless Linux export was verified on 2026-11-27.
  The repo ships macOS + Windows presets as well.

## 2. Scene structure

- **Working and must be preserved.** 5 scenes, all small and purposeful:
  `scenes/museum/museum.tscn` (world, Sun, ChunkManager, Player),
  `scenes/player/player.tscn`, `scenes/props/door.tscn`,
  `scenes/props/flashlight.tscn`, `scenes/ui/application.tscn`.
  Wings are **not scenes** — they are built at runtime by
  `gallery_builder.gd` from a seeded `GalleryPlan` and merged into
  per-material meshes by `museum_geometry.gd`. That architecture is the
  reason the museum can show any photo folder as endless wings, and it
  must not be replaced by hand-built scenes.
- **Working but needs improvement.** There is no scene (or plan) for a
  second floor, a staircase, an elevator, an atrium, or any special room
  yet — the whole museum is one flat floor of wings. That is Phase 2/3/5
  work, not a defect in what exists.

## 3. Scripts

- **Working and must be preserved.** 56 GDScript files, organised by
  area: `scripts/museum/` (11: plan, builder, geometry, manager, world,
  TV, theme, facilities, effects, photo library/folders, doors, map,
  outdoor garden/terrain/plan, grasses, planting, audio),
  `scripts/player/` (10: player, character data/models, GLB driver,
  walk cycle, emotes, painting view, video panel, controls guide, HUD
  buttons, input router), `scripts/animals/` (3: Shiba, butterflies,
  garden animals), `scripts/saves/` (3), `scripts/session/` (2),
  `scripts/settings/` (4), `scripts/ui/` (4), `scripts/vr/` (6),
  `scripts/diagnostics/` (3), `scripts/props/` (1).
- **Working but needs improvement.** The museum scripts are large
  (`gallery_builder.gd` ~900 lines, `player.gd` ~800 lines) and the
  player wires many features directly; new phases should add new files
  rather than grow these two further (the v5.x pattern: one RefCounted
  driver per feature, e.g. `glb_character.gd`, `video_panel.gd`).

## 4. Player controller

- **Working and must be preserved.** `player.gd` (CharacterBody3D):
  WASD camera-relative movement, Shift sprint, Space jump, C/Ctrl
  crouch, F flashlight, mouse orbit; **third-person default** (SpringArm3D
  boom 3.4 m) with **V toggling first person**; the avatar turns to face
  the movement direction; real walk cycle (`walk_cycle.gd`: legs swing
  from hip pivots, arms opposite, body bob, phase tied to distance, no
  foot sliding) for the GDScript-built characters and clip-driven
  walking (`glb_character.gd`: walk 1.3032 m/s, run 2.9141 m/s, in
  place, no root motion) for the GLB characters; collision is real.
  Controller support exists via `input_router.gd`.
- **Working but needs improvement.** Sitting is visual-only (the
  collision capsule does not shrink). Stairs/slopes do not exist yet
  because the museum has no stairs — the controller has never been
  tested on them (Phase 2/3). Camera sensitivity and FOV are settings
  (`player.camera.sensitivity`, `player.camera.fov_degrees`) and work.

## 5. Input mappings

- **Working but needs improvement.** Only 9 actions live in the input
  map: `move_forward/back/left/right` (WASD), `sprint` (Shift),
  `crouch` (C), `jump` (Space), `open_map` (M), `toggle_camera_view`
  (V). Everything else is a **raw keycode in `player.gd._input`** and
  is not rebindable: **E** interact, **K** take/put-back a frame,
  **G** wave, **X** sit/stand, **R** photo pose, **I** inspect artwork,
  **F** flashlight, **Esc** close, wheel/+/- zoom in painting view.
  The full map today: WASD move, Shift sprint, Space jump, C/Ctrl
  crouch, F flashlight, E interact, M map, V first/third person, K
  take/put-back, G/X/R/I emotes, Esc/mouse release. A future input
  screen should move the raw keys into actions; nothing is broken, so
  do not churn the mappings without a reason (spec §13).

## 6. 3D environments

- **Working and must be preserved.** The procedural museum:
  seeded `GalleryPlan` (rooms 0–9 + annex rooms + TV Room, portals,
  photo slots), `GalleryBuilder` (merged per-material geometry,
  exhibits, benches, doors, TVs, TV Room), `MuseumGeometry`
  (SurfaceTool meshes, world-based UVs), `ChunkManager` (wing loading/
  unloading, rebase, safe-spawn and floor-raycast teleport), plus an
  outdoor woodland/garden (`outdoor_garden/terrain/plan`, birch trees,
  grasses). Photos read in place from `~/Museum of U` (259 photos,
  ~28/wing, endless wings, subfolders = albums, 64 MB / 64 MP per
  photo). The v5.4 Japanese layer adds: cedar wainscot + plaster
  walls, wood plank / tatami / stone floors, wood ceilings, vermilion
  torii, shoji, lanterns, cherry blossom, bamboo, koi pond + zen
  garden, reception counter, bonsai, TV-room lounge — see
  `docs/JAPANESE_GRAPHICS.md`.
- **Incomplete.** One flat floor only. No Eternal Gate entrance sequence
  (the torii stands inside the Arrival Gallery), no central atrium /
  Heart of Sakura tree, no five themed floors, no special rooms
  (sakura tunnel, infinity mirror, underwater, secret library,
  festival realm, mountain observation). That is Phases 2/3/5.
- **Missing.** Stairs + working elevators (spec §4), navigation arrows
  (spec §7.5 — no destination-arrow system exists; the only "arrow"
  matches in the code are layout markers), secret rooms (no "secret"
  concept exists in the code at all), collectibles, photography mode.

## 7. Character assets

- **Working and must be preserved.** Male + female GLB characters
  (CharacterCreator CC0-1.0 exports, 53-bone skeletons, 12 clips:
  idle variants, walk, walk_back, run, strafe, jump, land, fall;
  baked from the raw files because Godot 4.7 rejects
  `KHR_mesh_quantization`; see `docs/GLB_CHARACTERS.md`). Heights
  1.78 / 1.68 m. The GDScript-built detailed characters (v5 faces,
  hair, hands with fingers, jackets/dresses, v6 PUBG-like proportions:
  head 1/7.5, legs 50% of height) remain as the **fallback** when the
  GLBs are absent — delete the two `.glb` files **and** their
  `.glb.import` files to get them back. Character select ("Who are
  you?") on New Visit and mid-visit, with turning 3D previews.
- **Working but needs improvement.** The GLB characters have one outfit
  each (male jacket/tshirt/jeans, female dress), no kimono/yukata/
  formal/seasonal options, no appearance customisation. Emotes
  (G wave, X sit, R photo pose, I inspect) are bone poses on the GLB
  rig and pivot poses on the built rig. The spec's full animation set
  (turning, picking up frames, taking photographs, petting the dog)
  is partly covered: wave/sit/photo/inspect exist; frame pickup and
  dog-petting are separate systems that work.
- **Incomplete — the Shiba.** Momo is still the GDScript-built dog
  (orange/cream, pointed ears, 3-segment curled tail, diagonal trot,
  states idle/wander/sit/sleep/petted/follow, E pets within 2.2 m with
  line of sight). The realistic rigged Shiba from the model pack
  (Quaternius, 24 clips) **cannot ship in the public repo**: Quaternius
  published the "Quaternius Asset License v1.0" on 2026-08-28, which
  permits use in a product but forbids redistributing the asset files
  themselves — and the pack's files were downloaded after that date.
  The same block covers the Quaternius deer / fox / cat. No clean-
  licence rigged Shiba has been found yet; Momo stays until one is.
  (Full evidence in `docs/JAPANESE_GRAPHICS.md` § Licence.)

## 8. Materials and shaders

- **Working and must be preserved.** PBR throughout: plaster/oak/
  marble/service-tile/birch/water/woodland shaders, plus the new
  `museum_japanese_pbr.gdshader` (world/wing-local UV projection,
  albedo + roughness maps, daylight-pool uniforms). Real PBR texture
  sets: tatami, Japanese cedar planks, wood floor, sand (Poly Haven,
  CC0). GLB textures are extracted by the editor import.
- **Working but needs improvement.** No normal maps on the Japanese
  PBR shader (the wall/floor overlays are BoxMeshes with no reliable
  tangents — albedo + roughness only, by design). No cel/toon shading
  ships: a scratch test proved a 4-band cel shader compiles and runs
  on merged meshes and GLB meshes, but a partial cel look (wall
  shaders cel, GLB StandardMaterial3D cel, photo prints unshaded, TV
  SubViewports untouched) would read as a bug, not a style, and Godot
  has no EdgesGeometry for outlines — so the build keeps standard PBR
  + warm lighting (OpenHome3D's warm hemisphere + sun, ported). See
  `docs/JAPANESE_GRAPHICS.md` § Cel shading.

## 9. Lighting and rendering

- **Working and must be preserved.** `museum_world.gd`: PanoramaSky
  (autumn_park_4k.hdr, energy 0.62), warm cream ambient (`f2e6d2`,
  0.30 — warmed in v5.4 from the old cool blue-grey), filmic
  tonemapping, exposure 1.02, SSAO on. `museum_effects.gd`: fog
  (density 0.0008, toggleable), sun shadows toggleable (with a
  shadowless daylight-pool fallback when off), sun energy 1.28/0.34.
  Warm sun tint (`ffe3c0`) when the Japanese theme is on; warm
  OmniLights on every lantern. **Graphics quality presets exist:**
  Low / Medium / High (render scale, MSAA, FXAA, mesh LOD threshold,
  SSAO, fog, shadows) via `SettingsLoader.PRESETS` + `--quality`.
- **Working but needs improvement.** No Ultra tier (spec wants
  Low–Ultra). No bloom/glow, no volumetric fog (explicitly off), no
  baked LightmapGI, no LOD/occlusion culling beyond the mesh LOD
  threshold setting. Lighting is one setup everywhere — the spec
  wants per-realm lighting (entrance, atrium, galleries, garden,
  underwater, library, celestial), which comes with Phases 2/3/5.
  No day/night cycle, no weather, no seasons (all missing, Phase 7).

## 10. User interface

- **Working and must be preserved.** `application.gd`: main menu
  ("Museum of U"), New Visit ("Who are you?" with 3D previews),
  pause menu, exit menu, Saved Games menu (10 slots, thumbnails,
  revisions, delete), settings pages (Graphics/Display/Audio/Player
  tabs; FOV, mouse sensitivity, invert Y, head bob, render scale,
  MSAA, FXAA, VSync, FPS cap, resolution, window mode, shadows, SSAO,
  fog, audio gains/mutes). In-game: controls hint, stacked prompts
  (door / view / take / dog / TV), painting info panel (real catalog
  data only: title = file name, album = folder, pixel size — never
  invented artist/year/description), video panel (Play/Pause, Restart,
  volume 0–100%, Close), teleport map, MAP + CHARACTER HUD buttons.
- **Working but needs improvement — compactness.** The spec demands
  ~30–36 px controls. Today the menu buttons are 48 px minimum
  height and the HUD MAP/CHARACTER buttons are 150×56 / 210×56.
  Only the video panel (~32 px buttons) meets the compact rule.
  Shrinking the menu/HUD buttons is Phase 8 work; do not restyle the
  whole UI in Phase 1.
- **Missing.** Floor selection, inventory, exhibit information beyond
  the painting panel, photography controls, graphics settings in the
  pause menu beyond the existing settings page, a save/continue flow
  for profiles (see §11).

## 11. Interaction system

- **Working and must be preserved.** The E-priority chain
  (`player.gd`): painting open → E closes it; video panel open → E
  closes it; else dog (2.2 m + line of sight) > painting view > TV
  panel > door. Frame pickup (K, single press, standing still near a
  frame; press again at the home slot to put it back; switching
  character auto-returns a held frame). Painting view (E: 0.6 s camera
  tween, mouse look clamped, wheel/+/- zoom 0.6–3.0 m, avatar hidden,
  ESC/E closes). Emotes (G/X/R/I). Teleport map (M + MAP button).
  Prompts stack with a 10 px gap and never overlap.
- **Incomplete.** Paintings are viewed, not yet "living" — no animated
  version of any painting (spec §4.4 / §7.2). No artifact inspection
  beyond frames, no collectibles, no secret-room mechanisms, no
  photography mode, no directional arrows (see §6).

## 12. Teleportation

- **Working and must be preserved.** `teleport_map.gd` + 
  `museum_manager.teleport_player_to()`: every room in the current
  wing as a clickable button (including the annex rooms, Plant Room,
  Pipe Passage and the TV Room), floor raycast before moving so the
  player never lands in a wall or an exhibit, rebase shifts the
  companion and the dog with the wings. MAP button + M key open the
  same map.
- **Incomplete.** Single floor only — no floor selector, no garden/
  celestial/special-room destinations (they do not exist yet). That
  is Phases 2/3/5/6.

## 13. Media playback

- **Working and must be preserved.** `museum_tv.gd`: 1.6×0.9 m
  screens (2.4×1.35 m main screen in the TV Room) via a 640×360
  SubViewport + ViewportTexture, so one display path serves both
  modes. With a configured `.ogv` it plays through VideoStreamPlayer
  (auto-play, loop); with none — the repo ships no video files — it
  runs a photo slideshow of the wing's own photos (new photo every
  5 s, title card), so the screen is never black. `video_panel.gd`:
  Play/Pause, Restart, volume, Close; ESC/E closes; movement frozen
  while open. Per-TV sources (two different `.ogv` files play two
  different videos — verified).
- **Working but needs improvement.** Godot 4.7 plays **Ogg Theora
  (.ogv) only — .mp4 cannot play** (convert with
  `ffmpeg -i in.mp4 -c:v libtheora -c:a libvorbis out.ogv`, drop in
  `res://videos/`, set the path in `gallery_builder.gd`). No
  fullscreen-style viewing, no stop button (pause + restart only),
  no playlist. TV Room TVs: 4 (main + 3 wall); wall TVs: Reception,
  Sculpture Hall, Garden Lounge (Cross Gallery has no valid wall
  spot — probe-proven).

## 14. Save / load

- **Working and must be preserved.** A real, validated save system
  exists and is wired into the UI: `save_store.gd` (10 slots,
  validated revisions, 2 MiB cap, read-back verification,
  `user://saves`), `run_bookmark.gd` (captures pose + settings + seed
  + generation id + interaction journal), `interaction_journal.gd`
  (sparse latest-state changes, 30 min retention, 4096 records),
  `run_memory.gd`, `preferences.json`, `character.json` (the
  male/female choice, `user://character.json`). Main menu → Saved
  Games → resume / manage / delete; pause menu → save.
- **Incomplete — the two-profile design (Phase 8, not built now).**
  Saves are per-run slots shared by both characters; the character
  choice is a **single global file**, not per profile; there are no
  collectibles, discovered rooms, or photography collections to save
  yet, because those features do not exist. **Design for Phase 8:**
  two local profile save slots (`user://profiles/profile_1/` and
  `user://profiles/profile_2/`, or a `profile` field on the existing
  save slots), each holding its own character choice, outfit
  preferences, discovered rooms, collected artifacts, photography
  collection and settings; profile switching from the main menu;
  one active player at a time; no accounts, no network, no
  analytics. Do not build it in Phase 1.

## 15. Audio

- **Working but needs improvement.** Outdoor ambience layers
  (`outdoor_audio.gd`): birds + insects from `third_party_assets`
  or the bundled `woodland_birds.ogg`, location-gained, with a music
  bus (`audio.music`, gain −13.98 dB default) and footsteps/impacts
  buses — all with gains and mutes in settings. No composed music
  track ships in the repo, no per-realm themes, no water/wind/rain
  layers, no wooden-floor footstep variation. Sound design is Phase 7
  work; nothing here is broken.

## 16. VR and diagnostics

- **Working and must be preserved.** Full VR support
  (`vr_game/rig/hand/menu/loading/performance.gd`): the avatar hides
  in VR, the companion stays visible, HUD buttons hide in VR. A
  diagnostics overlay + bug-report + developer-capture system exists
  (`scripts/diagnostics/`). **Note:** X was the diagnostics-overlay
  keyboard toggle; X now sits the character instead, and the overlay
  is on the controller debug button — the controls hint says so.

## 17. Performance

- **Working but needs improvement.** Merged per-material wing meshes
  (one draw surface per material), reused materials, no per-room
  unique heavy textures. No LOD system beyond the `render.mesh_lod_threshold`
  setting, no occlusion culling, no baked lighting, SSAO on by
  default. The heaviest single assets are the bonsai (74,798 tris,
  used once) and the couch (4.05 MB texture). Nothing measured here
  is a performance problem yet — frame-rate testing on real hardware
  is Phase 10 work. The spec's Low–Ultra scaling exists as
  Low/Medium/High (no Ultra).

## 18. What is broken (honest list)

1. **Nothing in the game logic is known-broken at v5.4.** All
   headless suites pass in the validate copy (see §19).
2. **Test-expectation drift, not game bugs:** the old
   `test_japanese_theme.gd` has 3 failing checks — wood-floor
   overlays (removed: floors are real now) and the TV Room tatami
   field (removed: the floor itself is tatami now). The new
   `test_japanese_graphics.gd` supersedes those checks.
3. **Two known test-environment flakes (pre-existing, not
   regressions):** the dog suite's pet-prompt cluster can fail when
   the random dog placement puts the line-of-sight ray through a
   wall (it fails identically in a pristine control copy), and the
   trot check aliases in headless sampling.
4. **Licence exposure — now contained, read this:** the v5.4 build
   contains **no** Quaternius files. The separate research pack
   (`~/workspace/mou-model-pack/`) still holds Quaternius GLBs and
   must not be copied into the repo as-is. See
   `docs/JAPANESE_GRAPHICS.md` § Licence.
5. **Everything visual is unverified by eye.** Headless Godot cannot
   render: TPP framing, character faces and garment clipping, the
   koi water level (0.17 m is a guess), the TV bezel front side, the
   couch facing, the bonsai placement, the counter sightline, the
   duck's float height, the kingfisher's colours. Pro's playtest on
   Kali is the only verification for these (Phase 10).

## 19. Verification at v5.4 (headless, Godot 4.7, validate copy)

- `test_japanese_graphics.gd` (new): **66/66 ALL PASS**.
- Regressions, choice=female, 0 script errors:
  `test_tv` 81/81, `test_glb` 73/73, `test_v4` 55/55 (fallback mode:
  GLBs + `.import` files removed), `test_emotes` ALL PASS (fallback),
  `test_dog` 44/44, `test_painting` 45/45, `test_v3` 31/31,
  `test_japanese_theme` 28/31 (the 3 failures are the superseded
  checks in §18.2). `test_cel.gd` (scratch, not shipped): cel shading
  compiles and runs — look not judged.
- `--check-only` clean on all touched scripts; full `--import` 0 errors.

## 20. Roadmap (phases, from the master spec — Phase 1 is this document)

- **Phase 1 (this run) — analysis + visual foundation: DONE.**
  Assessment (this file), art direction + palette (§21), lighting
  standards (§22), Japanese graphics upgrade (v5.4), model search
  (home + animals + butterflies).
- **Phase 2 — entrance + central atrium.** Eternal Gate sequence,
  main staircase, Heart of Sakura tree + circular pond, navigation
  connections. Needs: a second vertical level (the atrium connects
  floors), stairs in the player controller (untested today).
- **Phase 3 — five themed floors.** Ancient Japan, Living Art,
  Enchanted Traditions, Enchanted Garden, Celestial Fantasy Realm —
  each its own plan/builder variant with its own identity; the
  single-floor teleport map gains a floor selector.
- **Phase 4 — characters.** Male, then female, then Shiba — in that
  order. Outfits (kimono/yukata/formal/seasonal), full animation set,
  and a clean-licence rigged Shiba (the Quaternius one is blocked).
- **Phase 5 — special environments.** Sakura tunnel, infinity mirror
  room, underwater exhibition, secret library, festival realm,
  mountain observation room.
- **Phase 6 — interactive features.** Living paintings (animated
  versions), directional arrows, secret rooms, collectibles +
  inventory, photography mode, artifact inspection.
- **Phase 7 — living world.** Dynamic weather, four seasons, day/night,
  moving vegetation, animal AI (Shiba behaviour, garden animals
  wandering), environmental sound + per-realm music.
- **Phase 8 — interface + save system.** Compact 30–36 px UI pass,
  character selection + outfits, inventory, map + floor selection,
  settings that actually work, **two local profiles** (design in
  §14), Low–Ultra (add the Ultra tier).
- **Phase 9 — visual polish.** Per-realm lighting, reflections, water,
  shadows, particles, camera composition, character quality fixes.
- **Phase 10 — QA.** Full playtest on Kali, performance on real
  hardware, all critical tests passing, known issues recorded
  honestly. Do not declare the project finished until then.

## 21. Art direction (locked for the whole project)

Japanese fantasy, one consistent visual language: traditional temples,
wooden corridors, shoji, tatami, stone lanterns, sakura, koi ponds,
zen gardens, floating fantasy architecture — **no sci-fi, no medieval
European castles, no unrelated fantasy mixing**. Palette: sakura pink,
soft ivory, natural wood brown, warm gold, deep midnight blue, jade
green, misty lavender, crystal cyan. Gold and bright magic used
**selectively** — not every object glows. Every major room has its
own identity; no repetitive rooms with different coloured lights.

## 22. Lighting standards (locked)

Warm sun (tint `ffe3c0`), warm cream ambient (`f2e6d2`, 0.30),
filmic tonemapping, exposure 1.02, SSAO on, fog available, shadows
toggleable with a shadowless daylight-pool fallback. Lanterns are the
warm point lights (colour `1.0, 0.72, 0.42`). The TV Room is dimmer
and warmer than the galleries. New realms get their own lighting
setup in their phase — never copy-paste the gallery setup and change
only the colour.
