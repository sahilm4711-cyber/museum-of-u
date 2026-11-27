# GLB characters (CharacterCreator, CC0)

The player and the companion can be real rigged models instead of the
GDScript-built primitive characters. Drop the two files in
`assets/models/characters/` and the game uses them automatically
(`scripts/player/character_models.gd` `_load_exported`); delete them and
the built characters come back.

## The models

| file | source | licence |
| --- | --- | --- |
| `male.glb` (5.0 MB) | CharacterCreator `output/base_body_anim.glb` + hair `hair_short02` + `briefs`, `tshirt`, `jacket`, `jeans`, `shoes` | CC0-1.0 |
| `female.glb` (4.9 MB) | CharacterCreator `output/base_body_anim.glb` + hair `hair_long01` + `panties`, `bra`, `dress`, `shoes` | CC0-1.0 |

CharacterCreator is https://github.com/kblood/CharacterCreator (repo code
GPL-3.0-or-later, but the generated `output/*.glb` files are CC0-1.0 — using
an exported `.glb` as game data is clean; no repo code is copied into the
game). The dog Momo is not from this repo — she stays GDScript-built.

## Why the GLBs are baked, not the raw files

The raw `output/base_body.glb` / `base_body_anim.glb` do **not** import
into Godot 4.7: they declare `extensionsRequired ["KHR_mesh_quantization"]`
and Godot rejects them ("required extension 'KHR_mesh_quantization' is not
supported"). The shipped files are therefore produced by a two-step bake:

1. **Dequantize** (`dequantize_glb.py`, pure Python): every normalized
   integer accessor (int8 / uint8 / int16 / uint16) is decoded to float32,
   fresh bufferViews are written, min/max recomputed, sparse accessors and
   all-zero morph targets handled, and `KHR_mesh_quantization` is removed
   from `extensionsUsed` / `extensionsRequired`.
2. **Merge + bake** (`merge_character.py`, pure Python, per gender):
   - the gender morph (`gender_male` / `gender_female`, weight 1.0) is
     baked into POSITION / NORMAL of every mesh and all 92 morph targets
     are dropped (the morphs made `mesh.get_aabb()` return 2.37 m for a
     1.66 m body — the baked file measures correctly);
   - the gender joint offsets from `base_body.joints.json` are baked into
     the skeleton joint translations (global-space, composed top-down) and
     every skin's inverse bind matrices are recomputed;
   - the hair + garment meshes are re-skinned onto the body skeleton and
     merged into `base_body_anim.glb` (12 clips);
   - unreferenced accessors / bufferViews are dropped and the BIN rebuilt.

Outfit colours baked in: jacket tan #8a7350, tshirt blue #2f5f9e, jeans
blue #3d5f8c, dress dark red #7a2434. Jacket + tshirt layering and any
garment clipping still need a visual check (headless cannot see it).

## Measured facts (do not guess these)

- Neutral body 1.659 m tall (vertex data; head joint 1.5146, pelvis 0.874,
  feet at y=0). Baked male 1.753 m, baked female 1.601 m; the loader
  scales them to 1.78 / 1.68 m (same as the reshaped built characters).
- The character faces **+Z**; the game expects -Z forward, so the loader
  turns imported CC-rig models by PI (`_setup_glb_avatar`).
- 53-bone skeleton, 12 clips: fall, idle, idle_breathe, idle_fidget,
  idle_look, jump, land, run, strafe_left, strafe_right, walk,
  walk_back. Clips are **in place** (no root motion — the Root bone only
  bobs a few millimetres), so playback is scaled to the ground speed:
  walk 1.3032 m/s, run 2.9141 m/s. The GLB stores every clip as
  LOOP_NONE; the loader sets LOOP_LINEAR on the looping clips at runtime.
- Bone local frames are heavily rotated (thigh rest euler about
  (-0.28, -2.66, 2.88)) — emote poses are computed as global-space
  delta rotations, never as guessed local axes (see below).

## How the game drives them

- `scripts/player/character_models.gd`:
  - `_normalize_imported` now measures height from **vertex data**
    (`_vertex_aabb`), not `mesh.get_aabb()` — the morph-AABB trap above.
  - `_setup_glb_avatar` (new): PI facing flip for CC rigs, LOOP_LINEAR
    on the looping clips, starts "idle" (preview + companion are alive),
    and adds a plain Node3D `HandAnchor` to the avatar. The GLB driver
    positions it every physics frame from the hand bone's global
    position and the skeleton's global basis, so the frame hangs
    straight below the hand and faces the player — the same placement
    the built characters use. (A BoneAttachment3D was tried first and
    rejected: its own transform is ignored in this Godot build, so the
    frame ended up above and behind the hand.)
  - `hide_first_person_parts` also hides the GLB face parts (eyes, brows,
    lashes, teeth, tongue) and sets the `fpp_head_hidden` meta;
    `show_all_parts` clears it.
- `scripts/player/glb_character.gd` (new, RefCounted, mirrors
  `emotes.gd`'s API): owns the AnimationPlayer clips (idle / walk / run /
  jump / land, speed-scaled to the ground speed) and the bone-pose emotes.
  It also keeps the `HandAnchor` on the right hand every physics frame
  (position = the hand bone's global position, basis = the skeleton's
  global basis, so the frame hangs below the hand). During an emote the
  player is stopped (`stop(false)` leaves the bone poses alone — verified), the current pose is captured, the emote's
  target local rotations are computed top-down as
  `parent_target_global^-1 * (delta * parent_target_global * captured_local)`
  so children compensate for their parents (calves stay pointing down
  while thighs fold forward), and on finish every touched bone is
  restored and the clips resume. Movement cancels an emote; crouching
  cancels sitting. First-person head hiding: while the
  `fpp_head_hidden` meta is set, the head bone is scaled to ~0 every
  frame (the Body mesh's head cannot be hidden by name).
- `scripts/player/player.gd`: routes G / X / R / I to the GLB driver
  when `GlbCharacter.is_glb_avatar(avatar)` (Skeleton3D + AnimationPlayer
  present), cancels it on painting view / video panel / character switch,
  and steps it instead of the pivot emotes for GLB avatars. K take /
  put-back, the teleport map, MAP / CHARACTER buttons, doors, dog
  petting (E) and painting view (E) are unchanged — they work on the
  HandAnchor / avatar the same way for both character kinds.

## Key map (unchanged)

WASD move, Shift sprint, Space jump, C/Ctrl crouch, F flashlight,
E interact (dog pet 2.2 m + line of sight > painting view > TV > door),
M teleport map, V first/third person, K take/put-back a frame (single
press, standing still), G wave, X sit/stand, R photo pose, I inspect
artwork, Esc/mouse release.

## Known limits (headless cannot verify these — Pro's playtest)

- How the models actually look (face, outfit layering, jacket + tshirt
  clipping, hair), and the third-person feel with real input.
- The emote poses were tuned by measuring bone positions headless (hand
  above the shoulder for the wave, thighs forward for the sit) — they
  read correctly in the numbers, but the look needs eyes on it.
- Sitting is a visual pose only (the collision capsule does not shrink),
  same as the built characters.
- Godot's `Skin.get_bind_pose()` returns the **inverse** bind matrix,
  not the bone's global rest transform — `bind_pose.inverse()` equals
  the bone global rest exactly. The skinned position is
  `sum(w * bone_global * bind_pose * vertex)` (no extra inverse).
- A `BoneAttachment3D`'s own transform is ignored in this Godot build:
  its global basis is always the attached bone's current pose, so it
  cannot be used to orient the hand anchor — the driver positions a
  plain Node3D anchor instead.
- The foot bone's swing range relative to the body is the **step**
  length (~0.65 m), not the stride (1.30 m = two steps); the no-slide
  check is the body travel per walk cycle (1.27 m measured vs 1.30 m
  clip stride).
