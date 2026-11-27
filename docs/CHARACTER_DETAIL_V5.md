# Character detail — v5 (male + female)

The built-in GDScript characters (used when no `male.glb` / `female.glb`
is dropped into `assets/models/characters/`) are now much more detailed:
a real face, styled hair, segmented limbs, hands with fingers, shoes
with toe caps, and outfit details. Still primitives only — no binary
assets — so every build keeps working exactly as before.

## What was added — both characters

**Face** (every part named `Head...`, so the first-person hide logic
hides the whole face together with the head):
- Eyes: white + coloured iris + pupil, slightly inset in the face.
- Eyebrows: thin, slightly angled.
- Nose: bridge + tip.
- Ears: flattened spheres on the sides of the head.
- Lips: upper lip + lower lip.

**Body structure:**
- Neck (tapered cylinder).
- Torso with a waist taper (cylinders with different top/bottom radii,
  not a straight box).
- Segmented legs: thigh + knee + shin under the same hip pivots.
- Segmented arms: upper arm + elbow + forearm under the same shoulder
  pivots.
- Hands with fingers: palm + four separate finger boxes + thumb on the
  outer side of each hand.
- Shoes distinct from the legs (different colour) with a toe cap.
- Cloth-fold hints: thin darker strips lying on the torso/skirt surface.

## Male (1.78 m)

- Styled hair: top volume + a three-piece fringe across the forehead,
  side volume, back hair, and a small tuft on top.
- Jacket (dark slate) with a cream shirt V underneath, lapels, a shirt
  collar (front + back), two buttons, and a belt with a gold buckle.
- Trousers with a darker shin shade; shoes with toe caps.
- Arms: jacket sleeves with a shirt cuff band at the wrist.

## Female (1.68 m)

- Long hair: fringe across the forehead, side locks, back hair flowing
  down to mid-back with a tapered tip, a gold hair tie band, and a gold
  hair clip.
- Dress: fitted bodice with a waist taper, flared skirt with a darker
  hem layer, a gold sash with a bow + knot at the front, a neckline trim,
  and three cloth-fold strips on the skirt.
- Cap sleeves on the shoulders; 3/4-length sleeves (bare forearms) with
  a cuff band.
- Small shoes with toe caps and heels.

## Deliberately kept identical

- Heights: male 1.78 m, female 1.68 m (AABB-checked in the test).
- Hip pivot positions: male (±0.09, 0.85, 0), female (±0.08, 0.67, 0).
- Shoulder pivot positions: male (±0.27, 1.44, 0), female (±0.235, 1.39, 0).
- `HandAnchor` position: male (0.03, -0.60, 0), female (0.025, -0.57, 0),
  still a child of `ArmRightPivot` — the K take-frame flow is untouched.
- Node names the player / walk cycle / emote code references:
  `LegLeftPivot`, `LegRightPivot`, `ArmLeftPivot`, `ArmRightPivot`,
  `HandAnchor`, `Head`, `Hair`.
- All public function names/signatures in `character_models.gd`:
  `build_avatar`, `hide_first_person_parts`, `show_all_parts`,
  `set_cast_shadows`. The imported-`.glb` path is untouched.
- No key, prompt, walk-cycle, emote, or take-frame behaviour changed.

## Known limits (honest)

- The models are still assembled from primitives — a detailed stylised
  person, not a sculpted mesh with individual fingers joints or a
  rigged face. Fingers are fixed boxes (they do not curl); the face does
  not animate (no blinking / mouth movement).
- The walk cycle, emotes, and sitting still move the limbs as single
  pieces from the hip/shoulder pivots; the knee/elbow are visual joints
  only — they do not bend independently.
- If a real sculpted model is ever wanted, drop `male.glb` /
  `female.glb` into `assets/models/characters/` and the game uses it
  instead (see `docs/CHARACTER_AND_MAP.md`).

## Verification (Godot 4.7 headless, this VM)

- `--check-only` on `character_models.gd`: clean.
- New `test_detail.gd` (museum scene level):
  - **Female: `TEST_DETAIL_RESULT: ALL PASS` — 73 checks, 0 SCRIPT
    ERRORs.** Avatar 69 meshes; height 1.668 m (expected 1.68 m);
    feet at y = 0; pivots and HandAnchor at the exact old positions;
    FPP hide/show correct; walk moves 3.83 m with 0.50 rad leg swing;
    K take + put-back works; companion equally detailed.
  - **Male: `TEST_DETAIL_RESULT: ALL PASS` — 74 checks, 0 SCRIPT
    ERRORs.** Avatar 70 meshes; height 1.773 m (expected 1.78 m).
- Regressions re-run in the same copy with the new models:
  - v4 suite (female): `TEST_V4_RESULT: ALL PASS` — 55 checks
    (walk cycle, K flow, V/M, companion).
  - Emote suite (female): `TEST_EMOTES_RESULT: ALL PASS` — 32 checks
    (G wave, X sit, R photo pose, I inspect).
- One environment note: `/tmp` on this VM was wiped mid-task, which
  deleted the Godot binary there; it was re-downloaded to
  `~/workspace/Godot_v4.7-stable_linux.x86_64` (4.7.stable) and the
  tests above ran with that copy. Nothing in the game code was affected.
