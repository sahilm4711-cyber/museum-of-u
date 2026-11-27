# Character proportions v6 — PUBG-like human proportions

## What Pro asked for (2026-11-27)

The v5 characters had detailed faces and clothes, but the BODY SHAPE still
read as blocky / stylised, not like a real human the way a PUBG player
looks. The silhouette and proportions were the problem, not the detail
level. This rebuild re-proportions the same built-in characters to a
realistic 7.5-head human canon. It is still a stylised character built
from primitives — it is NOT a sculpted mesh — but the silhouette, limb
lengths and torso shape now follow real human measurements.

## Old vs new measurements

Heights are unchanged (male 1.78 m, female 1.68 m). All numbers in metres.

### Male (1.78 m)

| Measurement | v5 (before) | v6 (now) | Real target |
|---|---|---|---|
| Head height | 0.23 (round ball) | 0.237 (oval) | 1/7.5 of height = 0.237 |
| Head width | 0.23 | 0.18 | ~0.75x head height |
| Head centre height | 1.64 | 1.66 | — |
| Shoulder joint spacing | 0.54 | 0.45 | ~2 head-heights (0.47) |
| Torso | one cylinder, 0.41 wide x 0.41 deep (round tube) | chest 0.40 wide x 0.24 deep + waist 0.36 x 0.22, elliptical (depth 0.6x width) | chest depth ~0.24 |
| Hip joint height (leg length) | 0.85 (47.8% of height) | 0.89 (50.0%) | 50% of height |
| Knee height | 0.41 | 0.445 (mid-leg) | mid-leg |
| Arm: shoulder joint | 1.44 | 1.46 | ~0.82x height |
| Arm: fingertips | 0.79 (at hip level) | 0.71 (mid-thigh is 0.67) | mid-thigh |
| HandAnchor (right hand) | (0.03, -0.60, 0) | (0.03, -0.655, 0) | follows the longer arm |
| Shoe length | 0.27 | 0.28 + toe | ~0.27 |

### Female (1.68 m)

| Measurement | v5 (before) | v6 (now) | Real target |
|---|---|---|---|
| Head height | 0.21 (round ball) | 0.224 (oval) | 1/7.5 of height = 0.224 |
| Head width | 0.21 | 0.168 | ~0.75x head height |
| Head centre height | 1.55 | 1.57 | — |
| Shoulder joint spacing | 0.47 (0.61 incl. sleeves) | 0.39 | ~0.39-0.41 |
| Torso | bodice 0.32 tall, waist barely narrower than chest | bodice 0.44 tall (1.00-1.44), chest 0.33 wide, waist 0.27 wide, depth 0.63x width | waist/hip ~0.75 |
| Hip joint height (leg length) | 0.67 (40% of height) | 0.84 (50.0%) | 50% of height |
| Knee height | 0.34 | 0.42 (mid-leg) | mid-leg |
| Arm: shoulder joint | 1.39 | 1.375 | ~0.82x height |
| Arm: fingertips | 0.77 (well above mid-thigh) | 0.67 (mid-thigh is 0.63) | mid-thigh |
| HandAnchor (right hand) | (0.025, -0.57, 0) | (0.025, -0.62, 0) | follows the longer arm |
| Dress hem | 0.50 | 0.42 (knee-length), flare widened (bottom r 0.30) so the knees stay inside it at full walk swing | — |

## What changed per file

- `scripts/player/character_models.gd` — the rebuild. Same function names
  and signatures; the v5 face / hair / clothes are kept, only
  re-proportioned (head is now an oval: scaled sphere; face placement
  uses ellipsoid math in `_front_z`; cloth-fold strips take ellipse
  radii in `_strip`). New node: male `Waist` (separate tapered segment).
  All pivot / node names the player, walk cycle and emotes use are kept
  (`LegLeftPivot`, `LegRightPivot`, `ArmLeftPivot`, `ArmRightPivot`,
  `HandAnchor`, `Head`, `Hair`); `HandAnchor` is still a child of
  `ArmRightPivot`; head + hair are still under the `Head` node, so
  first-person hiding is unchanged.
- `scripts/player/walk_cycle.gd` — one retune: `STRIDE_LENGTH` 0.7 -> 0.82.
  A step is 2 * leg * sin(0.5 rad swing): male leg 0.89 m -> 0.85 m,
  female leg 0.84 m -> 0.80 m, so 0.82 keeps the feet planted instead of
  sliding. Nothing else in the walk cycle changed.
- `scripts/player/emotes.gd` — NOT retuned. `SIT_DROP` 0.42 still puts
  the seated hip at ~0.42-0.47 m and the sit leg fold (1.35 rad) is
  unchanged, so G/X/R/I work as before.

## player.gd — no change needed (nothing deferred)

Checked and deliberately NOT changed: the first-person camera sits at a
fixed neck height (1.6 m) in the player scene, independent of the avatar,
and the head centres only moved 0.02 m, so no camera / eye-height change
is required. The third-person boom is also untouched.

## Test results (Godot 4.7 headless)

New test `test_proportions.gd` (validate copy only, not shipped):

- **Female: ALL PASS — 72 checks, 0 script errors.**
- **Male: ALL PASS — 72 checks, 0 script errors.**
- v4 regression suite: female ALL PASS, male ALL PASS.
- Emote suite (female): ALL PASS (G wave, X sit, R photo, I inspect).
- Proportions verified numerically per choice: height, head height
  ~= height/7.5, head oval, legs 50% of height, knee at mid-leg,
  shoulder width, fingertips at mid-thigh, elliptical torso, waist <
  chest, FPP hide/show, walk phase tracking distance at the new stride,
  K take + put-back, companion equally proportioned.

## Two test flakes found while regressing (NOT caused by this change)

- The dog suite's pet-prompt cluster ("E Pet dog" not visible, E does
  not pet) fails intermittently in the ORIGINAL code too: reproduced
  with the identical 5 failures in a pristine control copy with no
  reshape changes. Cause is the random dog position — the player's
  placement can put the line-of-sight ray through a wall/furniture.
  Pre-existing, out of scope for this change.
- The dog suite's trot check samples the leg rotation every 30 render
  frames, which aliases the trot sinusoid in headless mode (measured
  0.00-0.09 on failing runs, 0.49-0.50 on passing runs, same code).
  Re-running with every-frame sampling: ALL PASS, trot swing 0.50.
  The legs trot correctly; the check's sampling is the problem.

## Known limits (honest)

- Still primitives, not a sculpted mesh: the silhouette is now
  human-proportioned, but the surfaces are still smooth shapes, not
  sculpted anatomy. A real `.glb` model remains the only route to a
  truly PUBG-like rendered character (Pro stopped that route on
  2026-11-27 and chose this reshape instead).
- Sitting is a visual pose only (as in v5): the leg rotates as one
  piece from the hip — there is no knee joint — so the feet float
  ~0.25 m while seated.
- Fingers are fixed boxes and do not curl; the face does not animate.
