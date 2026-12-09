# Tweaking

Knobs worth turning, and where to find them. All paths are under `scripts/` unless they say otherwise.

- How fast it gets hungry, sad or sleepy: `FULL_DECAY`, `HAPPY_DECAY`, `ENERGY_DECAY`, `ENERGY_REGEN` at the top of `slime/needs.gd`.
- **How fast it calms down when ignored:** `grace`, `half_life` and `min_rate` in `slime/attention.gd`.
- **How jiggly it is:** the knobs at the top of `soft_body.gd`.
  - `stiffness_hz`: lower is softer and slower to wobble.
  - `wobble_damping`: lower makes wobbles last longer.
  - `stretchiness`.
  - `max_strain`.
  - `hang_support`: how much it stretches when held.
- **How quickly it settles after landing:** `SETTLE` in `slime/body.gd` (higher stops it sooner; it only damps the body's up-and-down motion while it's on the floor, so the jelly still wobbles).
- Which activities it picks and how often: `weight()` in each file under `slime/activities/`, and `_decide()` in `slime/states/idle.gd`. To add an activity, extend `SlimeActivity` and add it to the list in `activities/catalog.gd`.
- Base size and shape: `HALF_W`, `HEIGHT` and `BOTTOM_ROUNDNESS` in `slime/slime_shape.gd`. There's also the in-game *Size* menu.
- The look: colors in `COLORS` (`slime/slime.gd`). Shading and highlights are in `shaders/slime_body.gdshader`.
- Snack effects: `EFFECTS` in `food.gd`.
- **The cube form:** how long it lasts, `CUBE_TIME` in `slime/form.gd`; its size, turn, tilt and how rounded its edges are, the `CUBE_*` constants in `slime/slime_shape.gd`; its checks, `cube_pixels` in `shaders/slime_body.gdshader`; its face, `_draw_pixel_face()` in `slime/skin_painter.gd`.
- **Hats:** add one by extending `HatDesign` in `scripts/hats/designs/` and listing it in `hat_catalog.gd`. In its `build()`, add pieces with `HatMesh.lathe()` and soft parts with `HatDesign.soft_brim()`, `pom_pom()` or your own `HatPart`. A crown that curls over can be swept along a curved spine through the lathe's `warp`, as `pale_witch_hat.gd` does. How a hat lifts and tilts: the constants at the top of `hats/hat_rig.gd`. How floppy a part is: the stiffness of each node (in its design); how fast stiffness 0 and 1 wobble: `SOFTEST_HZ` and `STIFFEST_HZ` in `hat_part.gd`. Whether the whole hat is jelly: `rig.soft = true` in its `build()`; how much it sways and squashes: the `SWAY_`/`SQUASH_` constants in `hat_rig.gd`. Where it sits: `seat`, `lean` and `rim` in its design. Shading: `shaders/hat.gdshader`.
- **Graphics quality presets** (multisampling, mesh detail, frame rates): `preset()` in `util/render_quality.gd`. How long things must be calm before the frame rate drops: `SETTLE` in `app/frame_pacer.gd`, and what counts as busy is the list of checks given to it in `main.gd`.
