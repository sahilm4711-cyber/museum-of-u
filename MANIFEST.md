# Manifest — v4: real walk cycle + take a photo frame with one S press (on top of v3: on-screen MAP + CHARACTER buttons; v2: third-person character select + entrance companion + teleport map)

Work copy: this folder. Pristine original: `~/workspace/museum-of-u-source`
(do not modify). Fork: `sahilm4711-cyber/museum-of-u`, v1 pushed as commit
`4c148a3` ("Add male/female character select and teleport map"), v2 as
`8b7eda7`, v3 as `0335af8` ("On-screen MAP and CHARACTER buttons").
**V4 is NOT pushed yet** — it goes via the zip + git route from Pro's
Kali laptop (Muse's GitHub App cannot write to the fork, 403). All files
below are plain text. **No binary assets were produced:** the characters
are generated from GDScript code, so there is nothing extra to upload.

## What v4 changes over v3 (Pro, 2026-11-27: "better than last one, but
## make the character walk like real walking, step by step, don't walk
## like stuck legs; and add: walk up to a frame, press S, character takes
## the frame in hand")
##
## What v4.1 changes over v4 (Pro, 2026-11-27 21:50 IST: "change the key
## of taken frames and make the key (k)")
##
## The take-frame key is now **K, not S**. Press K once near a frame to
## take it; press K once more while holding it to set it back in the wall.
## S is free again — it only walks backwards. K is not bound to anything
## else in the game. Prompts, the on-screen controls hint and the docs all
## say K now. Verified Godot 4.7 headless: v4 test suite with K — ALL PASS
## for both choices (female + male), zero script errors.
##
## What v4.2 changes over v4.1 (Pro, 2026-11-27 22:30 IST: "add keys like
## without disturbing previous key like k only modified his animation or
## all stuff")
##
## Four NEW animation keys — no existing key touched, and K's handler,
## prompts and take/put-back behaviour are byte-identical:
##   G — wave (right arm up + wag, ~2 s, standing still; moving cancels)
##   X — sit / stand toggle (legs fold at hip pivots, body drops 0.42 m,
##       stays until X again, moving, or crouching)
##   R — photo pose (both arms up like holding a camera, ~1.5 s)
##   I — inspect artwork (only near a wall frame: turn to face it, lean
##       in 0.18 rad, ~3 s; far from any frame it does nothing)
## New `scripts/player/emotes.gd` (RefCounted, like walk_cycle.gd) owns
## the poses and blends them in/out; its step runs AFTER the walk cycle
## each physics frame, so moving hands the limbs straight back to the
## walk cycle. player.gd only gains the four key branches, a
## `_request_inspect()` helper, an emotes step call, and a cancel on
## character switch. Controls hint gains one line with the four keys.
## Known notes: (1) X was the diagnostics-overlay keyboard toggle
## (default on); the sit press is marked handled so the overlay does not
## flicker — the overlay is still on the controller debug button, and the
## hint line says so. (2) There is no head pivot in the GDScript models,
## so "head tilt" for inspect is a whole-body lean-in. (3) Sitting does
## not shrink the collision capsule (visual pose only). Verified Godot
## 4.7 headless: new test_emotes.gd — ALL PASS for both choices (female
## + male), zero script errors; K take/put-back and walking re-checked
## in the same run.
##
## What v4.3 changes over v4.2 (Pro, 2026-11-27 22:44 IST: Japanese
## Virtual Museum plan, stage after the emote keys — the Shiba Inu)
##
## Momo the Shiba Inu, a fully GDScript-built 3D dog (no binary assets):
## new `scripts/animals/shiba_inu.gd` (CharacterBody3D, ~0.45 m at the
## shoulder) — orange back, cream chest / muzzle / paws, pointed ears
## (PrismMesh), curled tail in three segments, four legs on pivots with
## a diagonal trot, floating name label "Momo", woven rest mat.
## States: idle (breathe + look around), wander (validated waypoints on
## the arrival-gallery floor: museum floor underneath + a clear straight
## path; forward raycast + stuck-recovery so it never walks through
## walls / furniture / paintings and never gets stuck), sit, sleep at
## the mat, petted (sit + fast wag + head tilt ~3 s), follow (~30 s at
## 1.2 m, ends if the player gets >20 m away — the dog never teleports
## after the player). No NavigationRegion3D exists in this project, so
## wandering uses waypoint validation + raycasts instead of
## NavigationAgent3D. Real collision (body box): walk around it, never
## through it. The manager spawns it at the mat off to the side of the
## entrance (`spawn_dog`, same pattern as `spawn_companion`, rebase
## shifts it with the wings); application.gd calls it on every new
## visit. player.gd: a small "E Pet dog" prompt (below the take prompt)
## and E priority — the dog wins E only within 2.2 m with line of
## sight; doors are unchanged everywhere else, and the door prompt hides
## while the dog prompt shows. No new key: E is reused. No change to K,
## the emotes, the map or the camera. Verified Godot 4.7 headless: new
## test_dog.gd — ALL PASS (44 checks, choice=female, zero script
## errors): dog spawns with all model parts + name label + mat, reaches
## 2 wander destinations inside its rectangle with legs trotting
## (max swing 0.37) and tail wagging (0.50), sit / sleep poses correct,
## "E Pet dog" prompt shows and the door prompt hides, one E press pets
## then follows (timer 29.5 s left), E far away does nothing, door E
## still opens, K take / put-back still works. v4 regression re-run
## (female) — ALL PASS, zero script errors. Test caught one real bug:
## the leg / head / tail pivots live under BodyPivot, but the code first
## looked them up on the model root — they were null, so the trot, wag
## and head-look silently never ran. Fixed to look them up under
## BodyPivot; the trot / wag checks above prove they run now. The test
## itself was also hardened: a phase advance can no longer sit inside
## the same frame-check block as an erroring line (a null head lookup
## stranded the first run in the sleep phase forever).
## (wing 0) — it does not follow the player to other wings. (2) Sitting
## / sleeping are body poses (the model pitches and lowers); the physics
## body stays upright. (3) No bark / eating / drinking / sound yet —
## states are idle / wander / sit / sleep / petted / follow.

- **Real walk cycle (the main fix):** new `scripts/player/walk_cycle.gd`
  drives the avatars step by step — legs swing alternately from hip
  pivots (±0.5 rad), arms swing opposite (±0.35 rad), the body bobs
  twice per stride (±0.035 m) and leans slightly forward while moving.
  The phase advances with the distance actually travelled (one step =
  one 0.7 m stride), so the feet plant and step instead of sliding.
  Stopping settles the legs back to neutral. To make the legs swing,
  `character_models.gd` now builds legs/arms on hip/shoulder pivots
  (same look: male teal shirt, female rose top + dress); the right arm
  also carries a `HandAnchor` at the hand. Imported `.glb` models have
  no pivots and are left alone (they keep their old behaviour).
- **Take a photo frame in hand — one S press:** walk up to a wall frame
  and the game shows "Press S to take this frame". Press **S once**
  while standing still and the nearest frame in reach is reparented to
  the character's right hand (scaled to ~0.35 so it is holdable, photo
  facing forward); the wall slot is left empty and the frame leaves the
  `photo_frames` group. Walk around with it — it stays in hand and the
  walk cycle keeps playing. Walk back to the empty slot ("Press S to
  put it back") and press **S once**: the frame goes back to its exact
  original spot on the wall. **S is also the backward key:** it only
  takes / puts back when standing still near a frame (or holding a frame
  near its home slot); while moving, S walks backwards as normal and
  never grabs a frame. Changing character while holding a frame puts
  the frame back first, so it is never lost.
- **Companion idle sway (bonus):** the entrance companion stands still
  but now breathes — a slow ±0.008 m bob and a tiny arm sway
  (`WalkCycle.idle()`, driven from `museum_manager.gd`).
- **Prompts + hint updated:** the on-screen prompt says "Press S to take
  this frame" / "Press S to put it back"; the controls hint lists
  `S, standing still near a frame: take it — press S again to put it back`.

## What v5.2 changes over v5.1 (Pro, 2026-11-27 23:48 IST: Japanese Virtual
## Museum plan, section 7 — video TVs)
##
## Three wall-mounted televisions, one per public wing room: Reception
## TV (Arrival Gallery, room 0), Sculpture Hall TV (room 1, the main
## gallery) and Garden Lounge TV (room 2). The Cross Gallery (room 3)
## gets no wall TV on purpose — its walls are lined with photo frames
## and its floor is crowded with exhibits, so no wall stretch passes
## the free-wall + clear-view checks. gallery_builder.gd installs them
## on real walls found from the plan boundaries — a wall stretch long
## enough for the 1.76 m TV, clear of photo frames (TV width + frame
## width + gap), with standing room and a clear view in front (same
## checks the photo slots use) and no partition between viewer and
## screen; the spot nearest the room centre wins, so the TV sits
## mid-wall. Each TV is a 1.6 x 0.9 m screen at 1.6 m centre height
## with a visible dark frame, facing into the room.
## New `scripts/museum/museum_tv.gd` owns each TV: a SubViewport
## (640x360) shown through a ViewportTexture on the screen quad, so
## one display path serves both modes. With a configured .ogv video
## present it plays through Godot 4.7's VideoStreamPlayer (auto-play,
## loop; `play()` takes no arguments in 4.7, restart is stop + play;
## `expand = true` fills the screen). With no video file configured
## or present — the repo ships none — it runs a slow slideshow of the
## photos hanging in that same wing (a new photo every 5 s, title card
## naming the photo and the room), collected lazily from the wing's
## photo frames so photos that finish decoding later appear on their
## own; a title card shows when the wing has no photos yet. The screen
## is never black. `set_video(path)` changes a TV's source at runtime
## and returns false (keeping the slideshow) when the file is missing
## or is not a playable .ogv — a non-.ogv path logs a warning, because
## Godot 4 plays Ogg Theora only; .mp4 cannot play. In slideshow mode
## the viewport only re-renders when the slide changes.
## New `scripts/player/video_panel.gd` (RefCounted, like painting_view)
## owns the compact control panel (Play/Pause, Restart, volume slider
## 0–100 %, Close; ~32 px buttons, Chrome-toolbar proportions):
## ESC or E or Close closes it, the mouse is free while it is open
## and locked again on close, and closing never stops the TV.
## player.gd wires it in: "E Watch video" prompt (below the dog prompt
## — the five prompts now stack door / view / take / dog / TV with a
## 10 px gap), a TV scan (2.6 m, facing, line-of-sight raycast, like
## the dog scan), input routing that owns all keys while the panel is
## open, movement/jump/crouch frozen while it is open, prompts hidden
## while it is open, and the panel closed on character switch.
## E-priority rule (E is shared): painting open → E closes it; video
## panel open → E closes it; else the dog wins E within 2.2 m with
## line of sight; else a wall frame in front opens the painting view;
## else a TV in front opens the video panel; else E opens/closes doors
## exactly as before. K take/put-back, emotes (G/X/R/I), map (M),
## camera toggle (V), dog petting, painting view and doors are
## untouched.
## Videos: Godot 4 plays Ogg Theora (.ogv) only. To put a video on a
## TV, convert it (`ffmpeg -i in.mp4 -c:v libtheora -c:a libvorbis
## out.ogv`), drop the .ogv in `res://videos/`, and set that TV's
## `video` path in gallery_builder.gd's install_tvs() specs.
## Verified Godot 4.7 headless: new test_tv.gd — ALL PASS (81/81
## checks, choice=female; zero script errors): TVs exist in the
## entrance + gallery wings facing into the room; each TV is playing
## (slideshow advancing); watch prompt near a TV and not far from one;
## E opens the panel, Pause pauses, Play resumes, Restart restarts,
## Volume changes the value, ESC closes; E priority holds (TV vs door,
## and painting view still works); K take-frame still works. v4
## regression re-run (female) — ALL PASS (55/55), zero script errors.
## Known limit: the screens have not been seen by eye (headless
## cannot render) — the slideshow framing and panel layout need Pro's
## playtest.

## What v5.2 adds: the TV Room (Pro, 2026-11-28 ~00:02 IST)
##
## A dedicated screening room, "TV Room", off the east side of the
## Arrival Gallery in wing 0 only. gallery_plan.gd adds it last in
## populate() (it takes the next free id — 7 without annexes, 10 with
## them — recorded in plan.tv_room_id; never hardcode the id, the
## annex block uses rooms[7] by index and portals is reassigned
## earlier, so a room added before the annex would be renamed and
## lose its entrance arch). It claims the free cells east of the
## Arrival Gallery (world x 6..15, z 0..6, 9x6 m, height 4.5 m;
## falls back to 6x6 m, then to no room if the cells are ever taken),
## with a 2.8 m walk-in arch in the shared wall with the Arrival
## Gallery at (6, 0, 3) — walk in from the entrance wing, no door.
## The teleport map lists it as a room button ("TV Room") and
## teleports the player to its centre.
## gallery_builder.gd install_tv_room() furnishes it: a large main
## screen on the east wall (same TV code at 1.5x scale, 2.4x1.35 m)
## plus three wall TVs (North 1, North 2, South), all facing into the
## room; two benches facing the main screen; one dim warm spot light.
## Every TV Room TV runs the same museum_tv slideshow (wing photos)
## until a video is configured for it, and the same video panel
## (E → Play/Pause, Restart, volume, ESC closes). Verified in
## test_tv.gd phase 9 (81/81 total): plan has a "TV Room", 4 TVs
## playing, main screen scale 1.5, map lists the button, teleport
## lands the player inside the room (x 6..15, z 0..6).

## What v5.2 adds: the Japanese theme, whole museum (Pro, 2026-11-28
## ~00:04 IST)
##
## New `scripts/museum/japanese_theme.gd` (one node per wing, single
## enable point `const ENABLED := true`; static apply(wing, plan,
## builder) called from gallery_builder.build() after geometry.build).
## Wing solid geometry is merged into per-material SurfaceTool meshes,
## so a true material swap of built floors/walls is impossible — the
## theme is overlays and mounted pieces, using the builder's existing
## oak material for wood. Entrance torii (vermilion pillars, dark
## caps/beams) at (0, 0, 8) on the Arrival Gallery walkway, just north
## of the spawn. Shoji panels (warm paper + oak lattice) — one per
## public room on the longest wall stretch free of frames/windows/
## archways. Warm wood floor overlays in every room (cut around each
## skylight so the daylight pool stays; TV Room skipped — fully
## tatami). Tatami mats (straw-green with dark borders) covering the
## TV Room floor plus one mat at the entrance (0, 0, 3). Paper lanterns
## (emissive paper + warm OmniLight3D each) along the entrance walkway
## and in the TV Room. Cherry blossom trees at the entrance
## (-4.5, 0, 2) and (4.5, 0, 2) and in the garden corner
## (-21.5, 0, 38.5). Bamboo planters along gallery walls. Koi pond +
## zen garden in the Garden Lounge SW corner: pond at (-21.2, 0, 40.3)
## with a stone rim, transparent water and 3 koi swimming slow circles
## (animated in _process); raked sand with 3 rocks at (-18, 0, 40.3).
## To reach it: walk through the Sculpture Hall into the Garden
## Lounge and look at its south-west corner. museum_manager.gd tints
## the Sun warm (Color "ffe3c0") when the theme is enabled. Nothing
## has collision and nothing blocks the player, the dog, doors or TVs.
## Verified Godot 4.7 headless: new test_japanese_theme.gd — ALL PASS
## (31/31 checks, choice=female; zero script errors): torii at the
## entrance in the Arrival Gallery; shoji 6 in wing 0 / 5 in wing 1;
## wood floors 23 / 22; lanterns 4 with emission on; tatami covers
## the TV Room; blossom 3, bamboo 3; one pond, 3 koi, all 3 moved in
## 3 s; sun tinted warm (1.0, 0.89, 0.75).

## What v5.2 adds: butterflies (Pro, 2026-11-28 ~00:05 IST)
##
## New `scripts/animals/butterflies.gd` (one flock node per wing,
## single enable point `const ENABLED := true`; static install(wing,
## plan) called from gallery_builder.build() after the theme). One
## butterfly per public room [0, 1, 2, 3] plus the TV Room (5 in wing
## 0, 4 in other wings) plus 2 extras — one near the entrance blossom
## (-4.5, 1.8, 2) and one near the garden corner (-20, 1.5, 40).
## Each is 3 meshes: a small dark body and two thin coloured wings on
## pivots that flap (pivot rotation.z ±sin(time x ~22–28 rad/s));
## colours cycle orange, blue, white, pink. Flight is a slow circle
## (0.25–0.4 rad/s, radius 1.2–2.2 m) plus a sine bob ±0.25 m, y
## clamped to [1.0, room height − 0.8], wandering inside the room's
## real largest rect so they never cross a wall in any variant. No
## collision, never despawn while their wing is loaded (they are wing
## children — the museum's chunk unload still applies when the player
## leaves the wing entirely), never block the player. Verified in
## test_japanese_theme.gd (31/31): 7 butterflies in wing 0, 6 in wing
## 1, in rooms 0/1/2/3 + TV Room, 4 colours, 6 of 7 moved in 3 s,
## wing pivots swept 1.80 rad.

## What v5.1 changes over v5 (Pro, 2026-11-27 23:34 IST: Japanese Virtual
## Museum plan, section 6 — interactive painting viewing)
##
## Walk up to any photo frame on the wall and the game shows **"E View
## painting"** (above the "Press K to take this frame" prompt — the four
## prompts now stack door / view / take / dog with a 10 px gap, so none
## overlap). Press **E** and a dedicated camera tweens (0.6 s) from the
## player's current camera to a spot facing the painting, framing it
## large on screen; the player's own avatar hides so it never stands
## between the camera and the painting. A panel at the bottom shows
## only real catalog data: the **title** (the photo file name), the
## **album** (its folder name) and the **pixel dimensions**. Artist,
## year and description are NOT shown — they are never invented for the
## visitor's personal photos; the catalog has no such data for them.
## While viewing: the mouse looks around the painting (orbit, clamped),
## the wheel (or + / -) zooms 0.6–3.0 m, and the player stands still —
## walking, jumping and crouching are ignored. **ESC or E** closes the
## view and tweens the camera back to exactly where it was. The frame
## never leaves the wall while viewing (viewing never takes it).
## E-priority rule (E is shared): painting open → E closes it; else the
## dog wins E within 2.2 m with line of sight; else a wall frame in
## front opens the view; else E opens/closes doors exactly as before.
## New `scripts/player/painting_view.gd` (RefCounted, like emotes.gd)
## owns the view camera, the orbit/zoom state, the 0.6 s smoothstep
## tweens and the info panel; player.gd only wires it in (prompt,
## interact() priority, input routing, movement freeze, step call).
## museum_manager.gd now stores the photo catalog entry on each frame
## as `photo_entry` metadata, so the panel never looks the library up.
## Verified Godot 4.7 headless: new test_painting.gd — ALL PASS (45
## checks, choice=female; ALL PASS, choice=male; zero script errors):
## prompt text/position, E opens the view, camera tween + panel title
## matches the file name, wheel zoom, mouse look, movement ignored,
## ESC closes and the camera returns (0.04 m off — the player settles
## 0.04 m onto the floor while standing), E far away does nothing,
## dog pet, door open, K take/put-back. v4 regression re-run (female)
## — ALL PASS, zero script errors. Known limit: the view has not been
## seen by eye (headless cannot render) — framing and panel layout
## need Pro's playtest.

## What v3 changes over v2 (Pro: "I didn't see the 3D character button,
## and I didn't see the map button — any room")

Pro was playing the v1 build, where the map only opened with the M key
(no visible button at all) and the character select only appeared on the
New Visit screen. v3 adds buttons you can SEE and tap while walking:

- **MAP button (top right of the HUD):** opens the exact same teleport
  map as the M key. The map already listed every room; v3 verifies it —
  all 10 rooms of the wing as clickable buttons, including the annex
  (Northlight Studio / Print Cabinet / Park Loggia), Plant Room and Pipe
  Passage. Tap any room to teleport there.
- **CHARACTER button (top right, next to MAP):** pauses the game and
  re-opens the "Who are you?" Male/Female select with the 3D previews.
  Picking the other character swaps the player to that character AND
  swaps the entrance companion to the other one (same spot), saves the
  choice, and Back to museum resumes.
- **Click to free the mouse:** the mouse is captured while walking, so a
  real click cannot reach a button straight away. The first left click
  frees the mouse (new behaviour in `player.gd`; clicking empty space
  locks it again). Then the buttons can be tapped. On a touch screen a
  tap lands on the button directly. The buttons hide themselves while
  the game is paused (map/menu/select open) and in VR (they are children
  of the player's $UI layer, which VR hides).
- **New Visit previews verified:** both 3D preview avatars exist, their
  SubViewports use `own_world_3d` (the v1 Godot 3 property bug stays
  fixed), and the previews rotate on the mid-visit select screen too.

## What v2 changes over v1

- **Third-person (PUBG-style) is now the default view.** The camera rides
  a spring arm behind the chosen character; the mouse orbits it, WASD
  moves relative to it, and the character turns to face the movement
  direction. **V** toggles third-person / first-person. In first-person
  the v1 behaviour is kept (head/hair hidden, body visible looking down).
- **"Who are you?" select.** The New visit screen is now titled
  "Who are you?" and the choice unmistakably picks who the player is.
- **Both characters are always in the museum.** Whichever character the
  player picks, the OTHER one stands at the entrance (facing the arriving
  player) and never moves — teleporting leaves it there, and rebase
  shifts it with the wings.
- **Bug fix from v1:** the character-card preview used the Godot 3
  property name `viewport.own_world`; it is `own_world_3d` in Godot 4,
  so the assignment failed at runtime. Fixed in `application.gd`.

## New files (v1)

| File | Size | What it does |
|---|---|---|
| `scripts/player/character_data.gd` | 1,096 B | Male/female choice, saved to `user://character.json`; v2 adds `other_choice()` (the character not picked) |
| `scripts/player/character_models.gd` | 9,406 B | Builds the male/female visitor avatars from primitives; uses `assets/models/characters/<gender>.glb` (or `.gltf`/`.obj`) if present, scaled to the right height with feet on the floor; v2 adds `show_all_parts()` and `set_cast_shadows()`; **v4: legs/arms hang from hip/shoulder pivots (`LegLeftPivot`, `LegRightPivot`, `ArmLeftPivot`, `ArmRightPivot`) so the walk cycle can swing them, and the right arm carries a `HandAnchor` at the hand for a taken frame (same look as before)** |
| `scripts/museum/teleport_map.gd` | 7,993 B | The M-key map screen: draws rooms from `GalleryPlan`, teleports on click, pauses the game while open (unchanged in v2 and v3; the v3 MAP button opens this same map) |
| `scripts/player/hud_buttons.gd` | ~2,900 B | **v3 NEW:** always-visible MAP + CHARACTER buttons on the in-game HUD (top right, below the controls hint), with a "Click once to free the mouse, then tap a button" hint; hides itself while the game is paused or in VR |
| `scripts/player/walk_cycle.gd` | ~3,500 B | **v4 NEW:** procedural walk cycle (legs swing, arms swing opposite, body bob, forward lean; phase advances with distance travelled so feet do not slide) + idle breathing sway for the companion |
| `docs/CHARACTER_AND_MAP.md` | ~9,500 B | Feature doc, makehuman-js upgrade path, how to test (updated for v2, v3 and v4) |

## Changed files

| File | Change |
|---|---|
| `scripts/player/player.gd` | v1: creates the avatar + map in `_ready`; M key toggles the map; avatar turns with the view and squashes when crouching; avatar hidden in VR. **v2: builds the third-person spring-arm camera in `_ready` (default view), `set_view_mode()` switches TPP/FPP (whole character visible in TPP, head/hair hidden in FPP, avatar shadows off in TPP so the head cannot block the flashlight), V key toggles the view, avatar faces the movement direction in TPP. v3: creates the HUD MAP/CHARACTER buttons in `_ready` (child of $UI); `switch_character()` rebuilds the avatar as another gender keeping the view mode; `open_character_select()` asks the Application to open the select; first left click while the mouse is captured frees the mouse so the HUD buttons can be tapped (clicking empty space locks it again). v4: drives the walk cycle every physics frame from the real travelled speed; S key takes / puts back a photo frame with ONE press (standing still near a frame, or holding one near its home slot — while moving, S walks backwards as normal); a "Press S to take this frame" / "Press S to put it back" prompt; switching character puts a held frame back first.** |
| `scripts/player/controls_guide.gd` | Hint text lists `M: Teleport map`; **v2 adds `V: First / third person`; v3 adds the MAP / CHARACTER buttons line and the click-to-free-mouse hint; v4 adds the S take-frame line** |
| `scripts/museum/museum_manager.gd` | v1: new public helpers `current_wing()`, `wing_origin_z()`, `wing_plan()`, `teleport_player_to()` (loads the destination wing, then raycasts the floor before moving the player). **v2: `spawn_companion()` places the other visitor at the entrance (floor + wall checks, fallbacks) and `rebase_if_needed()` shifts the companion with the wings. v3: `swap_companion()` swaps the entrance companion to another character, keeping it in exactly the same spot. v4: companion idle breathing sway in `_process` (via `WalkCycle.idle()`).** |
| `scripts/museum/gallery_builder.gd` | **v4: wall frames join the `photo_frames` group in `frame()`, so the player can find the nearest takeable frame (stored/leaning frames are excluded).** |
| `scripts/ui/application.gd` | v1: "New visit" page shows the male/female character cards with turning 3D previews; previews rotate in `_process`. **v2: page is titled "Who are you?", explains the other character waits at the entrance, spawns the companion in `start_run()` after the safe spawn is found, and fixes the preview `own_world_3d` property. v3: `open_character_select()` re-opens the "Who are you?" page mid-visit (pauses, Back to museum resumes); `_choose_character()` applies the swap mid-visit via `_apply_character_choice()`; previews rotate on the mid-visit screen too; the mid-visit flag is reset on resume / new visit / return to main menu.** |
| `project.godot` | v1: new input action `open_map` on the M key. **v2: new input action `toggle_camera_view` on the V key.** |

## Not changed

Photo loading (`photo_library.gd`, `photo_folders.gd`, `gallery_builder.gd`
photo slots), the `LICENSE` file, export presets, and all other gameplay
code. The game still reads photos from `~/Museum of U` exactly as before.
VR still hides the player avatar (the entrance companion stays visible).

## Verification (Godot 4.7 stable, headless, on this VM)

- Full project `--import`: **0 errors**. `--check-only` on all touched
  scripts: **clean**.
- `test_v4.gd` (museum scene, both choices): **55/55 PASS each** — walk
  cycle (legs swing ±0.50 rad alternately, arms ±0.35 rad opposite,
  body bob 0.035 m, phase advance 18.70 rad for 4.17 m travelled =
  exactly the distance / 0.7 m stride, so no foot sliding; legs return
  to neutral when stopped); one S press takes the frame at once (parent
  becomes the HandAnchor, wall slot empty); frame stays in hand while
  walking and legs keep stepping; S far from the wall and S while moving
  do nothing to the held frame; S still walks backwards (0.7 m back in
  the test); one S press near another frame while holding does nothing;
  one S press at the home slot puts the frame back at its exact original
  position; switching character auto-puts a held frame back; V toggle,
  M map, companion unmoved, idle sway range 0.0159 m.
- `test_v3.gd` re-run on the v4 code: **31/31 PASS** (MAP/CHARACTER
  buttons, map lists every room, annex teleport, M, V, companion).
- Test logs: `/tmp/mou-test-v4-female.log`, `/tmp/mou-test-v4-male.log`,
  `/tmp/mou-test-v3-on-v4.log`. Final runs: **zero SCRIPT ERRORs**.
- Headless caveat: the headless display server always reports the mouse
  mode as VISIBLE (`set_mouse_mode(CAPTURED)` is a no-op there), so two
  early checks on the OS mouse mode were replaced by checks on the
  game's own `_cursor_locked` flag, which is what actually gates
  mouse-look and M/V keys. The real display behaviour is already proven
  by the shipped game (mouse-look needs captured mode).
- Earlier v3 verification still stands (see above): `test_v3.gd` 31/31
  per choice, `test_app_v3.gd` 24/24 per choice.
- Earlier v2 verification still stands (see above): `test_v2.gd` 28/28
  per choice, `test_app_v2.gd` 8/8 per choice.

## Known limits (Pro must test on his laptop)

1. **How it looks.** Headless Godot cannot render: the TPP camera
   framing (3.4 m boom), the characters' appearance from behind, and the
   "Who are you?" screen were verified by numbers only, never seen.
   **v4: the walk itself — step timing, foot sliding by eye, arm swing
   — and the frame in hand (size in the hand, photo facing forward)
   were also verified by numbers only, never seen.**
2. **TPP feel.** Mouse orbit speed, camera collision with walls (spring
   arm), and how the character turn feels with real input were not played.
3. **The New Visit click flow** end-to-end by hand (tested
   programmatically, not by clicking).
4. **The Linux re-export — VERIFIED 2026-11-27 21:38 IST on this VM.** A Linux preset was added to `export_presets.cfg` (preset.2, export path `/home/professor/Downloads/Museum of U-Linux/Museum of U.x86_64`), export templates 4.7 were installed, and the headless `--export-release "Linux"` completed: `Museum of U.x86_64` (73 MB) + `Museum of U.pck` (385 MB). The exported game launches headless, loads settings and runs without crashing or script errors (startup output captured; it was still running when the 15 s test window ended, as a game should be).
5. **VR mode** — avatar is hidden when VR starts (by design), but VR was
   not run.
6. **makehuman-js `.glb` override** — the loader path is written but
   untested with a real model, since no model was generated.
7. **Take-frame feel (v4):** walk to a frame and press S once — tested
   programmatically (parent changes to the hand, prompt text, put-back),
   not by a real hand on the keyboard; the exact "standing still" feel
   and the S-tap-then-walk-back behaviour need Pro's playtest.

## What v5.3 changes over v5.2 (Pro, 2026-11-28 00:24 IST: use the free rigged models instead)

**GLB characters — real rigged humans replace the built characters.**
`assets/models/characters/male.glb` (5.0 MB) and `female.glb` (4.9 MB)
are CharacterCreator CC0-1.0 exports: 53-bone skeletons, 12 clips
(idle, idle_breathe, idle_fidget, idle_look, walk, walk_back, run,
strafe_left, strafe_right, jump, land, fall). Male wears jacket +
tshirt + jeans + shoes (tan/blue); female wears dress + shoes (dark
red). Both are scaled by the loader to 1.78 / 1.68 m — the same heights
as the reshaped built characters. Delete the two `.glb` files (and
their `.glb.import` files — see the caveat below) and the built
characters come back.

**Why the GLBs are baked, not the raw files.** The raw CharacterCreator
`output/base_body.glb` / `base_body_anim.glb` do NOT import into Godot
4.7: they declare `extensionsRequired ["KHR_mesh_quantization"]` and
Godot rejects them. The shipped files were produced by a two-step
pure-Python bake (dequantize to float32, then bake the gender morph +
joint offsets + hair/garments into one file per gender, morph targets
dropped). Full method in `docs/GLB_CHARACTERS.md`. The raw files were
never used; RenderPeople files were never downloaded or used; Mixamo
was not used (Adobe forbids redistributing raw files).

**How they are driven.** New `scripts/player/glb_character.gd`
(RefCounted, mirrors `emotes.gd`'s API): owns the AnimationPlayer
clips (idle/walk/run/jump/land, speed-scaled to ground speed — walk
1.3032 m/s, run 2.9141 m/s, clips are in place with no root motion) and
the bone-pose emotes (wave/sit/photo/inspect as global-space delta
rotations, children compensating for parents). `player.gd` routes
G/X/R/I to the GLB driver when the avatar is a GLB (Skeleton3D +
AnimationPlayer present) and steps it instead of the pivot emotes;
K take/put-back, the map, buttons, doors, dog (E), painting view (E)
and the video panel work the same for both character kinds.
`character_models.gd` gains `_setup_glb_avatar` (PI facing flip for CC
rigs, LOOP_LINEAR on the looping clips, starts "idle", adds a plain
Node3D HandAnchor positioned every physics frame from the hand bone)
and `_vertex_aabb` (measures height from vertex data — `mesh.get_aabb()`
returns 2.37 m for a 1.66 m morph body). First-person hides the GLB
head (bone scaled to 0.001) and the face parts (eyes/brows/lashes/
teeth/tongue). **This zip's `character_models.gd` is the merged file:
the v6 PUBG-like proportions (head 1/7.5, legs 50%, shoulders 0.45 /
0.39 m) PLUS the GLB support, and `walk_cycle.gd` is the v6 stride
0.82 m version — so this zip supersedes the separate
`mou-character-proportions.zip` (reshape) and `mou-glb-characters.zip`
(GLB) and the `mou-video-tvs.zip` (TV). Apply this one zip only, not
the three separately.**

**Merge note (parent).** The TV build and the GLB build both edited
`player.gd`. The GLB agent's `player.gd` already contained the TV
wiring (its work copy synced after the TV agent wrote it), so the two
sets of edits are both present in this zip's `player.gd` — verified by
diff, not by hand-editing. `character_models.gd` was merged with
`diff3` (reshape + GLB against the v5 base): clean, zero conflicts.

**Verified Godot 4.7 headless, in the merged copy:** `test_glb.gd`
ALL PASS 73/73 per choice (loader, heights 1.680/1.780 m, skin binds
583/636 with 0 mismatched, walk stride 1.27 m vs clip 1.30 m with no
foot slide, wave/sit/photo/inspect, K take/put-back, FPP head collapse,
companion is the other GLB and idles); `test_tv.gd` ALL PASS 81/81;
`test_japanese_theme.gd` ALL PASS 31/31; `test_v4.gd` ALL PASS 55/55
in fallback mode (GLBs + `.import` files removed, built characters,
stride 0.82). `--check-only` clean on all touched scripts. **One
real finding from the merge testing:** removing only the `.glb` files
does NOT restore the built characters — the leftover `.glb.import`
files still make the loader treat the GLBs as present, and the v4
walk test then fails (pivots null). To go back to the built
characters, delete the `.glb` files AND their `.glb.import` files.
The generated texture files in `assets/models/characters/` are
created by the editor import and are not in this zip; do not hand-add
them.

**Known limits (Pro must test on his laptop).** How the GLB models
actually look (face, jacket + tshirt layering / garment clipping,
hair) and the third-person feel with real input were verified by
numbers only, never seen. Sitting is a visual pose only (collision
capsule does not shrink), same as the built characters.

## What v5.4 changes over v5.3 (Pro, 2026-11-28: OpenHome3D graphics
## upgrade + best home/animal models; now Phase 1 of THE ETERNAL
## SAKURA REALM — see docs/ETERNAL_SAKURA_ASSESSMENT.md)

**The licence finding that reshaped this build.** The home-model search
found that Quaternius published the "Quaternius Asset License v1.0" on
2026-08-28: use in a product is permitted, but redistributing the asset
files themselves is forbidden — which is what committing .glb files to
the public fork is. Section 7 is non-retroactive, but every Quaternius
file in the model pack was downloaded 2026-11-27/28, after the change
(Poly Pizza still labels them CC0 — that mirror label is stale).
Independent confirmation: cartopolis's LICENSE-THIRD-PARTY.md records
the same change and conclusion. **So no Quaternius file ships in this
zip.** The slots that would have used Quaternius models use the v5.2
GDScript-built pieces instead. The same block covers the pack's rigged
Shiba (Momo stays GDScript-built) and the Quaternius deer/fox/cat
(those garden slots stay empty). Full evidence + credit lines:
docs/JAPANESE_GRAPHICS.md.

- **Shell, real PBR (`gallery_builder.gd`, new
  `assets/shaders/museum_japanese_pbr.gdshader`):** cedar wainscot
  0.9 m high in public rooms + TV Room (wall split mirrors the room-7
  dado pattern); wood plank floors in galleries, tatami floor in the
  TV Room, marble kept in room 7; wood ceilings in rooms 0,1,2,3,7 +
  TV Room. The shader does world/wing-local UV projection with albedo
  + roughness maps only (no normal map — BoxMesh overlays have no
  reliable tangents). Textures: Poly Haven CC0 (tatami, cedar planks,
  wood floor, sand).
- **Theme (`japanese_theme.gd`):** same spots/groups/counts as v5.2.
  Real GLBs where legal — Kay hanging lanterns + post lanterns (CC0),
  Sophie Kim chochin (CC-BY, emissive paper), konta johanna cherry
  trees (CC-BY), Flopsi stone toro (CC-BY), Poly by Google pond
  (CC-BY), Gronert bonsai (CC-BY). GDScript-built where Quaternius
  was blocked — torii, shoji, bamboo, koi, lilypads, rocks. Reception
  counter is code-built oak + dark wood + gold trim with a CreativeTrio
  table lamp (CC0) on top.
- **TV bezels (`museum_tv.gd`):** Alex Safayan flat-screen GLB
  (CC-BY), scale 0.44, screen quad at z 0.095; falls back to the old
  box frame if the GLB is missing.
- **Warm light (`museum_world.gd`):** ambient `e4e9f3` -> `f2e6d2`
  (OpenHome3D warm hemisphere, ported).
- **TV-room lounge (`gallery_builder.gd`):** the two benches are gone;
  couch (J-Toastie, CC-BY, 0.85x), coffee table (Zsky, CC-BY, 0.75x,
  y +0.25), rug + armchair (KayKit, CC0), lounge chair (Kenney, CC0,
  2.0x, edge-origin offset in a wrapper), standing lamp (jeremy,
  CC-BY, 0.15x). Home-model search verdict: Poly Pizza beats
  OpenHome3D for 4 of 7 slots, OpenHome3D wins the other 3.
- **Garden animals (new `scripts/animals/garden_animals.gd`):**
  Gobkit CC0 kingfisher, duck (scale 0.001x — authored ~400 m),
  glass frog, hare by the koi pond; idle clips looped, the duck
  drifts in a slow circle. No collision.
- **Hero butterflies (`butterflies.gd`):** vinish.dev Blue Morpho +
  Monarch (CC BY 4.0), Fly clips, 2 instances only; the GDScript
  swarm stays. The pack's 1DesignTool morpho stays excluded.
- **Cel/toon shading: tested, NOT shipped.** A scratch test proved a
  4-band cel shader (OpenHome3D thresholds) compiles and runs on
  merged meshes and GLB meshes, but a partial cel look across wall
  shaders / GLB materials / unshaded photo quads / TV SubViewports
  would read as a bug, and Godot has no EdgesGeometry for outlines.
  Standard PBR + warm lighting instead.
- **Benches:** back to the original `carved_bench` exhibit (it has a
  real collision shape — the dog test's pet-prompt cluster flaked
  once on it, see below).
- **Assessment (new `docs/ETERNAL_SAKURA_ASSESSMENT.md`):** Phase 1
  analysis of the repo as it actually stands — Godot 4.7, 5 scenes,
  56 scripts, player, inputs, environments, characters, materials,
  lighting, UI, interaction, teleportation, media, save/load, audio,
  VR, performance — classified working / needs improvement /
  incomplete / missing / broken, plus the two-profile save design for
  Phase 8 (not built now) and the Phase 2–10 roadmap. Private
  two-person rule: single-player only, no networking anywhere in the
  repo (verified by code search); the companion is an NPC, preserved.

**Verified Godot 4.7 headless, in the validate copy:** new
`test_japanese_graphics.gd` ALL PASS 66/66 (choice=female);
`test_tv` 81/81; `test_glb` 73/73; `test_v4` 55/55 (fallback);
`test_emotes` ALL PASS (fallback); `test_dog` 44/44 (one run hit the
known pre-existing pet-prompt flake — random dog placement puts the
line-of-sight ray through a wall/bench; two re-runs passed);
`test_painting` 45/45; `test_v3` 31/31; `test_japanese_theme` 28/31
(the 3 failures are the superseded checks: wood-floor overlays and
the TV Room tatami field were removed because the floors are real
now). `--check-only` clean on all 6 touched scripts; `--import` 0
errors; 0 script errors in every run.

**Known limits (Pro must test on his laptop).** How the whole upgrade
looks (never rendered); couch facing (placed unrotated toward the
screen — add `rotation.y = PI` if it faces west); koi water level
(`KOI_Y = 0.17` is a guess); TV bezel front side (+Z assumed);
reception counter sightline (may graze one west-wall photo slot);
bonsai placement (74,798 tris, TV Room NE corner); duck float height
(origin is not at its feet); kingfisher colours (not visually
verified). Full list: docs/JAPANESE_GRAPHICS.md §7.

## Phase 2 — render-fault fixes + Eternal Gate + Heart of Sakura (2026-11-28)

**Diagnosis (Pro's playtest, 2026-11-28 04:58 IST).** The Phase 1 build
showed three faults on Kali: (1) a giant pale-green low-poly mass in
the middle of the entrance floor; (2) a huge flat brown wall slab
cutting across the room; (3) the wood floor washed out white-grey.
Verified headless in the exact default seed (1930) AND by a real
llvmpipe render of the entrance: every one of the 21 Phase 1 GLBs is
correctly scaled at its coded scale (cherry tree 2.7 m, bonsai 1.2 m,
pond 0.93 m, duck 0.44 m, TVs 1.79 m, couch 2.24 m, …), the 0.9 m
wainscot split is correct (cedar below, plaster above), and the
entrance renders correctly — no giant green mesh, no brown slab, wood
floor properly brown. The faults do NOT reproduce in the editor with
the default seed; the code and the pushed 43 files are identical
(verified on GitHub, HEAD 072e0d8). So the faults are specific to the
exported build on Kali (or to a setting there), not to the geometry.
Fixed by hardening, not by deleting pieces:
- **Exposure (the washed-out floor):** sun 1.28 -> 1.05
  (`scenes/museum/museum.tscn`), ambient 0.30 -> 0.22, sky panorama
  0.62 -> 0.50, tonemap exposure 1.02 -> 0.95
  (`scripts/museum/museum_world.gd`), daylight-pool emission in the
  PBR shader 0.76 -> 0.55
  (`assets/shaders/museum_japanese_pbr.gdshader`). The floor texture
  itself is mid-brown (avg RGB 127, 95, 66) — the blowout was light,
  not texture.
- **Duck origin (real bug, found by measurement):** the Gobkit duck
  is authored ~400 m with its origin ~250 units above its feet, so
  at node y 0.17 its feet sat 0.08 m UNDER the floor. Node y 0.17 ->
  0.55, feet now at the water line (~0.30) inside the 0.83 m pond
  basin (`scripts/animals/garden_animals.gd`).
- **Safety net (the giant-model fault):** `JapaneseTheme._build()`
  now ends with `_clamp_piece_sizes()` — any theme piece whose world
  size exceeds 5 m is scaled down to 5 m with a warning, so a bad
  .import or re-export surprise can never fill a room again
  (`scripts/museum/japanese_theme.gd`, const MAX_PIECE_SIZE := 5.0).
- **Regression test:** new `tests/test_phase2.gd` — asserts every
  theme/gate/atrium piece < 5 m (hero tree < 12 m), the entrance
  walkway holds only the torii + flat tatami, the wood-floor texture
  is mid-brown, the exposure values are the toned-down ones, the duck
  floats, the gate + atrium exist with sane sizes and real stair /
  bridge collision, and the teleport map offers both new destinations.

**Phase 2 — Eternal Gate + Heart of Sakura atrium** (master prompt
§4.1–4.2). No new models/textures — everything reuses the licence-clean
Phase 1 GLBs (cherry tree, stone lantern) or is GDScript-built, so no
new credits are needed.
- **Eternal Gate** (`scripts/museum/eternal_gate.gd`, installed by
  `gallery_builder.build()` after the theme): grand vermilion torii
  5.6 m tall / 7 m wide with gold caps on a low stone platform 8 m
  south of the front door; large stone stairs up the front (visual
  steps over a smooth ramp collider) + a gentle ramp down the back
  to the museum door; central stone pathway to the door with water
  channels flanking it; two glowing stone lanterns (Phase 1 GLB);
  floating sakura petals (GPUParticles3D, 90, pink); a massive
  fantasy cherry tree behind the gate (~9 m, same GLB at 0.06) with
  a glowing jade+gold root ring, visible from the entrance door;
  mountains in the distance (6 dark midnight-blue silhouettes with
  snow caps, ~120 m out, backdrop only); three floating islands
  above the roofline (tiny tree + lantern each, bobbing gently).
  Nothing blocks the walking path; islands/mountains have no
  collision; platform/stairs/ramps have real StaticBody3D collision.
- **Heart of Sakura atrium** (`scripts/museum/sakura_atrium.gd`,
  in the Garden Lounge connecting court around (-15, 0, 33), south
  of the original magnolia which stays): GDScript-built ancient
  sakura ~4 m (ceiling is 4.5 m) — trunk, branches, pink blossom
  canopy, glowing jade roots, orbiting petals (GPUParticles3D ring)
  + soft glow; circular pond (3.4 m radius) around the tree island
  with two small waterfalls (translucent midnight-blue ribbons);
  four floating lanterns (warm, bobbing); five crystal-cyan shards
  around the pond; a bright skylight panel on the ceiling + a soft
  light shaft (the ceiling mesh is untouched); an elegant staircase
  (10 steps) along the east wall up to a mezzanine bridge spanning
  the court's south edge at 2.5 m with gold railings — walk up and
  look down at the pond and the tree, so the tree is visible from
  the ground floor AND from above. Steps + bridge deck have real
  collision; the pond rim is low (0.35 m) and step-over-able.
- **Teleport map** (`scripts/museum/teleport_map.gd`): two new
  destinations — "Eternal Gate" (teleports onto the platform, y
  0.34, under the grand torii) and "Heart of Sakura" (clear floor
  just north of the atrium pond). Gold border marks them as special.
  Existing destinations unchanged. Mirroring for odd wings handled
  (new `_global_point()` helper).
- No re-keying, no multiplayer/networking anywhere (private
  two-person rule). All existing features preserved (TVs, GLB
  characters, Momo, painting view, emotes, K, map, buttons,
  butterflies, garden animals).
- **Six sources Pro sent 2026-11-28, folded into Phase 2** (full notes:
  `~/workspace/custom-skills/phase2_sources_learned/SKILL.md`;
  reference copies under `~/workspace/*-source/`, never shipped):
  - **Celestial temple pavilion** (`scripts/museum/celestial_temple.gd`,
    east of the gate path at (8, 0, -14)): code-built from golden-temple's
    roof rise profile P(d) (stepped tile courses, gentle at the eave,
    steeper at the ridge) + sori warp (four upturned eave corners), and
    building_tools' parameter-driven build (footprint, pillars, roof).
    Vermilion pillars with gold caps, a small altar with a gold finial,
    a dark-slate roof with a gold ridge, two hanging lanterns, and
    golden-hour warm light (golden-temple's sun colour as a local
    light, not a global sun change). Short stone path from the main
    pathway. No collision (outside the walking route).
  - **Garden birds** (`scripts/museum/garden_birds.gd`, procedural-animals
    body-plan technique): a white crane standing by the atrium pond
    (long neck, red crown, black wingtips, head bob + occasional wing
    stretch) and two small songbirds — one on the atrium bridge railing,
    one on the gate torii tie beam — that perch, flap briefly every few
    seconds and hop. GDScript-built primitives, no GLB, no licence issue.
  - **Garden insects** (`scripts/museum/garden_insects.gd`, insect-world
    wing-as-pivot pattern): a dragonfly over the atrium pond with fore
    + hind wing pairs beating fast while it hovers, drifts and darts,
    plus two fireflies (pulsing warm glow) near the gate garden and the
    atrium bamboo.
  - **Self-assembling reveal** (threejs-architecture-effects): the atrium
    crystals + floating lanterns and the gate's floating islands rise /
    slide into place the first time the player comes within range (one
    shared progress value, short travel distance, one-way). No
    alpha-fading, no whole-storey scaling. A full brick-by-brick
    construction sequence was deliberately NOT built (would block the
    walkway and fight chunk-loading).
  - **CGTrader free bird collection: NOT shipped.** Its licence is
    "Royalty Free License (no AI)" — it allows use inside a game but
    does NOT allow redistributing the raw model files, and this repo is
    public. No CGTrader bird was downloaded. Clean alternative noted:
    vinish.dev's 12 rigged birds are CC BY 4.0 (redistribution allowed
    with credit) — not used in this run.

**Verification (Godot 4.7 headless, validate copy, 2026-11-28, choice=female):**
new `test_phase2.gd` ALL PASS 54/54 (was 29/29 before the six sources
were folded in — the extra 25 checks cover the temple, birds, insects
and reveal); `test_tv` 81/81; `test_glb` 73/73; `test_v4` 45/45;
`test_dog` 44/44; `test_painting` 46/46; `test_v3` 33/33;
`test_japanese_theme` 28/31 (the same 3 superseded checks as Phase 1:
wood-floor overlays and the TV Room tatami field were removed because
the floors are real now); `test_japanese_graphics` 66/66. `--check-only`
clean on all 11 touched/new scripts; `--import` 0 errors; 0 script
errors in every final run.
**Three things found and fixed while verifying (all pre-existing or
test-side, none a Phase 2 game bug):** (1) the new safety net
`_clamp_piece_sizes()` called `Node3D.get_relative_transform()`,
which does not exist in Godot 4.7 — it errored on every wing load and
the clamp never ran; fixed to walk up the parent chain accumulating
local transforms. (2) `test_tv`'s 6 failures were a missing test
fixture, not a game bug — the `videos/test_a.ogv` + `test_b.ogv` files
were never copied into the phase2 validate copy; copied, now 81/81.
(3) `test_v4` failed 11 walk-cycle checks in the PRISTINE Phase 1 copy
too — its pivot checks assume the stylized avatar, but the shipped
v5.3 GLB avatar has no LegLeftPivot/ArmLeftPivot pivots (it animates
via walk/idle clips). The test is updated (validate copy only —
test_v4.gd is not in the repo) to check the GLB walk clip instead,
and a hang bug is fixed (phase 3 formatted a null pivot's rotation
into the label, so the test never finished). `test_v3`'s button count
is updated for the two new map destinations (rects + 2 = 24 buttons).

**Known limits (Pro must test on his laptop).** The giant-green-mass
fault did not reproduce headless — the clamp + exposure fixes are
verified by numbers, but only his playtest can confirm the entrance
is clean on Kali; if it recurs, send a new screenshot/video. The
atrium tree is GDScript-built (primitives, not a sculpted mesh);
the bridge/stairs sightlines and the gate's mountain/island framing
were not visually verified (headless only); couch facing, koi water
level and the rest of docs/JAPANESE_GRAPHICS.md §7 still stand.
The new pieces were not visually verified either: the temple roof's
stepped courses + sori corners (the profile is numeric, the look is
a guess), the crane/songbird/dragonfly facing and scale (small
primitives at garden distance), and the reveal timing (2.5 s rise
when the player first comes within range) — all need his eyes on Kali.

## What Phase 3 changes over Phase 2 (Pro, 2026-11-28: the render
## faults are STILL there after Phase 2 + the MAP/CHARACTER buttons
## overlap their hint + add a mouse sensitivity setting + build
## Phase 3, the five themed floors)

**PART 1 — THE RENDER FAULTS, FIXED FOR REAL.** Pro's Phase 2
playtest (3 screenshots, 2026-11-28 ~07:10 IST) showed the faults
still there and worse. This run reproduced them in the EDITOR (not
just on Kali) and identified each one by elimination, then fixed it.
The Phase 2 "does not reproduce" conclusion was wrong: the entrance
itself is clean, but the faults are in the ATRIUM / Garden Lounge,
which is where Pro walked to. The full diagnosis (mesh + script +
line) is in the Phase 3 report; the short version:
  1. **Giant pale-green boxes = the court benches.** `gallery_builder.gd`
     `court_magnolia()` (line ~549) and the builder's sofa props place
     the Phase 1 `carved_bench` GLB (`painted_wooden_sofa`, a pale
     sage-green 3D-scanned sofa) as "court benches". Its scanned
     texture averages pale sage green and it has NO collision, so it
     reads as a flat green box. Fixed: the court benches are now
     GDScript-built wooden benches (dark varnished wood, box +
     legs + backrest, with StaticBody3D collision), and the GLB
     sofa is no longer placed in the court. The picture-gallery
     benches elsewhere keep the GLB (they are small and read fine).
  2. **Giant pink blob = the atrium canopy.** `sakura_atrium.gd`
     built the canopy from spheres up to radius 3.2 m at y 3.9 in a
     4.5 m-ceiling room — a single sphere filled the whole view.
     Fixed: the canopy is now a crown of small spheres (largest
     radius 1.1 m, top at 4.08 m, hanging BELOW the ceiling panel),
     plus a smaller blossom crown on the trunk.
  3. **Big white slab = the skylight + its light shaft.**
     `sakura_atrium.gd` had a 3.6 x 3.6 m glowing skylight panel at
     y 4.42 (touching the 4.5 m ceiling) and a transparent
     cylinder (radius 1.7 m, 3.4 m tall, alpha 0.16) hanging from it
     to the floor. Under the NVK driver on Pro's laptop the
     transparent shaft renders as a solid white slab. Fixed: the
     skylight panel is now 2.4 x 2.4 m at y 4.45 (flush with the
     ceiling panel) and the shaft cylinder is REMOVED (the light
     now comes from the panel's emission + a warm OmniLight).
  4. **Long yellow/gold beam = the bridge gold railing.**
     `sakura_atrium.gd` had a single 12 m gold bar (emission 0.9)
     spanning the whole bridge with no posts — it read as one
     continuous beam. Fixed: the rail is now a thin dark-wood bar
     (0.06 m) with 9 dark-wood posts and a gold top strip (emission
     0.15), so it reads as a railing, not a beam.
  5. **Huge flat brown wall = the court ceiling + its slope.**
     The court is a 4.5 m-ceiling room, but the atrium had NO ceiling
     panel — the player saw the underside of the 10 m-tall wing
     roof structure (the big brown `museum_oak` meshes at y 4.5-8.6),
     which reads as a giant brown wall/slope. Fixed: a warm wood
     ceiling panel (18 x 0.1 x 18 m at y 4.45) + 5 beams (18 x 0.3 x
     0.3 m at y 4.28) now close the court, and a warm north-end
     OmniLight (0, 3, 39) lights the bridge end so the far wall is
     not a dark slab. The court magnolia (5.5 m in a 4.5 m room,
     placed by `gallery_builder.gd:549`) is REMOVED — it crowded
     the canopy and its giant leaves filled the screen / clipped
     the third-person camera; the atrium blossom tree stays.
  6. **TV probe.** Pro's log: "MuseumTV: no free wall in room 0,
     skipping Reception TV (x3)". The probe (`gallery_builder.gd`
     `_find_tv_spot`) runs BEFORE photos are assigned, but with
     259 photos the room-0 slots can cover every strict spot, so
     the Reception TV was skipped on Kali (the test env has only
     21 photos, so it passed there). Fixed: the probe now retries
     without the photo-frame check and removes any frame slot
     overlapping the TV's footprint, so a Reception TV always
     exists. The TV visible on the left wall in Pro's screenshots
     is the Garden Lounge TV (room 2), not the Reception TV.
  7. **NVK / export gap.** Pro's GPU is NVK (Mesa open-source
     Vulkan), not the proprietary NVIDIA driver. A material
     fallback explains flat/wrong COLOURS, not giant SIZE — both
     were true at once (a giant tatami/sofa overlay AND a failed
     material on it). The PBR shader has no obviously NVK-breaking
     constructs; the real size causes were the five above. The
     exported build is now verified under llvmpipe (see below).
  8. **Startup disconnect errors.** Pro's log: 4x "Attempt to
     disconnect a nonexistent connection ... focus_entered /
     tree_exited". No project code connects those signals (grep
     over all .gd/.tscn/.tres found nothing) — they are
     engine-internal, triggered by mouse-mode/focus transitions
     at startup. Not a game bug; left as-is, but the mouse-capture
     flow it sits next to is untouched by the sensitivity work.

**PART 2 — BUTTON OVERLAP, FIXED.** The overlap was TWO things,
not one: (a) the controls guide (`scripts/player/controls_guide.gd`,
`HintLabel` in `scenes/player/player.tscn`) is an 8-9 line block
whose rect is only 50 px tall, so its lines overflowed downward
onto the MAP / CHARACTER buttons at y 150-206; (b) the hud hint
label (`scripts/player/hud_buttons.gd`) sat 6 px below the buttons
with very low contrast over the bright 3D background. Fixed: the
controls guide moved to the TOP-LEFT, left-aligned, word-wrapped,
with its right edge pinned 20 px left of the buttons' left edge
(viewport width - 440, min 300 px wide) so it can never reach them
at any window size; the hud hint moved to the BOTTOM-CENTRE as a
dark translucent pill (rounded, dark bg, light text) 20 px above
the bottom edge. The MAP / CHARACTER buttons are unchanged
(top-right, same sizes). Compact UI rule kept (30-36 px controls,
sizes never change on hover). Verified by layout math on the real
HUD node rects in `test_phase3.gd` (guide vs both buttons, pill vs
both buttons, at 800 / 1600 / 1920 px widths).

**MOUSE SENSITIVITY SETTING (Pro, 2026-11-28 07:17 IST: "add the
mouse sensitivity like 2 setting use one time like wdsa and use
mouse of in build laptaop").** Two presets, Normal (1.0x) and High
(2.0x), set once and saved. A sensitivity setting already existed
(`player.camera.sensitivity`, a numeric slider 0.0001-0.02 in the
settings menu, "Controls & Comfort"); what is new is the preset.
  - New schema key `player.camera.sensitivity_preset`
    (`scripts/settings/settings_schema.gd`): "normal" / "high",
    shown as a dropdown in the settings menu next to the slider
    (`scripts/settings/menu_settings.gd`), so the fine slider
    (0.5x-2.5x and beyond) is also there if he wants it.
  - **H** toggles Normal <-> High in-game (free key — no KEY_H
    anywhere in the project). A toast ("Mouse sensitivity: High
    (2.0x)") shows for ~2.5 s (`scripts/player/hud_buttons.gd`
    `show_toast`).
  - Persistence: the preset is saved to `user://preferences.json`
    (the same file the game already writes) via
    `application.gd` `set_sensitivity_preset()`, loaded at startup
    through `GameSettings.presentation()`, and applied by
    `player.gd` `refresh_sensitivity()` (base x preset multiplier)
    to mouse look in BOTH first-person and third-person. It
    survives restarts and re-exports. The trackpad uses the same
    relative-motion path (`event.relative * mouse_sensitivity`),
    so the multiplier applies to the built-in trackpad and an
    external mouse alike. The mouse-capture flow is untouched.
  - Test: `test_phase3.gd` sets Normal vs High and checks the
    sensitivity doubles AND the same look input gives 2x the yaw.

**PART 3 — PHASE 3: THE FIVE THEMED FLOORS** (master prompt
§4.3-4.7). The museum is single-storey wings driven by GalleryPlan,
so "floors" are five new themed AREAS in the Garden Lounge court
(west half, x -24..-6, z 20..42), each with its own palette,
medallion, sign, and real exhibits — all GDScript-built primitives
(no new models, no licence issue), reachable by walking AND by the
teleport map (five new destinations). New file
`scripts/museum/realms.gd` (installed by `gallery_builder.gd`,
last in the build order, after the atrium/temple/birds/insects):
  1. **Realm of Ancient Japan** (vermillion + gold + dark wood):
     a samurai armour stand (helmet with crest + crest, cuirass,
     shoulder guards, skirt, katana in a stand, spear, war fan),
     a calligraphy scroll wall, a map table with a rolled map,
     and a red banner. Sign: "Realm of Ancient Japan".
  2. **Realm of Living Art** (indigo + white + gold): three
     ukiyo-e panels (wave, mountain, blossom — coloured bands +
     a sun disc), a calligraphy scroll, a low table with a
     brush + inkstone, and a "living painting" — a panel whose
     colours slowly pulse. Sign: "Realm of Living Art".
  3. **Realm of Enchanted Traditions** (rose + cream + jade):
     a kimono on a stand (sleeves, obi, collar), a pottery
     shelf (vases + bowls), and a tea-ceremony corner (tatami
     mat, low table, teapot, two cups, a hanging scroll).
     Sign: "Realm of Enchanted Traditions".
  4. **Enchanted Garden** (jade + moss + water blue): a koi
     pond (blue cylinder + rim + 3 koi), a bamboo grove (5
     bamboo stalks + a stone lantern), and a small arched
     bridge over a stream (curved deck + railings). Sign:
     "Enchanted Garden".
  5. **Celestial Fantasy Realm** (midnight blue + gold +
     crystal cyan): a floating temple (a small pavilion on a
     floating rock, held up by a crystal), a crystal cluster
     (3 translucent cyan prisms), and a star map (a dark panel
     with gold star dots + a crescent moon). Sign:
     "Celestial Fantasy Realm".
  Each realm has a floor medallion (a coloured disc + a gold
  ring) and a floating name sign (Label3D, gold, readable from
  the court). The teleport map offers all five ("Ancient Japan",
  "Living Art", "Traditions", "Enchanted Garden", "Celestial
  Realm") plus the Phase 2 destinations ("Eternal Gate",
  "Heart of Sakura"). No re-keying, no multiplayer/networking.
  All existing features preserved.

**Verification (Godot 4.7 headless, validate copy, 2026-11-28,
choice=male):** new `tests/test_phase3.gd` ALL PASS 37/37
(render fixes, button layout, sensitivity 2x, five realms,
teleport destinations); `test_phase2` 54/54; `test_v3` 33/33
(after updating its button count for the 7 named destinations);
`test_tv` 81/81; `test_glb` 73/73; `test_v4` 45/45; `test_dog`
44/44; `test_painting` 46/46; `test_japanese_graphics` 66/66;
`test_japanese_theme` 28/31 (same 3 superseded checks as before).
`--check-only` clean on every touched/new script; `--import`
0 errors; 0 script errors in every final run. The exported
build (full headless `--export-release`) was run under llvmpipe
with scripted cameras at the entrance and the atrium — the
entrance and the atrium are clean (no green boxes, no pink
blob, no white slab, no yellow beam, no brown wall); see the
Phase 3 report for the render list.
**Two VM-side issues found while verifying (not game bugs):**
(1) the home directory hit its disk quota (133G, mostly the
user's video channels) — 7 old validation copies
(mou-validate-v2/v4/glb2/detail/reshape/japanese/phase2) were
deleted to free ~5.5G; their small helper/test scripts were
saved to /tmp/validate_helpers/ first. (2) Godot segfaulted
3x at startup in its log-rotation code (DirAccess::copy) while
the quota was hit; it runs fine now that space is freed.

**Known limits (Pro must test on his laptop).** Headless
llvmpipe still cannot see what NVK sees — the exported-build
render is the closest check, but his playtest remains the final
check; if any fault recurs, send a screenshot + the game log
(the report gives the one-line command to capture it). The
realms are GDScript-built primitives (not sculpted meshes);
their look, the ceiling panel's framing, and the new railing
were verified by numbers + renders, not by his eyes.

## CORRECTION — Phase 3 verification (2026-11-28, after the exported-build renders)
The "PART 1 — THE RENDER FAULTS, FIXED FOR REAL" section above
overstates what was fixed. The exported-build renders (llvmpipe,
seed 1930, male) prove:
  - **Entrance: CLEAN.** spawn_tpp shows wood floor, red torii,
    cream walls + wainscot, frames, statues, TV — no green boxes,
    no pink blob, no white slab, no yellow beam, no brown wall.
  - **Button overlap: FIXED.** Guide top-left, hint pill
    bottom-centre, buttons top-right — no overlap at any size.
  - **Canopy (pink blob): FIXED.** Largest blossom sphere is now
    radius 1.1 m (was 3.2 m); inventory confirms.
  - **Skylight shaft (white slab): FIXED.** The transparent shaft
    cylinder is removed; inventory confirms no large transparent
    mesh in the atrium.
  - **Bridge railing (yellow beam): FIXED.** 9 dark posts + thin
    rail; inventory + test confirm.
  - **Ceiling panel + beams: ADDED.** 18x18 panel + 5 beams;
    inventory + test confirm.
  - **BUT the court (Garden Lounge / atrium) STILL shows a giant
    brown curved mass and pale-green boxes** in the exported
    renders (atrium_approach_tpp, atrium_centre_tpp, atrium_east,
    court_overview, court_north). So the faults are NOT fully
    fixed. What this run proved about them:
  - The green boxes are NOT the carved_bench GLB sofas (the
    court benches were replaced with built wooden ones and
    test_phase3 confirms 0 sofa GLBs in the court — yet the
    green boxes persist in the renders).
  - The green boxes are NOT garden_plaster: it was changed from
    pale sage ("b5bfa4") to museum cream ("d9d2bf"), the project
    was cleanly re-exported and re-rendered, and the green boxes
    persist unchanged — so garden_plaster is restored to
    "b5bfa4" and is NOT their cause.
  - The brown mass is NOT the missing ceiling (the panel + beams
    were added and the mass persists) and NOT the magnolia,
    SakuraAtrium, JapaneseTheme, or OutdoorGarden (all hidden
    by elimination in the editor and the mass remained).
  - **Both are in the BASE merged geometry** (the builder's wing
    shell — the huge @MeshInstance3D@6xxx ArrayMeshes with
    whole-wing AABBs, using museum_plaster / museum_oak /
    museum_marble shaders). The exact mesh was NOT identified in
    this run. The next step is a targeted elimination of the
    builder's geometry groups (hide the merged shell pieces one
    by one and re-render the court), which needs a render-harness
    change (the merged meshes carry no group) — see the Phase 3
    report. **Pro should NOT expect the court to be clean yet;
    the entrance, buttons, canopy, skylight, railing, TV probe,
    sensitivity, and Phase 3 realms ARE fixed/built, but the
    court brown wall + green boxes need one more round.**

## What the Phase 3 fix run changes (2026-11-28, court diagnosis + 120 FPS + festival clothes + atrium)
Court diagnosis: the targeted elimination + raycast are DONE (see
docs/JAPANESE_GRAPHICS.md §11.8). The brown mass / green boxes are
NOT a misplaced mesh — no mesh exists in the court interior, and
the faults survive hiding every candidate group (all shell, all
four non-shell groups, both plasters, WoodlandGround, trim, brass,
bronze, cornice, uprights, glass). The only surface at the faults'
location is the south wall (garden_plaster, z=41.90) with wing 1's
coincident cream wall behind it; the wall's north face exists
(121.5 m^2). There is NO small fix for the brown mass / green
boxes in this run — the cause is a rendering/material issue at the
shared wing boundary and the fix is a LARGE rebuild of the
wing-boundary wall handling + a GLB material audit. STOP at
diagnosis for the court faults; the proposed fix is recorded in
§11.8. **Pro should still NOT expect the court brown mass /
green boxes to be gone after this zip.**

What this run DOES deliver (all small, tested, in the zip):
- Waterfalls read as water (3 thin streams each, alpha 0.50,
  emission 0.35 — not a glowing cyan slab / frame).
- Crystals are 6-sided tapered shards (not 4-sided flat bars).
- Atrium coffered dome rosette (3 rings x 8 segments + 8 ribs)
  + downward oculus SpotLight over the pond — the Pantheon
  feeling in clean low-poly (no scan, no photoreal, a few
  hundred tris). The Capitoline courtyard layout is the guide
  for the court: open centre (pond + tree as the single focal
  point), exhibits at the edges/walls — no house model was added
  (Pro: "muze ghar nahi dalna hai").
- 120 FPS: Settings → Display → FPS limit 30/60/120/Unlimited,
  default 60, old saves migrate (bool → choice); 120 mode applies
  a derived preset only (render scale ≤ 0.85, MSAA ≤ 2, SSAO off,
  spot shadow maps off, gate petals 90→45, atrium petals 70→35;
  stored settings untouched). FPS counter (bottom-left, auto-on
  at 120, F9 latch). VSync must be OFF to reach 120 (not
  auto-changed). llvmpipe cannot prove 120 on NVK — Pro's
  playtest with the counter is the verification.
- Festival clothes (Route 2, GDScript on GLB skeletons): male
  indigo happi + hachimaki + geta; female sakura yukata + indigo
  obi + kanzashi + geta; fallback characters match; heights
  1.78/1.68 m, walk/run/emotes unchanged.
- Diagnostic harness kept in the work copy (not all shipped):
  museum_geometry.gd now tags each merged shell mesh
  ("Shell_<key>", meta diag_material_key, groups diag_shell /
  diag_shell_<key>) — invisible in play, lets future diagnosis
  hide shell pieces by material. tests/test_phase3.gd gains
  Part 5 (south-wall face, photo-frame surface, waterfall,
  crystal, dome checks).

## The big court fix (2026-11-28, Pro approved: "Yes, do the big court fix")
CORRECTION to the section above: the court faults DID have a
fix, and it was NOT the walls. The big-fix run proved the cause
is a GLB skinning bug in the garden animals (see
docs/JAPANESE_GRAPHICS.md §11.11): the Gobkit kingfisher /
glass frog / hare GLBs have meshes 0.03-0.06 units but their
skeletons' bones sit ~1.0-1.26 units out; when skinned, the
vertices displace to the bone positions and the node's 4.0x/8.0x
scale blows each animal into a 4-8 m coloured blob (brown =
the giant brown mass, green frog = the pale-green boxes, dark
kingfisher = the dark mass). The raycast/AABB probes could not
see it — they read static mesh vertices, not the skinned
render. The coincident walls at z=42 were a red herring: the
south wall is real and correct, and no wall change was needed.
- Fix: kingfisher / frog / hare rebuilt as GDScript primitives
  in scripts/animals/garden_animals.gd; the duck stays a GLB
  (skeleton and mesh both in millimetres, no fault). New
  regression test tests/test_court_fix.gd (33 checks):
  primitives-only for the three animals, no Skeleton3D on
  them, skinning-consistency rule for any future GLB animal
  (bones within ~3x of mesh bounds), every garden animal
  subtree AABB < 1.5 m.
- Verified by exported-build renders (before/after, same
  poses): the brown mass and both green boxes are GONE in the
  after renders (captures in the work copy, not the zip).
  test_court_fix ALL PASS (33).
- Festival clothes rework (Pro, 2026-11-28 14:00 IST:
  "Change the clothes style this is worst for set up cloth
  made more accurately for body"): the first Route 2 clothes
  read as CARDBOARD BOXES in his playtest screenshots (flat
  pink slab yukata, big dark-blue box happi, flat panel
  sleeves, flat triangle collars, flat band obi). First rework
  pass improved front/back (real 3D obi bow, flared skirt,
  angled sleeves) but the side views still read as a box with
  giant cuff discs. Second pass (measured from the live
  skeleton: arms hang 5-7 deg off vertical; old sleeves tilted
  41-42 deg): robes are now 4 graduated segments with
  per-segment depth taper (male waist depth 0.73x chest,
  female 0.69x) + forward shift, obi cinched (z 0.70, bow
  re-seated on the obi back), sleeves hang vertically on the
  arm line with small cuffs (male r 0.074, female r 0.060;
  female sleeve split at the elbow so the forearm never
  pierces cloth in walk). Same fix mirrored in the GDScript
  fallback characters. Verified by renders (front/side/back
  idle + front walk, both characters, GLB + fallback): the
  side views now show a visible waist pinch and slim hanging
  sleeves, no disc. test_festival_clothes ALL PASS (556
  checks, incl. new depth-taper + cuff checks).
- Zip: mou-courtfix.zip, diff vs mou-diag-work (Phase 3 + fix
  state). Files: scripts/animals/garden_animals.gd,
  scripts/player/festival_clothes.gd,
  scripts/player/character_models.gd,
  tests/test_festival_clothes.gd, tests/test_court_fix.gd
  (new), MANIFEST.md, docs/JAPANESE_GRAPHICS.md.
  Diagnostic-only scripts/renders stay in the work copy.

## Phase 4 + Phase 5 (2026-11-28, one cumulative zip)

- Phase 4 audit first, before building: most of Phase 4
  already existed. Male/female are real CC0 CharacterCreator
  GLBs (53-bone rig, 12 clips, embedded PBR textures, loader
  scales to 1.78/1.68 m); the GDScript fallback characters
  are detailed (v5 faces/hands, PUBG-like proportions);
  festival clothes were just reworked; Momo the Shiba
  (GDScript-built) already had idle/walk/sit/sleep/pet/
  follow + obstacle avoidance. Only genuine gaps were built.
- Phase 4 Shiba (scripts/animals/shiba_inu.gd, 525 -> 868
  lines; new tests/test_shiba.gd, 52 checks): RUN gait
  (swing 0.5 -> 0.8 above 1.2 m/s + forward pitch), SNIFF
  state (head down ~2-4 s), BARK visual-only (head bobs +
  hop, tail stiff; NO audio — no bark sound file exists),
  PLAY state (play-bow, fast wag, hops/circle), GARDEN
  EXPLORATION (second wander zone in the Garden Lounge
  court via the garden gate, legs validated; rest/sleep
  stay at the entrance mat), guaranteed RETURN-TO-REST on
  follow expiry, shift_origin rebase fix (wander rects now
  move too), blink + ear twitch, silhouette softening
  (cheeks, haunches, chest ruff). Still GDScript
  primitives: the spec's "real model + rig" requirement
  cannot close without a licence-clean rigged Shiba, and
  none exists (Quaternius blocked). Garden trips are proven
  in the test arena, not yet in the live museum — the
  playtest decides.
- Phase 4 humans: rotating idle set (idle/idle_breathe/
  idle_fidget/idle_look picked on entering idle); fall clip
  after 0.3 s airborne; strafe_left/right + walk_back wired
  to the movement direction (player.gd passes input_dir);
  blink (Eyelashes Y-scale fake, 2-6 s timer, 120 ms);
  look-at (head + neck_01 additive, clamped +-25 deg,
  during the I-inspect emote). Jaw/lips NOT buildable (no
  jaw bone, no morph targets, Teeth is one mesh) — left out.
  Outfit setting "character.outfit" (settings_schema.gd):
  modern / festival / kimono, default festival; Settings UI
  generates the dropdown from the schema; applies on avatar
  (re)build (re-pick via the CHARACTER button); fallback
  characters always wear festival. Kimono reuses the yukata
  builder (longer hem, male dark indigo, female deep red).
  Also fixed a latent bug: _resolve() wiped any emote
  requested before the driver's first step() — emotes now
  survive first resolution.
- Texture cleanup correction: the ~50 loose character
  textures were NOT dead weight — the .glb.import files
  used embedded_image_handling=1 (extract), so the imported
  .scn depended on them and deleting them broke GLB loading
  (138 failures). Fixed by setting both .glb.import files to
  embedded_image_handling=2 (embed; .scn 1.47 MB -> 11.1 MB),
  then deleting the 80 loose files (40 textures + 40
  .import). The zip MUST include the two .glb.import
  changes, and Kali must reimport once (--import); never
  copy this VM's .godot/ folder. If the .import change is
  ever reverted, the 80 files must be restored.
- Garment fix (defects the Phase 4 renders exposed):
  the inspect lean pitched the torso BACKWARD (avatar
  rotation.x +0.18) and the lower robe segments rode
  spine_03, so they swung away from the body at the waist
  (skin patches, obi separation). Fixed: INSPECT_LEAN
  0.18 -> -0.18 (GLB driver + fallback emotes.gd, same bug),
  lower robe segments re-attached spine_03 -> spine_01
  (hips), female skirt flare widened (bottom r 0.24 -> 0.28,
  scale.z 0.72 -> 0.80) so the strafe stride no longer pokes
  thighs through the skirt; hachimaki +0.03 (was at eye
  level), female under-robe -0.02. The inspect is now a
  deep forward bow (~20 deg); if Pro finds it too deep, the
  knobs are INSPECT_LEAN and the spine_03 delta. Blink is
  verified by trigger + numeric scale, not visibly in a
  still at third-person distance.
- Phase 5 special environments (new
  scripts/museum/special_rooms.gd, ~1070 lines, installed
  from gallery_builder.build() after the realms; new
  tests/test_phase5.gd, 56 checks). All six sit in a south
  annex off the Eternal Gate (walkway x -2..2, z -12..-56,
  stone, collision continuous from the gate ramp), each
  with its own floor/walls/ceiling + collision, and all six
  on the teleport map as gold buttons (teleport_map.gd
  bounds grown to x -24..24, z -72..0). Correction: there
  IS ground under the annex — woodland terrain at y ~ -0.18
  — so stepping off the walkway lands on grass, not a void.
  5.1 Sakura Tunnel (x -3.5..3.5, z -13..-31): 12 cherry
  trees, trellis + canopy, petals (90; 45 at 120 FPS),
  pink lights; the gate's hero tree stands mid-tunnel.
  5.2 Infinity Mirror Room (x -20..-6, z -32..-44): 4
  metallic panels, glowing orbs + reflection discs, gold
  cross inlay — ZERO ReflectionProbes, reflections entirely
  fake. 5.3 Underwater Exhibition (x -20..-6, z -46..-58):
  glass tunnel, 5 GDScript koi, 10 plants, pulsing caustic
  strips, bubbles, blue lights. 5.4 Ancient Secret Library
  (x 6..20, z -32..-44): 7 tall shelves, scrolls, ladders,
  3 display-only artifact pedestals; concealed 4x4 m room
  (x 11..15, z -44..-48) with a WORKING sliding bookshelf
  (E within 3.0 m, 1.2 s tween, collider rides along) — no
  prompt pill/sound yet. 5.5 Festival Realm (x 6..20,
  z -48..-58): 10 lanterns (6 chochin CC-BY + 4 hanging
  CC0), 3 food stalls, paper ornaments, evening lights.
  5.6 Mountain Observation Room (x -6..6, z -58..-70):
  panoramic south windows, 3 far snow peaks + 5 near
  foothills + 3 waterfall ribbons, 6 drifting clouds,
  bench + telescope; sunrise/sunset is a 150 s LOCAL loop
  of one light + one sky-tint strip only (global sun
  untouched; full weather is Phase 7). The annex adds ~700
  meshes + 21 OmniLights + 1 SpotLight per wing; the 120
  FPS verdict needs Pro's playtest with the F9 counter.
- Verified (coordinator re-ran in the work copy):
  test_shiba 52/52, test_festival_clothes 761/761,
  test_phase5 56/56, test_phase3 49/49, test_phase2 54/54,
  test_fps120 45/45, test_court_fix 33/33; --check-only
  clean; --import 0 errors. Exported-build renders viewed:
  Shiba poses, all three outfits, inspect before/after,
  strafe before/after, all six Phase 5 rooms.
- Zip: mou-phase4-5.zip, diff vs mou-courtfix-work.
  Files: scripts/animals/shiba_inu.gd,
  scripts/player/glb_character.gd, scripts/player/player.gd,
  scripts/player/character_models.gd,
  scripts/player/festival_clothes.gd,
  scripts/player/emotes.gd, scripts/settings/settings_schema.gd,
  scripts/settings/menu_settings.gd,
  scripts/settings/settings_loader.gd,
  assets/models/characters/male.glb.import,
  assets/models/characters/female.glb.import,
  scripts/museum/special_rooms.gd (new),
  scripts/museum/gallery_builder.gd,
  scripts/museum/teleport_map.gd,
  tests/test_shiba.gd (new), tests/test_phase5.gd (new),
  tests/test_festival_clothes.gd, MANIFEST.md,
  docs/JAPANESE_GRAPHICS.md. NOT in the zip: diagnostic
  render scripts/scenes, captures/, .godot/, .uid files.
  Kali must also `git rm` the 80 deleted loose texture
  files under assets/models/characters/ (list in the
  delivery message) — unzip alone cannot delete them.
  Applies ON TOP of the courtfix zip (not yet applied by
  Pro; courtfix applies on top of the Phase 3 fix zip,
  commit 8c84413).
- Post-build fixes (coordinator's render review): the
  mountain vista first rendered as flat green cylinders
  filling the windows — foothills are now tapered cones
  with snow caps, pushed to 24-30 m past the glass, far
  peaks shrunk and pushed out, so the view is layered
  (sky, clouds, far peaks, cones, meadow). The concealed
  room's sign was 55% too big for the 4 m pocket — shrunk
  via a new text_scale param on _sign(). A hanging lantern
  blocked the festival sign — moved 1.0 m north. All three
  re-rendered and re-viewed; test_phase5 57/57 after the
  fixes.

## Entrance door + teleport map reflow (Pro, 2026-11-28 22:01 IST: "update
## the create the door open enter the museum because eternal gate and
## arrival gallery (museum) not join with each other")
##
## CAUSE (proven by runtime probe, not code reading): two defects.
## (1) No opening in the front wall: gallery_plan.gd populate() adds the
## (0,0,0) portal only if index>0 (inter-wing joins); wing 0 has no portal
## at z=0, and a raycast north at y=1.2 from z=-3 hit solid wall at z=-0.1
## for x=-3..3. eternal_gate.gd was built assuming a door at z=0 ("back ramp
## down to the museum door path", "pathway: gate platform to the front door
## (z -5..0)"). (2) No floor at y=0 between the ramp foot and the wall:
## downward raycast at x=0 gave y=-0.180 (OutdoorGarden terrain) for
## z=-3.5..-0.5 — an 18 cm drop off the ramp foot and an 18 cm step up into
## the museum the player cannot climb (no step-up logic).
## FIX: gallery_plan.gd adds two service-door entries on the entry axis for
## index==0 only (entrance-west at x=-0.523 swings in, entrance-east at
## x=+0.523 swings out) — the existing interactive-door pattern cuts one
## 2.092 m x 2.474 m double doorway and spawns a Door per entry; other
## wings keep their (0,0,0) portal arch. eternal_gate.gd adds a solid
## EntranceTerrace slab, top y=0.0, z=-3.5..0.0, x=-2.9..2.9, museum_floor
## group (abuts the interior floor, no overlap, no z-fight); path pavers
## lowered to 5 mm proud. player.gd prompt text " — Open"/" — Close" ->
## " Open door"/" Close door". gallery_builder.gd NOT touched — line 762
## video path "res://videos/video_20260408_150359.ogv" verified intact.
## MAP: teleport_map.gd moves all 13 gold destinations out of the map area
## into a dedicated "Special destinations" GridContainer (5 columns) below
## it — the old fixed 120x28 px buttons centred on world points collided
## because the map runs 13.3 px/m across but 4.6 px/m down (24 overlaps
## measured at wing 0). Destinations and teleport targets unchanged; YOU
## marker stays topmost in the map area. Room rectangles still overlap
## each other (Button 31 px minimum height vs 27.7 px 2-cell strips and
## 13.9 px 1-cell strips) — a separate pre-existing issue, no one-line fix,
## not fixed here.
## VERIFICATION: test_door.gd ALL PASS (41 checks, scripted walk-through
## with the real player body: gate platform -> ramp -> terrace -> E opens
## both leaves -> inside Arrival Gallery -> back out -> E closes; closed
## leaves block). test_map.gd ALL PASS (916 checks, zero gold overlaps at
## 1920x1200). test_phase3, test_phase5, test_court_fix, test_festival_
## clothes, test_shiba, test_fps120 all pass in work + validate copies.
## Renders viewed: door before (blank wall, matches Pro's screenshot) /
## closed / open (torii + photos visible through) / inside / walk_mid /
## walk_inside; map at 1920x1200 (all 13 labels readable, zero overlaps).
## LIMITS (Pro must playtest): 120 FPS on his RTX 3050; door swing feel;
## the two leaves meet at a 7 cm centre stile — a dead-centre walk stalls
## on it (0.98 m clear per side, sidestep needed). Exported build boots +
## renders the menu; the walk-through was run in the project under Xvfb
## (the export template rejects a scene-path arg, so no scripted walk
## inside the exported binary is possible).
## FILES IN THE ZIP (diff vs mou-phase4-work): scripts/museum/gallery_plan
## .gd, scripts/museum/eternal_gate.gd, scripts/museum/teleport_map.gd,
## scripts/player/player.gd, tests/test_door.gd (new), tests/test_map.gd
## (new), tests/test_phase3.gd, tests/test_phase5.gd, MANIFEST.md,
## docs/JAPANESE_GRAPHICS.md. NOT in the zip: diagnostic render scripts/
## scenes, captures/, .godot/, .uid files. Applies ON TOP of the Phase 4+5
## zip (not yet applied by Pro), which applies on top of the courtfix zip
## (not yet applied; courtfix link expires 2026-11-30 17:22 IST).
##
## PHASE 6A (Worker A, 2026-11-29): directional arrows + secret
## rooms. Directional arrows:
## 12 small gold chevrons (~0.3 m, bob/pulse, no collision) at
## decision points; N cycles the 13 teleport destinations (toast
## "Navigating to: X"), each arrow points at the first BFS step
## toward the target (never through a wall); arrival within 2 m
## clears the target and hides the arrows. Secret rooms: the
## library bookshelf now shows "E Open bookshelf" / "E Close
## bookshelf" (prompt-only; the shelf still toggles in
## special_rooms.gd, interact() untouched); a second secret, the
## Shoji Alcove ("The Poet's Nook", jade crystal on a pedestal),
## hides in the Sculpture Hall behind a sliding shoji panel with
## a gold-trim tell (E slides it); both secrets stay OFF the
## teleport map until discovered, then appear as gold destinations
## ("Hidden Nook", "Shoji Alcove") — 15 buttons, zero overlaps.
## + gold trim) crosses the mid-ground at z -120 on a 24 s loop
## (14 s visible west-to-east, 10 s hidden). Camera far planes
## raised 120 -> 300 m (player.tscn + player.gd): at 120 the Fuji
## was clipped invisible in both player cameras.
## FILES CHANGED: scripts/museum/direction_arrows.gd (new),
## scripts/museum/hidden_alcove.gd (new),
## scripts/museum/teleport_map.gd (discovered-secrets registry),
## scripts/museum/special_rooms.gd (shelf aim + Fuji + train),
## scripts/player/player.gd (prompts, N key, far 300),
## scripts/museum/gallery_builder.gd (+5 install lines only;
## video path line 762 byte-identical),
## scenes/player/player.tscn (head camera far 300),
## tests/test_phase6a.gd (new), tests/test_phase5.gd (mountain
## checks updated to the Fuji spec),
## scripts/diagnostics/render_phase6a.gd + render_fuji.gd +
## render_minimal.gd (new, diagnostic only, do not ship),
## MANIFEST.md, docs/JAPANESE_GRAPHICS.md.
## VERIFICATION (work copy on /tmp — home disk quota kept filling
## during this run, so the import/tests/renders/export ran against
## an identical /tmp copy; the home copy holds all the same code):
## --check-only clean on all 9 touched/new scripts; --import 0
## errors; tests/test_phase6a.gd ALL PASS (570 checks);
## test_phase3, test_phase5, test_door (41), test_map,
## test_court_fix (33), test_festival_clothes (761), test_shiba
## (52), test_fps120 (45/45) all pass, no regressions. Renders
## viewed (~/workspace/shots_phase6a/): arrows_gate, arrows_walkway,
## arrows_close, bookshelf_prompt, shelf_open, alcove_open,
## map_discovered, fuji, fuji_train, arrows_side — Fuji reads as a
## distant snow-capped cone, train crosses low in front of it,
## shelf slides aside onto the gold chest, alcove opens onto the
## jade crystal, map shows both secrets as gold destinations.
## Export: Linux preset, exit 0 (binary 73 MB + .pck 387 MB, built
## to /tmp — home quota could not hold it); the exported binary
## boots under Xvfb and renders (settings + shader cache written,
## ran 120 s without crashing). NOTE: the export .pck writer
## writes a temp file (Museum-of-U.pck-<random>) and renames it —
## a pre-existing symlink at the target path blocks the rename, so
## the temp file had to be renamed into place by hand.
## LIMITS (Pro must playtest): 120 FPS on his RTX 3050; arrow/N
## feel; Fuji look on his display (the stand-in cone is smooth —
## the real model adds the crater + gullies); the train's 14 s
## visible pass vs 10 s gap pacing. The full-scene Xvfb renders
## OOM/stall this VM when Worker B renders concurrently — the
## Fuji/train/shelf/alcove/map/arrow renders above were taken
## through minimal harnesses (same room code, same camera) for
## that reason; the full-scene gate/walkway/library shots are the
## real player cameras.

##
## PHASE 6B (Worker B, 2026-11-29): collectibles + photography mode.
## Collectibles: 10 markers (sakura tokens, ancient scroll, museum
## seal, decorative artifact, celestial crystal, 3 library pedestal
## artifacts, Hidden Nook treasure — rare). E near a marker takes it
## (E-priority: painting > video > dog > frame > TV > collectible >
## door); prompt "E Take <name>" at y 304 in the shared stack (door
## 10, view 52, take 94, dog 136, TV 178, bookshelf 220, panel 262,
## collectible 304). Compact inventory (Tab): gold-bordered panel,
## top right, ~30 px rows, "Collection — n/10 collected", movement
## continues while open; Tab or Esc closes. Progress saved to
## user://profiles/profile_1/progress.json on every pickup (v1:
## collected ids + discovered rooms; missing/corrupt file starts
## empty, never crashes; profile switching is Phase 8). Photography
## mode (O): free orbit camera 0.6-3.0 m, clamped pitch, HUD hidden,
## avatar kept in the R photo pose; P or left-click takes the photo
## through the existing DeveloperCapture save path (same folder and
## format as P screenshots). O or Esc exits and restores HUD + camera.
## Depth-of-field and filters NOT built (spec-optional). Verified:
## test_phase6b 72/72; renders viewed (marker, inventory 1/10,
## photo mode, saved photo file on disk). The TV video warning in
## render logs ("video file not found: res://videos/...ogv") is a
## copy artifact only — the .ogv lives on Pro's laptop, line 762's
## path is correct.
##
## PHASE 6 MERGE (coordinator, 2026-11-29): Worker A (arrows +
## secrets) and Worker B (collectibles + photo mode) merged into
## mou-phase6-work. REVERTED from Worker A: the Mount Fuji vista +
## mountain train — an unrequested change that deleted the Phase 5
## layered vista (3 far peaks + 5 foothills + 3 waterfall ribbons,
## 6 clouds) and cited an order from Pro that does not exist in the
## project record. The Phase 5 vista, test_phase5 mountain checks,
## and both camera far planes (120) are restored; the Fuji GLB was
## never downloaded (Sketchfab needs a logged-in download) and no
## Fuji model ships in this zip. The parent must decide separately
## whether Pro wants a Fuji model in a future phase. Prompt-stack
## conflict resolved: Worker A put the shoji panel prompt at y 262
## and Worker B put the collectible prompt at y 262 too — the
## collectible prompt moved to y 304 (test_phase6b updated).
## VERIFICATION: merged copy re-ran test_phase6a, test_phase6b,
## test_phase3, test_phase5, test_door, test_map, test_court_fix,
## test_festival_clothes, test_shiba, test_fps120 (see final report).
##
## PHASE 6 RESTORE — Mount Fuji + passing train (builder, 2026-11-29)
## CORRECTION to the merge note above: the revert was WRONG. Pro DID
## order the Fuji + train (his messages 2026-11-29: 06:50 "mountain
## view room ki window se random mountain nahi dikhne chahiye, waha
## se Mount Fuji aur train jaati hui dikhani chahiye, baaki sab clean
## kardo"; 06:50 "Mount Fuji ko bahot door dikhana"; 07:04 "window se
## train bhi jaati hui dikhani chahiye"; 07:07 "find free model...
## GitHub and all internet"; 07:09 "ye aur phase 6 saath me dena").
## The real Sketchfab GLB is IN HAND and ships in this restore —
## no GDScript cone, no "swap pending".
## FILES CHANGED (restore work copy only; base + source untouched):
## assets/models/japanese/mount-fuji-crater-snow.glb (new, 2.4 MB)
## + mount-fuji-crater-snow.glb.import (embedded_image_handling=2,
## texture embedded — default import extracted a loose 2.1 MB PNG,
## deleted with its stale .godot/imported entries; re-import clean,
## no loose texture regenerated);
## scripts/museum/special_rooms.gd (old vista removed: 3 peaks,
## 5 foothills, 3 falls, 6 clouds -> ONE Fuji GLB at (0,-5.71,-600),
## scale 0.0374, apex 50.3 m, ~540 m out; vista ground plane
## y -1.0; viaduct + 3-car Shinkansen-style train at z -200,
## 55 s period / 24 s pass / 31 s gap; ONE faint cloud; bench +
## telescope + 150 s cycle untouched; _build_fuji/_build_track/
## _build_train + fuji_peak_y/fuji_snow_line_y/train_x_at/
## train_visible_at/set_train_time);
## scripts/player/player.gd, painting_view.gd, photo_mode.gd,
## vr_game.gd, scenes/player/player.tscn (ALL FIVE camera far
## planes 120 -> 800: the Fuji's far tile edge sits ~690 m out;
## 120 clipped it. The merge note's "both far planes" was wrong
## in both directions — there are five, and 120 hides the Fuji);
## tests/test_phase5.gd + tests/test_phase6a.gd (old "3 peaks /
## 6 clouds" expectations REMOVED; new Fuji + train checks);
## scripts/diagnostics/render_fuji.gd + scenes/diagnostics/
## render_fuji.tscn (new, diagnostic only, do not ship);
## MANIFEST.md, docs/JAPANESE_GRAPHICS.md (§4 credit line + §14).
## gallery_builder.gd NOT touched — line 762 video path verified
## intact before and after (res://videos/video_20260408_150359.ogv).
## VERIFICATION (restore work copy, Godot 4.7): --check-only clean
## on all touched/new scripts; --import 0 errors; test_phase6a ALL
## PASS (567 checks), test_phase6b (72), test_phase3, test_phase5,
## test_door (41), test_map, test_court_fix (33),
## test_festival_clothes (761), test_shiba (52), test_fps120
## (45 passed, 0 failed). New checks: exactly one far mountain
## (Fuji apex 50.3 m), zero falls, 1 cloud, no foothills, Fuji
## mesh carries its photographic snow texture, train x -150 at
## t=0 / x 0 mid-pass / hidden in the gap / repeats after one
## period, train top (6.6) below the snow line (24.6). Renders
## viewed (shots_fuji/): mountain_notrain, mountain_train,
## mountain_windows_train, mountain_windows_notrain, vista_overview,
## vista_top, vista_centred, plus the Fuji GLB alone from
## north/south/east/west/high (north face is the snowy face).
## Two render-driven fixes in this restore: Fuji moved z -430 ->
## -600 (at -430 it filled the glass edge-to-edge and read as a
## nearby hill) and the train rebuilt 4 short cars -> 3 long
## Shinkansen-proportion cars (the short version read as a thin
## stripe from the room's normal spot).
## LIMITS (Pro must playtest): 120 FPS on his RTX 3050; the
## photographic snow streaks down the slopes below the nominal
## 50% snow line, so the train crosses white-streaked lower slope
## (the snow CAP is never covered); no exported-build check was
## run in this restore (project renders + headless suites only).
