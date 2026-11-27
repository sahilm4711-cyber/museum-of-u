# Character select + teleport map

Two features added on top of Museum of U V1.0 (Godot 4.7, MIT code).

## 1. Male / female character select

**Where:** Main menu → **New visit**. Two cards, each with a slowly turning
3D preview of the character, its name and a short description. Click
**Male visitor** or **Female visitor**, then **Start**.

**What changes in the game:** the museum is first-person, so there is no
body on screen most of the time. The chosen character is the body you see
when you look down (arms, torso, legs, shoes) and the character on the
New visit screen. The head and hair are hidden in first person so they
never block the camera. The choice is saved in `user://character.json`
(next to the saves, in the "Photo Museum" user folder) and applies to every
new visit until you change it on the New visit screen.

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
one, automatically scaled to the right height with its feet on the floor.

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

**Key: M** (also listed in the controls hint, top right). The game pauses
and a map of the current wing opens.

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
before you are moved, so you never fall through an unloaded floor.

**Technical notes**

- The map reads the wing layout from `GalleryPlan` (the same plan the
  builder uses), so it always matches the museum you are walking in,
  including the layout variant of each wing.
- Odd-numbered wings are built mirrored (the builder flips them), and the
  map flips them back, so the map matches the world.
- Teleporting far away is safe: `MuseumManager.teleport_player_to()`
  loads the destination wing's chunks first, then raycasts down to find
  the floor before moving the player.

## Files changed

See `MANIFEST.md` in the project root. No photo loading code was touched,
no new paid dependencies, and the MIT `LICENSE` file is unchanged.

## How to test on Kali (after re-exporting, see below)

1. Start the game → **New visit** → both character previews turn slowly.
   Pick **Female visitor** → **Start** → look down: rose dress and legs.
2. Press **M** → map opens, game paused, your room is gold, **YOU** marker
   is where you stand. Click **Sculpture Hall** → you appear there.
3. On the map, click **Next wing** twice and click a room → you teleport
   to that wing; photos still load on the walls.
4. Quit, restart, **New visit** → the female choice is remembered.
