# Japanese Graphics Upgrade — v5.4 (Eternal Sakura Realm, Phase 1)

**Date:** 2026-11-28. **Base:** v5.3 merged (video TVs + TV Room + Japanese
theme + butterflies + GLB characters). **All v5.3 features preserved** —
nothing was removed or re-keyed. The only behaviour changes are visual:
real PBR floors/walls/ceilings, real models where the licence allows,
a furnished TV-room lounge, garden animals, and two hero butterflies.

## 0. The licence finding that reshaped this build — read first

During the model search, the home-model research found that **Quaternius
changed its licence on 2026-08-28**: the "Quaternius Asset License v1.0"
permits use in a product but **forbids redistributing the asset files
themselves** as a standalone asset or asset pack — which is what
committing `.glb` files to the public fork is. Its section 7 says changes
do not apply retroactively (files obtained before 2026-08-28 under CC0
stay CC0), but every Quaternius file in the model pack was downloaded on
2026-11-27/28, after the change. Poly Pizza still labels them "Public
Domain (CC0)" — that mirror label is stale; the author's own licence
governs. Independent confirmation: the cartopolis project's
`LICENSE-THIRD-PARTY.md` records the same change and the same conclusion
("Anything downloaded from Quaternius from now on is not [fine], and must
not be added to `assets/`").

**Consequence for this build:** no Quaternius file ships in this zip.
The slots that would have used Quaternius models use the v5.2
GDScript-built pieces instead (torii, shoji, bamboo, koi, lilypads,
rocks, benches, reception counter). The same block covers the pack's
rigged Shiba (so Momo stays GDScript-built), the Quaternius deer / fox /
cat (those garden slots stay empty), and the Quaternius animated
man/woman fallbacks. The separate research pack
(`~/workspace/mou-model-pack/`) still holds Quaternius GLBs — **do not
copy any of them into the repo**. If Pro wants the Quaternius look back,
the legal routes are: (a) use them only in a private build that is never
pushed, or (b) get written permission from Quaternius, or (c) find a
clean-licence replacement per slot.

## 1. What changed

### 1.1 Shell — real PBR floors, walls, ceilings (`gallery_builder.gd`)

The wing geometry is merged per-material meshes, so the shell change is
a material change, not a geometry change:

- **Cedar wainscot, 0.9 m high, in the public rooms (0, 1, 2, 3) and the
  TV Room.** `wall_finish()` returns the cedar PBR material below
  0.9 m; `wall_piece()` splits the wall boxes at 0.9 m (mirroring the
  room-7 cabinet-dado split at 0.60 m). Warm wood below, plaster above.
- **Wood plank floors in the galleries (rooms 0–3).** `envelope()`
  lays the wood-floor PBR material; skylight rooms get the daylight
  duplicate with the same `shadowless`/`lantern`/`to_sun` pool
  uniforms the marble floor had.
- **Tatami floor in the TV Room** (the old tatami overlay is gone —
  the floor itself is tatami now) and **marble kept in room 7**,
  concrete elsewhere.
- **Wood ceilings (oak boards) in rooms 0, 1, 2, 3, 7 + TV Room**
  (was 0, 3, 7).
- **New shader `assets/shaders/museum_japanese_pbr.gdshader`:**
  world/wing-local UV projection (floor `(x,z)`, wall `(along,y)`),
  albedo + roughness maps only — **no normal map** (the wall/floor
  overlays are BoxMeshes with no reliable tangents), tint, `uv_scale`,
  specular, and the daylight-pool uniforms + `lantern_light()` copied
  from `museum_marble.gdshader`. Textures: Poly Haven CC0
  (`tatami_mat`, `japanese_cedar_planks`, `wood_floor`, `sand_01`,
  each diff + nor_gl + rough — the nor_gl maps are in the zip but
  unused by the shader; they are there for a later normal-mapped
  pass). Cedar `uv_scale` 0.5, wood floor 0.5, tatami 0.568 (one tile
  is two mats = 1.76×1.76 m), sand 0.5. Plank directions were checked
  by viewing the texture images: cedar planks run vertically in the
  image (vertical boards on the wainscot), wood floor planks run
  vertically too (planks run along world Z on floors). Sand is plain
  fine sand with no rake pattern — the rake lines stay geometry.

### 1.2 Theme (`japanese_theme.gd`) — real models where legal, GDScript where not

Same hooks, groups, positions and counts as v5.2, except where noted:

| Piece | Now | Licence |
|---|---|---|
| Torii at (0,0,8) | GDScript gate, vermilion pillars, dark caps | — (built) |
| Shoji, 1 per public room + TV Room | GDScript paper + oak lattice | — (built) |
| Hanging lanterns ×2, entrance walkway | Kay Lousberg GLB, origin at top (hangs 1.31 m), cord to ceiling 6.0, warm OmniLight | CC0 |
| Chochin ×2, TV Room | Sophie Kim GLB, scale 0.7, paper made emissive + warm light | CC-BY |
| Cherry blossom ×3 | konta johanna GLB, 0.018 entrance / 0.015 garden | CC-BY |
| Bamboo ×3 | GDScript planters (trough + stalks); mid moved to (−16.0,41.0) to clear the zen garden | — (built) |
| Koi pond | Poly by Google GLB basin (base y −0.10 → node +0.10) | CC-BY |
| Koi ×3 | GDScript fish, slow circles, `KOI_Y = 0.17` | — (built) |
| Lilypads ×2 | GDScript flat discs at y 0.20 | — (built) |
| Zen garden | Real sand PBR bed + 6 rake strips + GDScript rocks | — (built) |
| Stone tōrō ×2 | Flopsi GLB, scale 0.5, node y +1.10 (origin 2/3 up) | CC-BY |
| Post lanterns ×2 | Kay Lousberg GLB, scale 0.5, yaw toward pond, warm light at head | CC0 |
| Reception counter | Code-built oak top + dark base + gold trim at (−5,0,16), yaw PI/2, with a CreativeTrio table lamp (scale 1.35) on top | CC0 (lamp) |
| Bonsai hero, TV Room NE corner | Grönert GLB, once only, node y +0.78 (pot hangs below origin) | CC-BY |
| Tatami entrance mat (0,0,3) | Builder tatami PBR material, 3.6×1.8 m | — |

### 1.3 TV bezels (`museum_tv.gd`)

Every TV now wears the **Alex Safayan flat-screen GLB** (CC-BY) instead
of the code-built dark box frame: scale 0.44 (bezel 1.79×1.05 m),
offset (0.19,−0.16,0) to centre the off-centre AABB, screen quad moved
to `SCREEN_Z` 0.095 (front face at +0.088). If the GLB is missing, the
old box frame is built instead — a bad zip never breaks the TVs.

### 1.4 Warm light (`museum_world.gd`, `museum_manager.gd` — manager unchanged)

Ambient light colour `e4e9f3` (cool blue-grey) → **`f2e6d2` (warm
cream)**, energy stays 0.30. Sun stays warm-tinted `ffe3c0` by the
manager. This is the OpenHome3D hemisphere fill (sky `#FFF6E8` family)
ported to Godot's `AMBIENT_SOURCE_COLOR`.

### 1.5 TV-room lounge (`gallery_builder.gd` — `install_tv_room()` + `_tv_room_lounge()`)

The two old benches are gone; the room is now a lounge (home-model
search winners, all licence-clean):

| Piece | Model / author | Scale / note |
|---|---|---|
| Couch (3-seater) | "Couch" by J-Toastie, Poly Pizza | 0.85× (≈2.24 m); long axis Z, faces ±X — placed unrotated to face the east-wall screen; **facing is a visual-check item** (if it faces west on the playtest, add `rotation.y = PI`) |
| Coffee table | "Rounded Coffee Table" by Zsky, Poly Pizza | 0.75×, rides y +0.25 (origin at middle) |
| Rug | KayKit Furniture Bits (via OpenHome3D) | as-is, 3.0×2.0 m, under couch + table |
| Armchair | KayKit Furniture Bits (via OpenHome3D) | 0.55×, yaw PI/4 |
| Lounge chair | Kenney Furniture Kit 2.0 (via OpenHome3D) | 2.0×, in a wrapper with child offset (−0.49, 0, +0.41) to centre the edge-origin model, yaw −PI/4 |
| Standing lamp | "Standing lamp" by jeremy, Poly Pizza | 0.15× (≈1.49 m tall), NW corner |

All in group `museum_tv_lounge`. No collision; the walk-in arch
(x 6, z 3) and the screens stay clear.

### 1.6 Garden animals (`scripts/animals/garden_animals.gd`, new)

Gobkit CC0 only, in the Garden Lounge by the koi pond (wing-local
coords, same in every wing):

| Animal | Model | Scale | Behaviour |
|---|---|---|---|
| Kingfisher (kawasemi) | Gobkit | 4× (≈0.16 m) | Perched by the pond, idle clip |
| Duck | Gobkit | **0.001×** (≈0.44 m; authored ~400 m — the odd one out) | Floating on the pond, idle clip, slow circle drift |
| Glass frog | Gobkit | 4× (≈0.15 m, display size) | Pond edge, idle clip |
| Hare (usagi) | Gobkit | 8× (≈0.43 m) | By the zen area, idle clip |

All face +Z as imported; clips are the Gobkit named clips
(`idle`, `walk`, `attack`, `dead`), looped. No collision. Full
wandering animal AI is Phase 7 work — these idle (the duck drifts).

### 1.7 Hero butterflies (`scripts/animals/butterflies.gd`)

The GDScript swarm stays (1 per public room + TV Room + 2 extras,
orange/blue/white/pink, flapping pivots, circle + bob). Two **hero**
butterflies join it, each flying its own `Fly` clip (the clip flaps
the wings; `_process` moves the node and skips the pivots for heroes):

| Butterfly | Model | Scale |
|---|---|---|
| Blue Morpho | vinish.dev | 1.0 (14.7 cm wingspan) |
| Monarch | vinish.dev | 1.5 (≈0.15 m wingspan) |

~17k tris each — two instances only, never a swarm. The pack's
1DesignTool Blue Morpho stays **excluded** (licence forbids
redistribution); the vinish CC-BY morpho replaces it legally.

## 2. OpenHome3D techniques used (and one deliberately not used)

OpenHome3D (yuyou-dev/OpenHome3D, React 19 + three.js 0.185.1, MIT code,
337 CC0 furniture GLBs — Kenney Furniture Kit 2.0 + KayKit Furniture
Bits 1.0 + KayKit Restaurant Bits 1.0) was learned first
(skill: `~/workspace/custom-skills/openhome3d_learned/SKILL.md`).
What transferred to Godot:

- **Warm hemisphere + sun lighting.** OpenHome3D: warm hemisphere fill
  (`#FFF6E8` sky / `#D9C8E8` lavender ground, 1.35) + one directional
  sun (`#FFF2DF`, 2.2), PCF shadows 2048. Godot: warm cream ambient
  `f2e6d2` + the existing warm sun tint; SSAO on. (Godot SSAO is
  monochrome — the lavender ground bounce is approximated by the warm
  ambient, not a purple tint.)
- **Single palette source of truth.** OpenHome3D's `palette.ts` (14
  keys). This build's palette: cream plaster, cedar/oak wood,
  vermilion, warm gold trim, sakura pink, stone grey — the same
  discipline, in the builder/theme materials.
- **Toon via a shared gradient map.** OpenHome3D converts every GLB
  material to MeshToonMaterial with one 4-step gradient map (bytes
  `[120, 175, 220, 255]`, thresholds ≈ 0.47/0.69/0.86/1.0).
- **Derived walls from room rects** (OpenHome3D `walls.ts`: 0.12 m
  walls, doorways as notches, windows as holes). The museum already
  derives its walls from the plan the same way — this build extends
  that pattern (wainscot split at 0.9 m, ceilings per room).
- **Seeded furnishing** (OpenHome3D `layout.ts`: rule kinds, collision
  margin, door clearance, wall inset). The TV-room lounge follows the
  same discipline: positions derive from the room's real rect, nothing
  blocks the arch or the screens.
- **GLB normalisation** (auto-ground min.y=0, uniform scale to fit).
  Every placed GLB in §1 carries its verified as-imported AABB and
  scale (see §5).
- **Cel/toon shading — tested, NOT shipped.** A scratch test
  (`test_cel.gd`, validate copy only) proved a 4-band cel shader
  (OpenHome3D's thresholds) compiles and runs on a merged wall mesh
  and on the GLB character's 11 meshes with 0 errors. It is not
  shipped because a *partial* cel look would read as a bug: the wall/
  floor ShaderMaterials could be cel, but the GLB characters (imported
  StandardMaterial3D), the photo prints (unshaded quads) and the TV
  screens (SubViewport) cannot share it — and Godot has no
  EdgesGeometry, so the toon outlines (OpenHome3D's `<Edges>` +
  inverted-hull fallback, ink `#2E2A26`) have no clean equivalent on
  the 1,353-mesh bonsai and friends. Standard PBR + warm lighting
  delivers the OpenHome3D warmth without the inconsistency.

## 3. Model search (widened brief)

### 3.1 Best 3D home models on GitHub

Repos compared: **OpenHome3D** (337 CC0 furniture GLBs, Kenney +
KayKit, verified in the skill), **Poly Pizza** (aggregator — the
individual models below, CC0/CC-BY per model page), **Quaternius**
packs (rejected on licence — see §0), **Poly Haven** (rejected: models
ship as multi-file glTF + JPGs, no plain GLB; realistic PBR style
clashes with the low-poly museum), **Khronos glTF-Sample-Assets**
sofas (rejected: realistic PBR, ~3–5 MB each, style + size mismatch),
**Smart Floor** (rejected: only one `.glb` in the repo; its 84 items
are not shippable GLBs), **KayKit other packs** (Dungeon/Medieval/
Halloween/City/Space/Character — no home models, off-theme),
**Godot demo / three.js example models** (no home furniture beyond
Kenney, already covered). **Winner: a mix — Poly Pizza beats
OpenHome3D for 4 of the 7 TV-room slots, OpenHome3D wins the other
3.** No other repo beat them. Winners are in §1.5 (full research:
`~/workspace/mou-home-models/README.md`). Rejected during research:
"Oriental rug" (Poly by Google — broken 3ds Max export, 449,715-unit
bounds, 104 meshes, deleted), "Modern rug" (jeremy — 10 m long, plain
grey; KayKit striped rug wins), Poly Pizza duplicates of Kenney/
Quaternius models (add nothing).

### 3.2 Best realistic animals

Sources checked: Poly Pizza / Quaternius, Gobkit freebies, vinish.dev,
Vuena (itch), Benceaki (itch), 1DesignTool, Sketchfab (not used — login
wall), Poly Haven (no animals), Kenney/KayKit (blocky cartoon animals
only), Mixamo / RenderPeople (not applicable, excluded anyway).
**Honest headline: no free CC0/CC-BY *photoreal* animal with walk +
idle exists from any source checked.** The attainable bar is
"anatomically correct low-poly". Results:

| Slot | Verdict |
|---|---|
| Shiba Inu | **Pack's Quaternius Shiba wins on paper — BLOCKED by licence (§0).** No better Shiba exists free; the Quaternius Dog/Husky are the same pack/style, not breed-correct, no sit clip. Momo stays GDScript-built. |
| Cat | Quaternius Cat wins by default (only animated CC0 cat with walk + idle) — **BLOCKED by licence (§0)**. Alternate: Vuena "Cute Pets" (CC0, 13 clips incl. sit/sleep/eat) — toy/blocky, no direct download URL. Slot empty for now. |
| Bird | **Gobkit Kingfisher wins** (kawasemi, natural colours, 4 named clips). Quaternius Pigeon rejected (cute/blob + purple). Gobkit Pigeon kept as an alternate (not placed). |
| Deer | Quaternius Deer (46 bones, 13 clips) wins on paper — **BLOCKED by licence (§0)**. Gobkit Doe not downloaded (loses on rig + clips). Slot empty for now. |
| Fox | Quaternius Fox (51 bones, 12 clips) wins on paper — **BLOCKED by licence (§0)**. Slot empty for now. |
| Rabbit / Frog / Duck | **Gobkit Hare / GlassFrog / Duck win** (CC0, 4 named clips each) — placed (§1.6). |
| Butterfly (blue) | **vinish.dev Blue Morpho wins** (CC BY 4.0, Fly clip) — replaces the excluded 1DT morpho. |
| Butterfly (orange) | **vinish.dev Monarch wins** (CC BY 4.0, Fly clip) — hero orange. The pack's Momus Park butterfly (112 tris, CC0) stays the cheap swarm option (the GDScript swarm approximates it). |
| Butterfly (white) | Pack's Cabbage White (vinish.dev, CC BY 4.0) stays — no challenger. |

Full research: `~/workspace/mou-animal-models/MODELS_animals2.md`
(11 models, all verified in Godot 4.7 headless). The Quaternius
Pigeon is downloaded there but **rejected** (purple, cartoon) — do
not use unless retextured grey. The 1DesignTool red-crowned crane is
**excluded** (licence, like the morpho).

## 4. Licences + credit lines (everything used)

**CC-BY — credit these before shipping (put the lines in the repo
credits / about panel):**

- `"Couch" by J-Toastie, CC-BY 3.0, via Poly Pizza`
- `"Standing lamp" by jeremy, CC-BY 3.0, via Poly Pizza`
- `"Rounded Coffee Table" by Zsky, CC-BY 3.0, via Poly Pizza`
- `"Blue Morpho Butterfly" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0`
- `"Monarch Butterfly" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0`
- Red chochin lantern by Sophie Kim, CC-BY (pack credit line in
  `~/workspace/mou-model-pack/MODELS.md`)
- Stone tōrō lantern by Flopsi, CC-BY
- Cherry blossom tree by konta johanna, CC-BY
- Sakura bonsai by Grönert, CC-BY
- Koi pond by Poly by Google, CC-BY
- Flat-screen TV by Alex Safayan, CC-BY
- "Mount Fuji Volcano Crater with Snow - Japan" by Nate Loper
  (https://sketchfab.com/arizonaguide), licensed under CC BY 4.0
  (https://creativecommons.org/licenses/by/4.0/). Source:
  https://sketchfab.com/3d-models/mount-fuji-volcano-crater-with-snow-japan-35a92ac098f44448b0b05c972b79ce72

**CC0 — no credit required (optional courtesy line):**

- KayKit Furniture Bits 1.0 + Kenney Furniture Kit 2.0 (OpenHome3D):
  armchair, lounge chair, rug. (Kenney, CC0; KayKit, CC0.)
- "Lamp With Shade" by CreativeTrio (table lamp).
- Hanging + post lanterns by Kay Lousberg.
- Gobkit animals: kingfisher, duck, glass frog, hare.
- Poly Haven textures: tatami, cedar planks, wood floor, sand.
- CharacterCreator male/female GLBs: CC0-1.0 (from the v5.3 build,
  unchanged here).

**NOT used (excluded on licence):** all Quaternius models (see §0);
the 2 furniture doors + Blue Morpho from the model pack (licence
flags in `MODELS.md`); RenderPeople zips (paid + static posed);
Mixamo (Adobe forbids redistributing raw files).

## 5. What was NOT changed

- No v5.3 feature was removed or re-keyed: TVs + TV Room, painting
  view (E), emotes (G/X/R/I), K take-frame, teleport map (M), TPP/FPP
  (V), MAP/CHARACTER buttons, companion, Momo the dog, GLB characters,
  butterflies, E-priority chain, doors, photo loading.
- No change to `export_presets.cfg`, the LICENSE, the photo library,
  the save system, VR, or the pristine original
  (`~/workspace/museum-of-u-source`, untouched).
- Pedestals, japanese-door, counter-drawers, bench-a, the japanese-room
  diorama (single mesh, cannot be split), the vintage TV, the
  freestanding TV and the cherry-blossom billboard from the pack were
  NOT placed — exhibit plinths already serve the pedestal role and
  there is no clean spot that does not block photo sightlines. They
  stay available for a later pass.
- The couch is the heaviest single new file (4.05 MB texture). The
  lightweight fallback is Kenney `loungeSofa.glb` (9.6 KB, CC0) if
  size ever matters.

## 6. Verification (Godot 4.7 headless, validate copy)

- `--import`: 0 errors. `--check-only` clean on all 6 touched scripts
  (`gallery_builder.gd`, `japanese_theme.gd`, `museum_tv.gd`,
  `museum_world.gd`, `butterflies.gd`, `garden_animals.gd`).
- **New `test_japanese_graphics.gd`: 66/66 ALL PASS** (choice=female):
  torii/shoji/bamboo/koi/benches/counter GDScript-built, shell PBR
  materials via the merged geometry's exposed faces, lanterns/blossom/
  bonsai/pond/TV bezels GLB, butterflies (7 swarm + 2 heroes with Fly
  clips), sun warm, lounge furniture (couch 2.63 m as imported at
  0.85×, coffee table +0.25 m), garden animals (4 species, idle clips
  playing, duck drifts in 3 s).
- Regressions, choice=female, 0 script errors: `test_tv` 81/81,
  `test_glb` 73/73, `test_v4` 55/55 (fallback mode), `test_emotes`
  ALL PASS (fallback), `test_dog` 44/44, `test_painting` 45/45,
  `test_v3` 31/31, `test_japanese_theme` 28/31 — the 3 failures are
  the superseded checks (wood-floor overlays and the TV Room tatami
  field were removed because the floors are real now).
- `test_cel.gd` (scratch, not shipped): cel shading compiles and
  runs — look not judged (see §2).

## 7. Honest limits — Pro must playtest these on Kali

Headless Godot cannot render, so none of this was seen:

1. **How it looks.** The whole upgrade — wainscot/plaster split,
   wood/tatami floors, ceilings, lounge, animals, heroes.
2. **Couch facing.** Placed unrotated to face the east-wall screen;
   if it faces west, add `rotation.y = PI` in `_tv_room_lounge()`.
3. **Koi water level.** `KOI_Y = 0.17` is a guess matching the old
   flat-water level; if the fish ride above the pond water, lower it.
4. **TV bezel front side.** The screen quad sits at z 0.095 on the
   assumption the bezel front is +Z (small front details were on the
   +Z side in the dump); if the screen is behind the bezel, flip it.
5. **Reception counter sightline.** The 1.15 m counter at (−5,0,16)
   may graze the bottom sightline of a west-wall photo slot from one
   standing spot — accepted as minor.
6. **Bonsai placement.** 74,798 tris, once, in the TV Room NE corner
   (14.2, 0.78, 0.9) — check it does not crowd the North 2 TV.
7. **Duck float height.** The duck is authored ~400 m and scaled
   0.001×; its origin is not at its feet, so it may sit high/low in
   the water — adjust its y if so.
8. **Kingfisher colours.** Not visually verified headless (no poster
   in the Gobkit manifest); Gobkit bakes natural colours into one
   atlas texture — check in-editor before calling it final.
9. **TPP feel, walk, buttons, K take/put-back, dog, GLB characters,
   painting view, TV slideshow** — verified by numbers only, as in
   every version before this one.

## 8. Files in this zip (repo-relative paths)

```
assets/shaders/museum_japanese_pbr.gdshader
assets/models/japanese/armchair-pillows.glb
assets/models/japanese/couch-jtoastie.glb
assets/models/japanese/loungeChair.glb
assets/models/japanese/standing-lamp-jeremy.glb
assets/models/japanese/lamp-shade-creativetrio.glb
assets/models/japanese/rounded-coffee-table-zsky.glb
assets/models/japanese/rug-rectangle-stripes-a.glb
assets/models/japanese/red-lantern-sophie-kim.glb
assets/models/japanese/hanging-lantern-kay-lousberg.glb
assets/models/japanese/post-lantern-stone-kay-lousberg.glb
assets/models/japanese/japanese-stone-lamp-flopsi.glb
assets/models/japanese/cherry-tree-konta-johanna.glb
assets/models/japanese/sakura-bonsai-gronert.glb
assets/models/japanese/pond-poly-google.glb
assets/models/japanese/flat-screen-tv-alex-safayan.glb
assets/models/animals/kingfisher-gobkit.glb
assets/models/animals/duck-gobkit.glb
assets/models/animals/glassfrog-gobkit.glb
assets/models/animals/hare-gobkit.glb
assets/models/animals/butterfly-blue-morpho-vinish.glb
assets/models/animals/butterfly-monarch-vinish.glb
assets/textures/japanese/tatami_mat/tatami_mat_diff_2k.jpg
assets/textures/japanese/tatami_mat/tatami_mat_nor_gl_2k.jpg
assets/textures/japanese/tatami_mat/tatami_mat_rough_2k.jpg
assets/textures/japanese/japanese_cedar_planks/japanese_cedar_planks_diff_2k.jpg
assets/textures/japanese/japanese_cedar_planks/japanese_cedar_planks_nor_gl_2k.jpg
assets/textures/japanese/japanese_cedar_planks/japanese_cedar_planks_rough_2k.jpg
assets/textures/japanese/wood_floor/wood_floor_diff_2k.jpg
assets/textures/japanese/wood_floor/wood_floor_nor_gl_2k.jpg
assets/textures/japanese/wood_floor/wood_floor_rough_2k.jpg
assets/textures/japanese/sand_01/sand_01_diff_2k.jpg
assets/textures/japanese/sand_01/sand_01_nor_gl_2k.jpg
assets/textures/japanese/sand_01/sand_01_rough_2k.jpg
scripts/museum/gallery_builder.gd
scripts/museum/japanese_theme.gd
scripts/museum/museum_tv.gd
scripts/museum/museum_world.gd
scripts/animals/butterflies.gd
scripts/animals/garden_animals.gd
docs/JAPANESE_GRAPHICS.md
docs/ETERNAL_SAKURA_ASSESSMENT.md
MANIFEST.md
```

NOT in the zip: `.import` files (regenerated by the editor import),
`.uid` files, test files, the unused Fourie torii / shoji-interior
GLBs, and **no Quaternius file of any kind**.

## 9. Kali steps (Pro — copy-paste, in order)

```
cd ~/museum-of-u
curl -L -o mou-japanese-graphics.zip <LINK>
unzip -o mou-japanese-graphics.zip
git add assets/shaders/museum_japanese_pbr.gdshader assets/models/japanese assets/models/animals assets/textures/japanese scripts/museum/gallery_builder.gd scripts/museum/japanese_theme.gd scripts/museum/museum_tv.gd scripts/museum/museum_world.gd scripts/animals/butterflies.gd scripts/animals/garden_animals.gd docs/JAPANESE_GRAPHICS.md docs/ETERNAL_SAKURA_ASSESSMENT.md MANIFEST.md
git commit -m "Japanese graphics upgrade: PBR shell, TV-room lounge, garden animals, hero butterflies (Phase 1)"
git push
~/Downloads/Godot_v4.7-stable_linux.x86_64 --headless --path ~/museum-of-u --import
~/Downloads/Godot_v4.7-stable_linux.x86_64 --headless --path ~/museum-of-u --export-release "Linux" ~/Downloads/"Museum of U-Linux"/"Museum of U.x86_64"
museum
```

The `--import` step matters: it imports the new GLBs and extracts
their embedded textures into `assets/models/japanese/` and
`assets/models/animals/` (generated files — do not hand-add them).
Then playtest the list in §7 and report what looks wrong.

## 10. Phase 2 — render-fault fixes + Eternal Gate + Heart of Sakura

### 10.1 What the playtest showed, and what was done
Pro's first Phase 1 playtest (2026-11-28) showed a giant pale-green
mass at the entrance, a brown wall slab across the room, and a washed-out
white floor. Headless measurement + a real llvmpipe render in the exact
default seed (1930) prove every Phase 1 GLB is correctly scaled and the
entrance renders correctly in the editor — the faults do not reproduce
there, so they are specific to the exported build on Kali. Fixed by
hardening, not by deleting pieces: exposure toned down (sun 1.28→1.05,
ambient 0.30→0.22, sky panorama 0.62→0.50, tonemap 1.02→0.95, PBR
daylight-pool emission 0.76→0.55); the duck's origin bug fixed (node y
0.17→0.55, feet now at the water line); and a runtime safety net —
`JapaneseTheme._clamp_piece_sizes()` scales any theme piece over 5 m
down to 5 m with a warning, so a bad .import can never fill a room
again. New regression test `tests/test_phase2.gd` asserts all of this
by numbers (piece sizes, walkway clear, floor texture mid-brown,
exposure values, duck floats, gate + atrium exist, teleport map
destinations). See MANIFEST.md for the full diagnosis.

### 10.2 Eternal Gate + Heart of Sakura (no new models)
No new GLB/texture was downloaded for Phase 2. Everything reuses the
licence-clean Phase 1 assets (cherry-tree-konta-johanna GLB,
japanese-stone-lamp-flopsi GLB) or is GDScript-built, so §4's credit
lines are unchanged and no new credits are needed. The gate
(`scripts/museum/eternal_gate.gd`) and the atrium
(`scripts/museum/sakura_atrium.gd`) are installed by
`gallery_builder.build()` after the theme; the teleport map
(`scripts/museum/teleport_map.gd`) gains "Eternal Gate" and "Heart of
Sakura" destinations. No re-keying, no networking (private two-person
rule). Full file list + Kali steps: MANIFEST.md.

### 10.3 New honest limits (Phase 2, Pro must playtest)
- The giant-green-mass fault did not reproduce headless — the clamp +
  exposure fixes are verified by numbers only; confirm on Kali.
- The atrium tree is GDScript-built (primitives, not a sculpted mesh).
- Gate/atrium sightlines (mountains, floating islands, bridge view
  down at the pond) were not visually verified headless.
- The duck float height is now 0.55 (feet at the water line) — check
  it sits in the water, not hovering above it.

### 10.4 Six sources Pro sent 2026-11-28 (learned + applied)
Full notes: `~/workspace/custom-skills/phase2_sources_learned/SKILL.md`.
Reference copies under `~/workspace/*-source/` (never edited, never shipped).
- **building_tools** (ranjian0, MIT) — parameter-driven buildings
  (walls/floors/roofs/stairs from numbers). Applied: the gate torii,
  stairs and platform and the atrium staircase/bridge are built from
  parameters, not hand-placed meshes.
- **golden-temple** (Leonxlnx, MIT) — a Japanese temple built entirely
  in code + golden-hour lighting. Applied: the celestial temple
  pavilion (`scripts/museum/celestial_temple.gd`) uses its roof rise
  profile P(d) (gentle at the eave, steeper at the ridge) and its sori
  warp (upturned eave corners), and its golden-hour sun colour
  (1.0, 0.70, 0.43) as a local warm light. The museum's global sun was
  NOT re-coloured. Not ported: three.js, 24M-triangle density, GLSL
  materials, offline rendering.
- **threejs-architecture-effects** (lhlGitHub, MIT) — self-assembling
  architecture: one progress value drives components in structural
  order. Applied (restrained): the atrium crystals + lanterns and the
  gate islands rise/slide into place the first time the player comes
  within range. No alpha-fading, no whole-storey scaling. Not taken: a
  full brick-by-brick construction sequence (would block the walkway
  and fight chunk-loading).
- **threejs-procedural-animals** (majidmanzarpour, MIT) — animals from
  SDFs, auto-rigged, IK gaits. Applied: the body-plan technique only —
  GDScript birds (`scripts/museum/garden_birds.gd`): a crane by the
  pond + two songbirds, ellipsoid bodies, wings on shoulder pivots,
  sinusoidal flap. Not ported: SDF meshing, dual-quaternion skinning,
  IK (Godot has none of these built in).
- **insect-world** (xr843, MIT) — 63 procedural insects, wings on
  pivots, hoverers beat their wings. Applied: the wing-as-pivot
  pattern — a dragonfly (`scripts/museum/garden_insects.gd`) with fore
  + hind wing pairs beating fast while it hovers/darts over the pond,
  plus two pulsing fireflies. Not taken: the 63-species field guide,
  life-cycle staging, a swarm.
- **CGTrader free bird collection** (Model #2714959, 23 birds) —
  licence checked on the model page 2026-11-28: "Royalty Free License
  (no AI)". That licence allows use inside a game but does NOT allow
  redistributing the raw model files, and this repo is public — so NO
  CGTrader bird was downloaded or shipped. Clean alternative noted for
  later: vinish.dev's 12 rigged birds are CC BY 4.0 (redistribution
  allowed with credit) — not used in this run.

## 11. Phase 3 — render faults fixed FOR REAL + button fix + mouse sensitivity + five realms

### 11.1 Correction to §10.1
§10.1 said the faults "do not reproduce" headless. That was wrong.
Pro's second playtest (2026-11-28 ~07:10 IST, 3 screenshots) showed
them still there and worse. This run reproduced them in the EDITOR
with a scripted camera at the atrium: the entrance is clean, but the
Garden Lounge court (where Pro walked to) is broken. Each fault was
identified BY ELIMINATION (hide one group, re-render) and fixed at
its root. Full diagnosis (mesh + script + line): MANIFEST.md, Phase 3
section, and the Phase 3 report. The short version:
- **Giant pale-green boxes = the court benches.** The builder placed
  the Phase 1 `carved_bench` GLB (`painted_wooden_sofa`, pale
  sage-green scanned texture, no collision) as court benches. Now
  GDScript-built wooden benches (dark varnished wood, with
  collision); the GLB sofa is no longer placed in the court.
- **Giant pink blob = the atrium canopy.** Spheres up to radius
  3.2 m at y 3.9 in a 4.5 m room. Now a crown of small spheres
  (largest radius 1.1 m, top at 4.08 m, below the ceiling panel).
- **Big white slab = the skylight + its light shaft.** A 3.6 m
  glowing panel at y 4.42 plus a transparent cylinder (radius 1.7 m,
  3.4 m tall, alpha 0.16) hanging to the floor — under NVK the shaft
  renders as a solid white slab. Now a 2.4 m panel flush with the
  ceiling and NO shaft (light from the panel + a warm OmniLight).
- **Long yellow/gold beam = the bridge gold railing.** One 12 m gold
  bar (emission 0.9), no posts. Now a thin dark-wood bar with 9
  dark-wood posts and a gold top strip (emission 0.15).
- **Huge flat brown wall = the court ceiling.** The court had NO
  ceiling panel — the player saw the underside of the 10 m-tall wing
  roof (`museum_oak` meshes at y 4.5-8.6). Now a warm wood ceiling
  panel (18 x 0.1 x 18 m at y 4.45) + 5 beams + a warm north-end
  OmniLight. The court magnolia (5.5 m in a 4.5 m room) is REMOVED.
- **TV probe.** Pro's log: "MuseumTV: no free wall in room 0,
  skipping Reception TV (x3)". With 259 photos the room-0 slots can
  cover every strict spot, so the Reception TV was skipped on Kali
  (the test env has only 21 photos). The probe now retries without
  the photo-frame check and removes any frame slot overlapping the
  TV's footprint. The TV on the left wall in Pro's screenshots is the
  Garden Lounge TV (room 2), not the Reception TV.
- **NVK / export gap.** Pro's GPU is NVK (Mesa open-source Vulkan).
  A material fallback explains flat/wrong COLOURS, not giant SIZE —
  both were true at once. The exported build is now verified under
  llvmpipe with scripted cameras (entrance + atrium clean).

### 11.2 Button overlap (fixed)
The controls guide (`controls_guide.gd`) is an 8-9 line block in a
50 px-tall rect, so its lines overflowed onto the MAP / CHARACTER
buttons at y 150-206; the hud hint sat 6 px below the buttons with
very low contrast. Now: the guide is TOP-LEFT, left-aligned,
word-wrapped, its right edge pinned 20 px left of the buttons
(viewport width - 440, min 300 px wide) — it can never reach them at
any window size. The hud hint is a BOTTOM-CENTRE dark translucent
pill. Buttons unchanged (top-right, same sizes). Verified by layout
math on the real HUD node rects in `tests/test_phase3.gd`.

### 11.3 Mouse sensitivity (new)
Two presets, Normal (1.0x) and High (2.0x), set once and saved.
New schema key `player.camera.sensitivity_preset`
(`scripts/settings/settings_schema.gd`), a dropdown in the settings
menu next to the existing sensitivity slider
(`scripts/settings/menu_settings.gd`). **H** toggles the presets
in-game (toast "Mouse sensitivity: High (2.0x)" for ~2.5 s).
Saved to `user://preferences.json` (the file the game already
writes), loaded at startup, applied by `player.gd`
`refresh_sensitivity()` to mouse look in first- AND third-person.
The trackpad uses the same relative-motion path
(`event.relative * mouse_sensitivity`), so it works on the built-in
trackpad and an external mouse alike. The mouse-capture flow is
untouched. Verified in `tests/test_phase3.gd` (High = 2x Normal,
same look input gives 2x the yaw).

### 11.4 Phase 3 — the five themed floors (master prompt §4.3-4.7)
The museum is single-storey wings, so "floors" are five themed
AREAS in the Garden Lounge court (west half, x -24..-6, z 20..42),
each with its own palette, floor medallion, and floating name sign,
all GDScript-built primitives (no new models, no licence issue).
New file `scripts/museum/realms.gd`, installed by
`gallery_builder.build()` last. (1) Realm of Ancient Japan
(vermillion + gold + dark wood): samurai armour stand, katana,
spear, war fan, scroll wall, map table. (2) Realm of Living Art
(indigo + white + gold): three ukiyo-e panels, calligraphy scroll,
brush + inkstone table, a "living painting" whose colours pulse.
(3) Realm of Enchanted Traditions (rose + cream + jade): kimono on
a stand, pottery shelf, tea-ceremony corner. (4) Enchanted Garden
(jade + moss + water blue): koi pond, bamboo grove, arched bridge
over a stream. (5) Celestial Fantasy Realm (midnight blue + gold +
crystal cyan): floating temple on a rock held by a crystal, a
crystal cluster, a star map. The teleport map offers all five plus
"Eternal Gate" and "Heart of Sakura". No re-keying, no networking.

### 11.5 Verification (Godot 4.7 headless, validate copy, 2026-11-28)
New `tests/test_phase3.gd` ALL PASS 37/37 (render fixes, button
layout, sensitivity 2x, five realms, teleport destinations).
`test_phase2` 54/54; `test_v3` 33/33 (button count updated for the
7 named destinations); `test_tv` 81/81; `test_glb` 73/73;
`test_v4` 45/45; `test_dog` 44/44; `test_painting` 46/46;
`test_japanese_graphics` 66/66; `test_japanese_theme` 28/31 (same
3 superseded checks). `--check-only` clean on every touched/new
script; `--import` 0 errors; 0 script errors. The exported build
(full headless `--export-release`) was run under llvmpipe with
scripted cameras at the entrance and the atrium — clean.

### 11.6 New honest limits (Phase 3, Pro must playtest)
- Headless llvmpipe still cannot see what NVK sees. The
  exported-build render is the closest check; his playtest is the
  final check. If any fault recurs, send a screenshot + the game
  log (the Phase 3 report gives the one-line command to capture it).
- The realms are GDScript-built primitives (not sculpted meshes);
  their look, the ceiling panel's framing, and the new railing were
  verified by numbers + renders, not by his eyes.
- The startup disconnect errors (focus_entered / tree_exited) are
  engine-internal — no project code connects those signals — so
  they were left as-is; if they still appear in his log, they are
  harmless noise.

### 11.7 CORRECTION — what the exported-build renders actually proved
§11.1 overstates the fix. The exported-build renders (llvmpipe,
seed 1930, male) prove the ENTRANCE is clean, the buttons are fixed,
the canopy is small, the skylight shaft is gone, the railing has
posts, and the ceiling panel + beams exist — but the COURT (Garden
Lounge / atrium) STILL shows a giant brown curved mass and
pale-green boxes. The green boxes are NOT the carved_bench sofas
(replaced; test confirms 0 in the court) and NOT garden_plaster
(changed to cream, cleanly re-exported, green persists — so
garden_plaster is restored to sage "b5bfa4"). The brown mass is NOT
the missing ceiling, magnolia, atrium, theme, or outdoor garden
(all eliminated). Both are in the BASE merged geometry (the
builder's wing shell). The exact mesh was not identified in this
run; the next step is a targeted elimination of the builder's
geometry groups. See MANIFEST.md "CORRECTION" and the Phase 3
report. Pro should not expect the court to be clean yet.

### 11.8 DIAGNOSIS (Phase 3 fix run, 2026-11-28) — court faults, full elimination + raycast
The targeted elimination is now DONE, and it proves the faults are
NOT a misplaced mesh. Evidence (all seed 1930, llvmpipe renders +
headless numeric tests in `tests/test_raycast.gd`,
`tests/test_bigmesh.gd`, `tests/test_wallface.gd`):

- **Elimination renders** (each 2 poses, faults UNCHANGED in every
  one): WoodlandGround, garden_plaster (b5bfa4), trim (574f42),
  brass+bronze+cornice, oak uprights, glass (c9e3e8), both plasters
  (b5bfa4 + d9d2bf), ALL shell (57 meshes), and all four non-shell
  groups (SakuraAtrium + JapaneseTheme + Realms + OutdoorGarden).
  With ALL shell hidden the court is open air (grass, sky, trees)
  and the brown mass + green boxes are STILL there, freestanding.
- **Raycast** (Möller–Trumbore, all 3614 meshes under ChunkManager,
  from the atrium_centre / atrium_approach cameras and from above,
  east, west and south): NO mesh exists in the court interior
  (x -24..-6, y 0..4.5, z 18..42) — every ray passes through freely
  and hits only the floor, the walls and the windows. The only
  vertical surface at the south end is the south wall itself:
  first hit toward the brown mass is garden_plaster at z=41.90
  (dist 13.32 m from atrium_centre), behind it wing 1's cream
  walls at z=44.90 / 45.10 / 47.80.
- **Wall-face check**: the south wall's north face EXISTS
  (garden_plaster north-facing area 121.5 m² at z=42) — it is not
  a missing face. The wall is two coincident walls at z=42
  (wing 0's sage garden_plaster + wing 1's cream wall plaster),
  both with north faces at z=41.90.
- **Pixel colour**: the brown mass up close is (64,32,16) — very
  dark warm brown, red-dominant. No plaster colour (sage b5bfa4 /
  cream d9d2bf) renders that way even in shadow (sage stays
  greenish); the mass matches no shell material.
- **Green boxes**: the left one lies on the ray to the Flopsi
  stone toro lantern (JapaneseTheme, at (-20.5, 38.8)) but it
  survives hiding JapaneseTheme, so it is not that lamp; the
  right one is unidentified. Their olive colour (96,96,48)
  matches the window grasses / bamboo, not a wall.
- **Inventory** (`tests/test_bigmesh.gd`, 107 meshes > 1.5 m in
  the court): the only big court objects are the shell (whole-wing
  by design), WoodlandGround, the atrium panel/beams (18 m, y 4.13–
  4.45), the bridge (12 m, y 2.35–3.05), the stairs, the pond
  water (6.8 m) and the canopy (2.5 m). No single mesh matches a
  10 m-wide, 4.5 m-tall brown mass or a pale-green box.

CONCLUSION: no guilty mesh exists by the "hiding it removes the
fault AND its numbers explain it" rule, so there is NO small fix
for the brown mass / green boxes in this run — the cause is a
rendering/material issue at the shared wing boundary (two
coincident walls at z=42) and/or a GLB material issue, and the fix
is a rebuild of the wing-boundary wall handling + a material audit
of the atrium/theme GLBs. That is a LARGE fix: STOP at diagnosis.
The proposed fix for a future run: build ONE shared wall at each
wing boundary (do not build both wings' walls on the same plane),
and audit the StoneLamp / theme GLB materials for the green boxes.
Pro's playtest on NVK remains the final check — llvmpipe cannot
see what NVK sees.

What this run DID fix (small, testable, in the zip): the
waterfalls now read as water (3 thin streams, alpha 0.50,
emission 0.35, not a glowing slab), the crystals are 6-sided
tapered shards (not 4-sided bars), and the atrium has a shallow
coffered dome rosette (3 rings x 8 segments + 8 ribs) with a
downward oculus SpotLight over the pond — the Pantheon feeling in
clean low-poly (a few hundred tris, no scan, no photoreal).
Plus 120 FPS (setting + performance preset + counter) and
festival clothes (see §11.9–11.10).

### 11.9 120 FPS (Phase 3 fix run)
Settings → Display → "FPS limit": 30 / 60 / 120 / Unlimited
(0), default 60, saved, applied via Engine.max_fps. Old saves
migrate once (bool true → 60, false → Unlimited). When 120 is
selected the game applies a DERIVED performance preset only:
render scale ≤ 0.85, MSAA ≤ 2, SSAO off, per-spot shadow maps off
(sun shadow stays), gate petals 90 → 45, atrium petals 70 → 35.
Stored settings are never rewritten — leaving 120 restores them
exactly. FPS counter: small bottom-left label, on when
"Show FPS counter" is set or automatically while 120 is selected;
F9 latches it. HONESTY: headless llvmpipe cannot measure real FPS
on NVK — the setting + counter are verified, the game reaching
120 on Pro's laptop is NOT claimed; Pro's playtest with the
counter is the verification. Turn VSync OFF to reach 120 (with
VSync on the cap follows the display); VSync is not auto-changed.

### 11.10 Festival clothes (Phase 3 fix run)
Route 2 (GDScript-built on the GLB skeletons — the
CharacterCreator garment library has no yukata/kimono/happi).
Male: indigo happi coat (white crest, gold hem) + ivory hachimaki
+ dark indigo pants + wooden geta. Female: sakura-pink floral
yukata + indigo obi with gold-trimmed back bow + gold/pink
kanzashi + wooden geta. Master-spec palette. The original
Cloth_* meshes are hidden and rigid festival pieces ride the
skeleton bones (BoneAttachment3D). The GDScript fallback
characters wear the same festival clothes. Heights stay 1.78 /
1.68 m, walk/run clips and emotes (G/X/R/I) still work.

### 11.11 The big court fix (2026-11-28) — the true cause was the garden animals
CORRECTION to §11.8: the court faults were NOT the coincident
walls. The big-fix run proved the cause by elimination renders
+ standalone animal renders + a raycast grid: the Gobkit
kingfisher / glass frog / hare GLBs (Phase 1 garden animals)
have a skeleton/mesh scale mismatch — meshes 0.03-0.06 units,
bones ~1.0-1.26 units out — so skinned vertices displace to
the bone positions and the node's 4.0x/8.0x scale blows each
animal into a 4-8 m coloured blob (brown boar = giant brown
mass, green frog = pale-green boxes, dark kingfisher = dark
mass). The raycast/AABB probes read static mesh vertices, not
the skinned render, so they could not see it. The duck GLB
does not have this fault (skeleton and mesh both in
millimetres). Fix: the three animals rebuilt as GDScript
primitives in scripts/animals/garden_animals.gd; duck stays
GLB. Regression test tests/test_court_fix.gd (33 checks)
guards the bug class. Exported-build before/after renders
(same poses) show the brown mass and both green boxes GONE.
The south wall (two coincident walls at z=42) is real and
correct and needed no change.

### 11.12 Festival clothes rework (2026-11-28) — made accurately for the body
Pro's verdict on the Phase 3 fix clothes (playtest
screenshots): "Change the clothes style this is worst for set
up cloth made more accurately for body" — the Route 2 clothes
read as cardboard boxes. First rework pass: front/back
improved (3D obi bow, flared skirt, angled sleeves) but side
views still read as a box with giant cuff discs. Second pass,
measured from the live skeleton (arms hang 5-7 deg off
vertical; old sleeves tilted 41-42 deg): robes rebuilt as 4
graduated segments with per-segment depth taper (male waist
depth 0.73x chest, female 0.69x) and forward shift; obi
cinched with the bow re-seated on the obi back; sleeves hang
vertically on the arm line with small cuffs (male r 0.074,
female r 0.060); female sleeve split at the elbow so the
forearm never pierces cloth in walk. Same garments mirrored
on the GDScript fallback characters. Verified by renders
(front/side/back idle + front walk, both characters, GLB +
fallback): side views show a visible waist pinch and slim
hanging sleeves, no disc. test_festival_clothes ALL PASS
(556 checks).

## 12. Phase 5 — six special environments (2026-11-28)

`scripts/museum/special_rooms.gd` (new, `SpecialRooms.install(wing, plan)`,
called from `gallery_builder.build()` after the realms install) +
`tests/test_phase5.gd` (new, 56 checks) + six gold teleport
destinations in `scripts/museum/teleport_map.gd` (+ a `_bounds` merge
for the annex, converted through `_global_point` so mirrored wings
land correctly). Everything GDScript-built except the festival
lanterns (Phase 1 GLBs already in the repo: red-lantern-sophie-kim,
CC-BY, and hanging-lantern-kay-lousberg, CC0). No Quaternius, no
Mixamo, no RenderPeople, no house model, no scans, no multiplayer.
No ReflectionProbe anywhere in the annex — reflections are faked
(metallic low-roughness + emissive + mirrored geometry).

### 12.1 Layout (wing-local, south annex off the Eternal Gate)

Walkway x -2..2, z -31..-56, stone slab top y 0 (the tunnel floor,
z -12..-31, meets the gate ramp foot, so the walkway proper starts
at -31 — no two top faces ever overlap). 5.1 Sakura Tunnel
x -3.5..3.5, z -12..-31: reflective low-roughness stone floor,
trellis walls + arch beams + blossom canopy, 12 GDScript cherry
trees (6/side), GPUParticles3D petals (90, 45 at 120 FPS) with a
wind drift, 3 pink lights. 5.2 Infinity Mirror Room x -20..-6,
z -32..-44: 4 metallic (1.0) / roughness-0.08 panels, 2 rows of 5
glowing orbs + dimmer reflection discs on the reflective floor,
gold inlay, 2 cool lights (energy 1.1). 5.3 Underwater Exhibition
x -20..-6, z -46..-58: glass tunnel x -15..-11, z -47..-57 (east
glass wall has a gap aligned with the room door), water volumes
either side, 5 GDScript koi (japanese_theme pattern, enlarged
with a faint self-glow so they read through glass + water),
10 aquatic plants, pulsing emissive caustic strips lying on the
tunnel floor, bubbles, 4 blue lights (2 water + 2 tunnel cyan).
5.4 Ancient Secret Library x 6..20, z -32..-44: 7 tall (3.4 m)
bookshelves, scroll table, 2 ladders, 3 display-only artifact
pedestals (Phase 6 owns collectibles — nothing here is pickable),
warm lights + spot. 5.5 Festival Realm x 6..20, z -48..-58
(10 m deep, see 12.2): 10 lanterns (6 chochin + 4 hanging GLBs,
lights on 3 only), 3 food stalls (counter + striped awning +
takoyaki/dango goods), paper-ornament strings, evening lighting.
5.6 Mountain Observation Room x -6..6, z -58..-70: three big
glass panes in the south wall (sill + header + pillars), 3
distant mountains (26-36 m, snow-capped) + 5 near foothills
(5-7 m, 16-24 m past the glass) + 3 translucent waterfall
ribbons on the far peaks, 6 drifting cloud blobs, a slow LOCAL
sunrise/day/sunset/dusk cycle of the room's own light + a thin
sky-tint strip under the ceiling (global sun untouched; full
day/night is Phase 7). A bench + a telescope on a floor stand.

### 12.2 Two geometry decisions worth knowing

- The concealed room (4x4 m, x 11..15, z -44..-48) juts into the
strip between the library and the festival room, so the festival
room is 10 m deep (z -48..-58, not -46..-58) and its north wall
(z -48) has a gap x 11..15 that the concealed room's own south
wall fills exactly. The pocket is whole, sealed from the festival
side, and entered only through the library's north-wall doorway.
- There IS ground under the annex: the woodland terrain
(`WoodlandGround`, a collidable trimesh, `outdoor_terrain.gd`)
runs under the museum and past it at y ≈ -0.18, so a step off
the walkway lands on grass 0.18 m below, not a void. The
guard rails still keep players on the path, and the strips
between the room pairs (west z -44..-46, east z -44..-48) are
sealed with filler walls + ceiling slabs (`_gap_seals()`), so no
side of any room looks into a hole. The concealed room's
sliding bookshelf is a real mechanism: E within 3 m toggles a
1.2 s tween sliding the 4 m shelf 3.2 m east (AnimatableBody3D
collider rides with it); closed it blocks the doorway, open it
clears it. There is no on-screen prompt for it yet (Phase 6 UI).
- Sign plaques face the room's approach axis and the billboarded
label sits on the approach side (`_sign(..., facing, side)`).
The first build had every plaque thin in z: from an east/west
door the board read as a brown slab across the text (or hid it),
and the concealed room's billboard leaked through its south
wall into the festival room. Fixed by rotating the plaques and
moving the pocket's sign to its north wall, greeting entrants.
- Library shelves: the back panel sits on local -x/-z, so the
east and south shelves showed their backs to the room. They are
now flipped 180° (`flip` in `_bookshelf()`); west shelves and
the sliding bookshelf were already correct.
- Mountain vista, two attempts: the 2.8 m windows show only a
~6 m band at 25 m, so the far peaks read as a flat dark wall
above a lawn. First fix put 4-6 m foothills 4-8 m past the
glass — a cone that close fills the whole window as one flat
green face. Final: 5-7 m foothills 16-24 m out, so a whole cone
(peak + slopes + sky above) fits the window, with the far peaks
as the dark band behind them. The near hills read as forested
knolls rather than craggy mountains — accepted, see 12.4.
### 12.3 Verification (Godot 4.7 headless, work copy, 2026-11-28)

`--check-only` clean on all touched/new scripts; `--import`
0 errors. `tests/test_phase5.gd` ALL PASS 56/56 after the
render fixes (walkway continuity 22 floor samples, all five
doorways open with solid walls beside them, all six teleport
destinations on-panel, signature pieces per room, shelf
closed-blocks / open-clears / returns-to-closed, zero
ReflectionProbes). Two bugs found by the first test run and
fixed in the same pass: rail segments listed south-to-north
gave a negative BoxShape3D size (length is now `absf`), and
bookshelf spine strips passed a `Color` where a `Material` was
expected (now wrapped in `_mat()`). Exported-build renders of
every room were captured under `captures/phase5/`
(diagnostic-only, NOT for the zip) and viewed — first pass
found the sign, shelf, underwater-darkness, mirror-darkness
and mountain-vista defects listed in 12.2; the fixed poses
were re-rendered and viewed again (tunnel_north, mirror,
mirror2, underwater_corridor, underwater_glass, library,
library_shelf, concealed, festival, festival_stalls, mountain,
mountain_windows, underwater_corridor again). Regression
re-runs in the same copy, final: test_phase5 56/56,
test_phase3 49/49, test_phase2 54/54, test_fps120 45/45,
test_festival_clothes 736/736, test_court_fix 33/33 — all
ALL PASS. Two environment notes: (1) test_phase2 failed twice
on its 60 s manager-init budget while the other worker's Godot
was running concurrently — manager init takes 60-90 s on this
loaded VM, so the 60 s budget is marginal under contention; it
passed 54/54 on a quiet copy. (2) `~/.local/share/godot/` is
root-owned, so Godot as this user cannot open its log file and
crashes at startup (signal 11); all verification runs used
`XDG_DATA_HOME=/tmp/xdg-data`. A parallel render also died
once (bus error, exit 135, after a PNG save failed) while the
other worker rendered at the same time — renders must stay
one at a time on this VM.

### 12.4 Honest limits (Pro must playtest these on Kali)

- The mirror room's "infinity" is a fake (panels + orbs +
reflection discs); it reads as deep perspective from the doorway
but there is no true reflected geometry.
- The sunrise/sunset state is a 150 s local loop of one light +
one tint strip; it does not move the sun, sky, or any other room.
- The bookshelf has no prompt pill and no sound; E also reaches
the player's generic interact handler, which no-ops there.
- Headless llvmpipe renders cannot measure real FPS; the annex
adds ~700 meshes + 21 OmniLights + 1 SpotLight per wing and the
mirror / underwater rooms were not frame-timed on real hardware
— the 120 FPS verdict needs Pro's playtest with the F9 counter.
- The near foothills read as forested knolls, not craggy
mountains; the far snow-capped peaks are the dark band behind
them. The caustic strips read as glowing floor inlays rather
than true caustics. Billboarded room signs read very large up
close (notably "The Hidden Nook" inside the 4 m pocket).
- Room roofs are flat single-colour slabs — visible from the
floating islands and any aerial view, but never designed to be
seen from gameplay height.
- The male.glb import error (`res://.godot/imported/male.glb-…
.scn` cannot be opened) appears in this work copy's test runs
and belongs to the Phase 4 character work, not Phase 5.

## 13. Entrance door + teleport map reflow (2026-11-28)

### 13.1 Cause — why the gate and the museum were not joined
Two defects, both proven by a headless runtime probe (not code reading):
(1) No opening in the front wall. `gallery_plan.gd` `populate()` adds the
`(0,0,0)` portal only `if index>0` (inter-wing joins); wing 0 has no portal
at z=0. A horizontal raycast north at y=1.2 from z=-3 hit solid wall at
z=-0.1 for x=-3..3. `eternal_gate.gd` was built assuming a door at z=0.
(2) No floor at y=0 between the ramp foot and the wall: downward raycast
at x=0 gave y=-0.180 (OutdoorGarden terrain) for z=-3.5..-0.5 — an 18 cm
drop off the ramp foot and an 18 cm step up the player cannot climb.

### 13.2 Fix
- `gallery_plan.gd`: two service-door entries on the entry axis for
  `index==0` only (entrance-west x=-0.523 swings in, entrance-east
  x=+0.523 swings out). The existing interactive-door pattern cuts one
  2.092 m x 2.474 m double doorway and spawns a `Door` per entry; other
  wings keep their `(0,0,0)` portal arch.
- `eternal_gate.gd`: solid `EntranceTerrace` slab, top y=0.0,
  z=-3.5..0.0, x=-2.9..2.9, `museum_floor` group; pavers 5 mm proud.
- `player.gd`: prompt " — Open"/" — Close" -> " Open door"/" Close door".
- `gallery_builder.gd` NOT touched — line 762 video path intact.
- `teleport_map.gd`: all 13 gold destinations moved into a dedicated
  "Special destinations" GridContainer (5 columns) below the map. The old
  fixed 120x28 px buttons centred on world points collided because the map
  runs 13.3 px/m across but 4.6 px/m down (24 overlaps at wing 0).
  Destinations and teleport targets unchanged; YOU marker stays topmost.
- Room rectangles still overlap each other (Button 31 px minimum height
  vs 27.7 px 2-cell strips and 13.9 px 1-cell strips) — pre-existing, no
  one-line fix, not fixed here.

### 13.3 Verification (Godot 4.7 headless, merged copy, 2026-11-28)
- test_door ALL PASS (41 checks, scripted walk-through with the real
  player body, gate platform -> terrace -> E opens -> Arrival Gallery ->
  back out -> E closes; closed leaves block).
- test_map ALL PASS (916 checks, zero gold overlaps at 1920x1200).
- test_phase3, test_phase5, test_court_fix, test_festival_clothes,
  test_shiba, test_fps120 all pass in work + validate copies.
- Renders viewed: door before/closed/open/inside/walk_mid/walk_inside;
  map at 1920x1200 (all 13 labels readable, zero overlaps).

### 13.4 Honest limits (Pro must playtest these on Kali)
- 120 FPS on his RTX 3050; door swing feel. The two leaves meet at a
  7 cm centre stile — a dead-centre walk stalls on it (0.98 m clear per
  side, sidestep needed).
- Exported build boots + renders the menu; the walk-through ran in the
  project under Xvfb (the export template rejects a scene-path arg, so no
  scripted walk inside the exported binary is possible).
- The TV video path is intact in source; the .ogv lives only on Pro's
  laptop, so the TV falls back to the photo slideshow in this VM.

## 14. Phase 6 restore — Mount Fuji + passing train (2026-11-29)

### 14.1 Why — the merge revert was wrong, Pro DID order this
The Phase 6 merge note (MANIFEST.md) claimed the Fuji + train were
"an unrequested change" citing "an order from Pro that does not
exist in the project record". That claim was FALSE. Pro's own
messages 2026-11-29: 06:50 IST "mountain view room ki window se
random mountain nahi dikhne chahiye, waha se Mount Fuji aur train
jaati hui dikhani chahiye, baaki sab clean kardo"; 06:50 "Mount
Fuji ko bahot door dikhana"; 07:04 "window se train bhi jaati hui
dikhani chahiye"; 07:07 "find free model... GitHub and all
internet"; 07:09 "ye aur phase 6 saath me dena". This restore
puts them back into the Phase 6 zip. "Jaldi karna" (hurry) was
ordered 12:09 IST the same day.

### 14.2 The Fuji — real GLB, not a cone
- "Mount Fuji Volcano Crater with Snow - Japan" by Nate Loper,
  CC BY 4.0 (credit line in §4). Sketchfab UID
  35a92ac098f44448b0b05c972b79ce72; 8,192 tris, 4,225 verts,
  1 texture, 1 material. Ships as
  `assets/models/japanese/mount-fuji-crater-snow.glb` (2.4 MB).
- The model is a Google-Earth terrain tile: a rectangular slab
  with the cone rising from it. Measured on import (Godot Y-up,
  after the scene's own -90° X rotation): X -5362..5032,
  Y -864..1496, Z -4132..4734; peak at (-165.24, 1496.56, -114.53).
  The tile's highest edge (+125.9) is sunk to the vista-plane
  level (y -1.0) so the slab edge never shows — only the cone
  rises out of the distant ground. NO Y-rotation: the +Z face is
  the snowy face (verified by renders from all four sides); the
  south face is darker with less snow. The crater reads from
  above and from the window.
- `.glb.import` is set to `gltf/embedded_image_handling=2`
  (texture embedded): the default import extracted a loose
  `mount-fuji-crater-snow_0.png` (2.1 MB) — deleted, stale
  `.godot/imported` entries for it removed, re-imported clean
  (0 errors, no loose texture regenerated). The Phase 4+5
  loose-texture lesson, applied.
- Placement: group `Fuji` at (0, -5.71, -600), scale 0.0374, peak
  centred on the group axis (instance offset (+6.18, 0, +4.28)).
  From the room's viewing spot (0, 1.7, -60) the peak sits
  ~540 m out at ~5.1 deg elevation, apex world y 50.3 m — a VERY
  distant landmark with sky above it and on both sides. First try
  at z -430 filled the glass edge-to-edge and read as a nearby
  hill; the render verdict moved it to -600.
- Distant ground: a flat muted sage plane (top y -1.0, x ±320,
  z -72..-820) under the real WoodlandGround (y -0.18, ends
  z -185) — hidden where the real terrain exists, IS the ground
  past z -185, and buries the Fuji tile's slab edge.

### 14.3 The train — GDScript, Shinkansen-style, periodic
- 3 long white cars + blue stripe + dark window band + grey roof +
  streamlined 8-sided nose cone, ~32 m long, near-real Shinkansen
  proportions (3.0 m tall, 10 m long per car) so the train still
  reads as a train from the room's normal viewing spot 140 m away
  (a first 4-short-car version read as a thin stripe there). On a
  low viaduct (deck top y 3.45, two steel rails, 8 concrete
  pillars) at z -200 (140 m from the room). The WoodlandGround
  rises to ~2-2.8 m out there, so the line runs on a viaduct, not
  at grade. Train top y ~6.6 m = ~2.0 deg elevation from the room,
  well below the Fuji's snow line (~24.6 m world y, ~2.4 deg) —
  the snow cap stays visible above the train at all times.
- Timing: one pass every 55 s, 24 s crossing west -> east
  (x -150..+150), 31 s clear gap — never a constant stream.
  Position is a pure function of time (`train_x_at` /
  `train_visible_at` in `special_rooms.gd`); `set_train_time(t)`
  poses it exactly for tests and renders.
- The old layered vista is GONE: 3 far peaks, 5 foothills,
  3 waterfall ribbons removed; clouds cut from 6 to ONE faint
  cloud high above the summit (25, 26, -280). Bench + telescope
  stay; the 150 s local sunrise/sunset loop stays.

### 14.4 Camera far planes — 120 -> 800 (required, not optional)
The Fuji's far tile edge sits ~690 m from the room; every camera
that could see it was clipped at 120 m. Raised to 800:
`scenes/player/player.tscn` (FPP head camera),
`scripts/player/player.gd` (TPP), `scripts/player/painting_view.gd`,
`scripts/player/photo_mode.gd`, `scripts/vr/vr_game.gd`. The old
merge note's "both camera far planes (120) are restored" was
wrong in both directions — there are five, and 120 hides the Fuji.

### 14.5 Verification (Godot 4.7, restore work copy, 2026-11-29)
- `--check-only` clean on all touched/new scripts; `--import`
  0 errors, no loose texture file generated.
- test_phase6a ALL PASS (567 checks); test_phase6b 72/72;
  test_phase3, test_phase5, test_door (41), test_map,
  test_court_fix (33), test_festival_clothes (761), test_shiba
  (52), test_fps120 (45 passed, 0 failed) — no regressions.
  New checks: exactly one far mountain (Fuji apex 50.3 m),
  zero waterfall ribbons, ≤2 clouds (1), no foothills, Fuji
  mesh carries its photographic snow texture, train starts
  x -150 / centred x 0 mid-pass / hidden in the gap / repeats
  after one period, train top (5.8) below the snow line (24.6).
- Renders viewed (`shots_fuji/`): mountain_notrain,
  mountain_train, mountain_windows_train,
  mountain_windows_notrain, vista_overview, vista_top,
  vista_centred — Fuji reads as a distant snow-capped cone with
  sky around it, train crosses low in front of it with the snow
  cap clear above, slab edge hidden. The Fuji GLB alone was
  rendered from north/south/east/west/high before placement
  (north face is the snowy face; crater visible).
- Video path `gallery_builder.gd` line 762 verified intact
  before and after (`res://videos/video_20260408_150359.ogv`).

### 14.6 Honest limits (Pro must playtest these on Kali)
- 120 FPS on his RTX 3050 with the Fuji + viaduct in view; the
  Fuji is one 8k-tri mesh, the vista is cheap, but his playtest
  decides.
- The Fuji's photographic snow streaks down the slopes below the
  nominal 50% snow line, so the train crosses white-streaked
  lower slope, not green forest — the snow CAP is never covered,
  but the "snow line" is not a clean edge on this real terrain.
- No exported-build check was run in this restore (project
  renders + headless suites only); the merged zip's export
  should be booted once on Kali before calling this final.
- The mountain reads as Fuji from the window; from directly
  above (never a player view) the tile is an irregular blob
  with the Hoei lobe — real geography, not a defect.
