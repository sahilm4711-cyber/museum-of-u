# Character select (v4.2: emote keys G / X / R / I) + teleport map

Two features added on top of Museum of U V1.0 (Godot 4.7, MIT code).

## 0a. NEW in v4.2 — character emotes: wave, sit, photo pose, inspect

Four new keys, all previously free — no old key changed. **K still takes
/ puts back a photo frame exactly as before.**

- **G — Wave:** stand still and press **G** — the character raises the
  right arm and waves for about 2 seconds, then relaxes. Walk away and
  the wave stops at once.
- **X — Sit / stand:** press **X** to sit where you stand (legs fold,
  body lowers, arms rest). Press **X** again to stand up. Walking or
  crouching ends the sit. (X used to toggle the diagnostics overlay;
  the overlay is still on the controller debug button.)
- **R — Photo pose:** stand still and press **R** — both arms rise like
  holding a camera for about 1.5 seconds, then drop. Good for a
  screenshot while the character faces the museum.
- **I — Inspect artwork:** stand still near a photo frame and press
  **I** — the character turns to face the frame and leans in for about
  3 seconds, then relaxes. Far from any frame, **I does nothing**.

Emotes blend in and out smoothly and never fight the walk cycle: the
moment you move, the pose ends and the legs go back to walking. They
work for both the male and the female character, in first- and
third-person, and while holding a frame.

## 0b. NEW in v4.3 — Momo the Shiba Inu dog

A Shiba Inu lives in the entrance area of the museum. Her name is
**Momo** — you can see it floating above her — and she rests on a woven
mat off to the side of the arrival gallery, never in the way of the
entrance. She is built from code like the visitor characters (orange
back, cream chest and muzzle, pointed ears, curled tail, four legs with
paws), so there is nothing extra to download.

**What she does on her own:** Momo wanders the arrival gallery,
walking from place to place with a real diagonal trot, stopping to look
around, sometimes sitting down, and sometimes walking home to her mat
for a nap. She never walks through walls, furniture or paintings, and
she never gets stuck — if something blocks her she picks a new place
to go. Her tail wags slowly when she is calm.

**Pet her — press E:** walk up to Momo and the game shows **"E Pet
dog"**. Press **E once** and she sits down, wags her tail fast and
tilts her head happily. Then she follows you around the entrance area
for about 30 seconds, keeping a little distance, before wandering off
again on her own. Pet her again and the 30 seconds start over.

**The E key rule (E is shared with doors):** the dog wins E **only
when she is close by** (within about 2 metres, with nothing between
you and her). Everywhere else, E opens and closes doors exactly as
before — nothing about doors changed. So you can never pet Momo
through a wall, and you can never accidentally open a door while
trying to pet her.

**Other things to know:** Momo has real collision — you can walk
around her but never through her, and she walks around you too. If
you teleport to another wing, she stays at the entrance and waits;
she never teleports after you.

## 0c. NEW in v5.1 — interactive painting viewing: press E near a frame

Walk up to any photo frame on the wall and the game shows **"E View
painting"** — right above the **"Press K to take this frame"** prompt,
so you see both at once and never mix them up. Press **E** and the
camera glides over to the painting (about half a second) and the
painting fills the screen. A panel at the bottom tells you what the
photo actually is:

- **Title** — the photo's file name (for example `art13`)
- **Album** — the folder it lives in (for example `Sample`)
- **Size** — the photo's pixel dimensions (for example `2752 × 1536 px`)

No artist, year or description is shown — those are not invented for
your personal photos, because the museum has no such information
about them.

**While you are looking at a painting:** move the mouse to look around
it, roll the mouse wheel (or press **+** / **−**) to zoom in and out,
and just stand still — you cannot walk away by accident. The painting
stays on the wall the whole time; viewing never takes it down. Press
**ESC** (or **E** again) and the camera glides back to exactly where
you were standing.

**Which E wins?** E is shared with the dog and the doors, so the game
picks in this order: if a painting is already open, E closes it; if
Momo is close by, E pets her; if you are facing a wall frame, E opens
the painting view; otherwise E opens or closes a door, exactly as
before.

## 0d. NEW in v5.2 — video TVs: press E near a TV

Three televisions hang on the museum walls — one in the reception
(Arrival Gallery), one in the main gallery (Sculpture Hall) and one
in the Garden Lounge. Each is a real 3D screen (1.6 m × 0.9 m, dark
frame) mounted at eye height, facing into the room.

Walk up to a TV and the game shows **"E Watch video"** — below the
dog prompt, so all five prompts stack door / view / take / dog / TV
without overlapping. Press **E** and a compact control panel opens:

- **Play / Pause** — pauses or resumes what the TV is showing
- **Restart** — starts the video from the beginning, or the slideshow
  from the first photo
- **Volume slider** — the video's sound, 0–100%
- **Close** — or press **ESC** (or **E** again)

While the panel is open you stand still — you cannot walk away by
accident — and the mouse is free to click the buttons. Closing the
panel does not stop the TV: it keeps playing behind you.

**What does a TV play?** Each TV has its own configured video
(`videos/` in the game files). The museum ships with **no video
files**, so out of the box every TV plays a slow slideshow of the
photos hanging in its own wing — a new photo every 5 seconds with a
small title card naming it. That is the fallback, and it is
deliberate: the screen is never black. To put your own video on a
TV, convert it to Ogg Theora (`.ogv` — the only video format Godot
plays; `.mp4` does not work) and drop it in `res://videos/`, then
point that TV's config at it:

`ffmpeg -i my-video.mp4 -c:v libtheora -c:a libvorbis my-video.ogv`

**Which E wins?** E is shared with the dog, the paintings and the
doors, so the game picks in this order: if a painting is already
open, E closes it; if a video panel is open, E closes that; if Momo
is close by, E pets her; if you are facing a wall frame, E opens the
painting view; if you are facing a TV, E opens the video panel;
otherwise E opens or closes a door, exactly as before.

**The TV Room:** a dedicated screening room off the east side of
the Arrival Gallery — walk through the wide arch in the wall just
east of the entrance (or press **M** and tap **TV Room** on the map).
Inside: a large main screen on the east wall (2.4 m × 1.35 m) plus
three more TVs (North 1, North 2, South), two benches facing the
main screen, and dimmer, warmer light than the galleries. Every TV
in the room works the same way — walk up, press **E**, Play/Pause,
Restart, Volume, ESC to close.

**The Japanese theme:** the whole museum is dressed Japanese. A
red **torii gate** stands on the entrance walkway just north of
where you spawn. Walls carry warm **shoji** paper panels with wood
lattice, floors are warm wood, and the TV Room floor (plus a mat at
the entrance) is **tatami**. **Paper lanterns** glow warm along the
entrance walkway and in the TV Room, and the sun itself is tinted
warm to match. **Cherry blossom** trees stand at the entrance and in
the garden corner; **bamboo** planters line the gallery walls. The
**koi pond + zen garden** is in the Garden Lounge's south-west
corner — walk through the Sculpture Hall into the Garden Lounge and
look at the far corner: a stone-rimmed pond with three koi swimming
slow circles, and raked sand with three rocks beside it.

**Butterflies:** live butterflies fly in every room — one per
public room plus the TV Room (5 in the entrance wing, 4 in other
wings), plus extras near the entrance blossom and the garden corner.
They are orange, blue, white and pink, drifting in slow circles with
a soft up-and-down bob and wings that visibly flap. They never land,
never block you, and never leave their room — just look up a little
while you walk.

## 0. NEW in v4 — real walking, step by step + take a frame in hand

**Real walk cycle:** the character no longer glides with stiff legs.
Legs step alternately from the hips, arms swing opposite to the legs,
the body bobs twice per stride and leans slightly forward while moving.
The step speed matches the walking speed, so the feet plant and step
instead of sliding. When you stop, the legs settle back to neutral. The
entrance companion stands still with a subtle idle breathing sway.

**Take a photo frame in hand — press K once:** walk up to any photo
frame on the wall. When you are close and facing it, the game shows
**"Press K to take this frame"**. Press **K once** while standing still
and the character takes the frame in hand and holds it (the wall slot
is left empty). Walk around with it — it stays in the hand while you
walk. To put it back, walk to the empty spot on the wall; the prompt
says **"Press K to put it back"** — press **K once** and the character
sets the frame back in the wall, exactly where it came from.

**The K key rule (K is a free key):** K only takes / puts
back a frame when you are **standing still** next to a frame (or holding
a frame near its empty wall slot). **While you are moving, K does
nothing** — it never grabs a frame by accident. No mouse
click and no double-press is needed: one K press toggles take / put
back. If you change character from the CHARACTER button while holding
a frame, the frame goes back to its wall slot first, so it is never
lost. The controls hint lists: `K, standing still near a frame: take
it — press K again to put it back`.

## 1. NEW in v3 — MAP and CHARACTER buttons on screen

While you are walking in the museum you can now **see** two big buttons
at the top right of the screen: **MAP** and **CHARACTER**.

- **MAP** — opens the same teleport map as the **M** key. The map lists
  **every room in the wing** as a labelled button — Arrival Gallery,
  Sculpture Hall, Garden Lounge, Cross Gallery, Back Hall, Storage,
  Preparation, the **TV Room** (entrance wing only), the annex
  Collection Gallery (Northlight Studio / Print Cabinet / Park
  Loggia), Plant Room and Pipe Passage — **any room, tap
  it and you appear in the middle of its floor**. Your current room is
  gold, a **YOU** marker shows where you stand, and **< Previous wing** /
  **Next wing >** browse other wings.
- **CHARACTER** — pauses the game and re-opens the **"Who are you?"**
  Male / Female select (with the turning 3D previews). Pick the other
  character and **you become that character, and the entrance companion
  becomes the one you were** — the companion stays standing at the
  entrance in the same spot. **Back to museum** resumes the game. Your
  choice is saved, so the next visit starts as the character you picked.

**How to tap the buttons:** while you walk, the mouse is captured for
looking around, so a click cannot reach a button straight away. **Click
once anywhere to free the mouse, then tap MAP or CHARACTER.** Clicking
empty space again locks the mouse back for looking around. (On a touch
screen, tap the button directly.) The buttons hide while the map, the
menu or the character select is open, and in VR.

## 1. "Who are you?" — male / female select, third-person (PUBG-style)

**Where:** Main menu → **New visit**. The screen asks **"Who are you?"**
and shows two big cards — **Male visitor** and **Female visitor** — each
with a slowly turning 3D preview of the character, its name and a short
description. Click one, then **Start**. That is the character YOU walk
the museum as.

**Third-person view (default):** you see your whole character from
behind, like PUBG — head, hair, arms, torso, legs, shoes. The mouse
orbits the camera around your character, WASD moves you relative to the
camera, and your character turns to face the direction you walk. Press
**V** to switch to first-person (head and hair hidden, body visible when
you look down, exactly like v1); press **V** again to go back to
third-person. The controls hint lists `V: First / third person`.

**Both characters are always in the museum:** whichever character you
pick, the OTHER one is standing at the entrance, facing you as you walk
in — pick the male and the female is waiting there; pick the female and
the male is waiting there. The companion only stands there: if you
teleport to another wing with the **M** map, the companion stays at the
entrance. If you walk far away and come back, the companion is still
there.

**Your choice is remembered:** it is saved in `user://character.json`
(next to the saves, in the "Photo Museum" user folder) and applies to
every new visit until you change it on the New visit screen.

**The characters:** built-in stylized visitors, made from code (no binary
files, so they work in every build):

- **Male visitor** — short dark hair, teal shirt, dark trousers, 1.78 m.
- **Female visitor** — long dark hair, rose top, cream dress, 1.68 m.

### Using real makehuman-js characters instead (optional upgrade)

makehuman-js (https://github.com/makehuman-js/makehuman-js) is a
JavaScript browser library — it cannot run inside Godot. The game is ready
for its output: if a model exists at
`assets/models/characters/male.glb` or `assets/models/characters/female.glb`
(`.gltf` or `.obj` also work), that model is used instead of the built-in
one — for the player AND for the entrance companion — automatically scaled
to the right height with its feet on the floor.

Steps to make one (in a desktop browser, ~10 minutes):

1. Clone the example and install it:
   `git clone https://github.com/makehuman-js/makehuman-js-example`
   `cd makehuman-js-example && npm install && npm start`
2. In the browser UI, set the **Gender** slider (0 = female, 1 = male) and
   shape the face/body with the modeling sliders. In the **Wardrobe**
   panel, add hair, eyes and clothes (the example defaults to a female
   character in a sportsuit with hair).
3. Click **downloadObj** in the UI to download the body as an `.obj` file.
   Note: this exports the body mesh only. Hair and clothes are separate
   pieces — export them too if the UI offers them, or dress the character
   in Blender.
4. Open the `.obj` in Blender, add/keep hair and clothes, then
   **File → Export → glTF 2.0 (.glb)**.
5. Copy the result to `assets/models/characters/male.glb` (or
   `female.glb`) in this project and re-export the game. If no file is
   present, the built-in character is used — nothing breaks.

Licence note: makehuman-js code is AGPLv3, its generated outputs are CC0,
and the MakeHuman data stays under the MakeHuman project licence. The
built-in characters in this repo are original code, not MakeHuman data.

## 2. Teleport map

**Button: MAP (top right) or key: M** (also listed in the controls
hint, top right). The game pauses and a map of the current wing opens.

**What you see:** every room of the wing as a labelled button, drawn in
its real position and size from the same `GalleryPlan` data that builds
the museum — Arrival Gallery, Sculpture Hall, Garden Lounge, Cross
Gallery, Back Hall, Storage, Preparation, the annex Collection Gallery
and the Plant / Pipe rooms when the wing has them. Your current room is
highlighted gold and a **YOU** marker shows where you stand.

**How to teleport:** click any room. The map closes and you appear in the
middle of that room's floor. **< Previous wing** / **Next wing >** browse
other wings — the museum is endless, so you can jump to any wing number,
including wings you have never visited. The wing's geometry is loaded
before you are moved, so you never fall through an unloaded floor. The
entrance companion stays where it is when you teleport.

**Technical notes**

- The map reads the wing layout from `GalleryPlan` (the same plan the
  builder uses), so it always matches the museum you are walking in,
  including the layout variant of each wing.
- Odd-numbered wings are built mirrored (the builder flips them), and the
  map flips them back, so the map matches the world.
- Teleporting far away is safe: `MuseumManager.teleport_player_to()`
  loads the destination wing's chunks first, then raycasts down to find
  the floor before moving the player.
- The companion is a child of the `MuseumManager`, not of a wing, so it
  is never unloaded; `rebase_if_needed()` shifts it with the wings so it
  stays at the entrance even after walking many wings away.

## Files changed

See `MANIFEST.md` in the project root. No photo loading code was touched,
no new paid dependencies, and the MIT `LICENSE` file is unchanged.

## How to test on Kali (after re-exporting)

1. Start the game → **New visit** → the screen asks **"Who are you?"**
   and both character previews turn slowly. Pick **Female visitor** →
   **Start** → you see her from behind (rose dress, long hair) and the
   **male is standing at the entrance facing you**.
2. Walk with WASD — she turns to face the direction she walks; move the
   mouse — the camera orbits around her.
3. Press **V** → first-person (no body on screen except when you look
   down). Press **V** again → third-person, whole character visible.
4. Press **M** → map opens, game paused, your room is gold, **YOU** marker
   is where you stand. Click **Sculpture Hall** → you appear there; the
   companion is still at the entrance (walk back or teleport to wing 0
   Arrival Gallery to check).
5. Quit, restart, **New visit** → the female choice is remembered.
6. Repeat with **Male visitor** → the **female** is waiting at the
   entrance.
7. While walking, look at the top right: the **MAP** and **CHARACTER**
   buttons are there. Click once to free the mouse, then tap **MAP** →
   the map opens with every room; tap the annex room
   (Northlight Studio / Print Cabinet / Park Loggia) → you appear
   there. Tap **CHARACTER** → the "Who are you?" select opens; pick
   **Male visitor** → you are now the male, the **female is standing at
   the entrance**, then **Back to museum** resumes the game.
8. Walk with WASD and watch the character's legs: left and right legs
   step one after the other, arms swing the opposite way, the body
   bobs a little — and the feet step without sliding. Stop: the legs
   come back to standing straight.
9. Take a frame: walk up to any photo on a wall until **"Press K to
   take this frame"** appears, stand still and press **K once** → the
   character holds the frame in the right hand (you can see it in
   third-person) and the wall slot is empty. Walk around with it. Walk
   back to the empty slot until **"Press K to put it back"** appears,
   press **K once** → the frame is back on the wall. While walking,
   press S → you walk backwards, no frame is grabbed.
