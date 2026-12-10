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
- **Favourite games:** the constants at the top of `slime/favourites.gd`: points for joining in (`JOINED`) and lost when you never do (`IGNORED`), the limits (`MOST`, `LEAST`), how long a flurry of play counts as one join (`COOLDOWN`), and how much likelier each point makes a game (`PER_POINT`).
- **Practice makes perfect:** `SCALE` in `slime/skills.gd` is how many seconds of a game get it about two thirds of the way to perfect; `STARS` is how many stars the stats card shows.
- **Toys:** how many sets can be out at once, `MAX_SETS` in `world/toybox.gd`; how long each toy stays with nobody touching it, and without you touching it, `lifetime` and `play_limit` in its `_init()` (defaults in `world/toy.gd`). Each toy's feel is in the constants at the top of its file in `world/`: the paper plane's `GLIDE_SPEED` and `GLIDE_RATIO`, the kite's `LINE`, `BREEZE` and `LIFT`, the rain cloud's `RAIN_TIME` and `DROP_RATE`, what treasure is worth (`VALUES`), how blocks feel (`SIZES` in `block_tower.gd`, friction in `box_world.gd`), how hard a snowball has to hit to burst (`BURST`), the butterflies' `SPEED` and wing colours (`WINGS`), the tricks in a magic show (`TRICKS` in `activities/magic.gd`), the balloon's float (`GRAVITY`, `DRAG`) and bounce (`BAT`), how fast a cursor has to move to frighten the bird (`SCARE_SPEED`) and its colours (`PLUMAGE`), how high above the floor you can draw with the chalk (`BAND`), how hard to shake the cursor to put the chalk down (`SHAKE_SPEED`, `SHAKE_TURNS` and `SHAKE_TIME` in `app/hand.gd`), and the chalk colours and doodle shapes (`COLORS`, `SHAPES` in `doodle.gd`). To add a toy, extend `Toy`, bring it out with `toybox.add()`, and give the activity that plays with it `toy = "<its kind>"`; add it to `GAMES` in `activities/catalog.gd` to put it in the *Play* menu.
- **The cube form:** how long it lasts, `CUBE_TIME` in `slime/form.gd`; its size, turn, tilt and how rounded its edges are, the `CUBE_*` constants in `slime/slime_shape.gd`; its checks, `cube_pixels` in `shaders/slime_body.gdshader`; its face, `_draw_pixel_face()` in `slime/skin_painter.gd`.
- **Hats:** add one by extending `HatDesign` in `scripts/hats/designs/` and listing it in `hat_catalog.gd`. In its `build()`, add pieces with `HatMesh.lathe()` and soft parts with `HatDesign.soft_brim()`, `pom_pom()` or your own `HatPart`. A crown that curls over can be swept along a curved spine through the lathe's `warp`, as `pale_witch_hat.gd` does. How far a hat rocks: the `TILT_`, `MAX_TILT` and `MAX_TIP` constants in `hats/hat_rig.gd`. How floppy a part is: the stiffness of each node (in its design); 1 is firm; how fast stiffness 0 and just under 1 wobble: `SOFTEST_HZ` and `STIFFEST_HZ` in `hat_part.gd`. How much more a brim flaps up and down than it swings round: the part's `flap`. Where it sits: `seat`, `lean` and `rim` in its design. Shading: `shaders/hat.gdshader`.
- **Graphics quality presets** (multisampling, mesh detail, frame rates): `preset()` in `util/render_quality.gd`. How long things must be calm before the frame rate drops: `SETTLE` in `app/frame_pacer.gd`, and what counts as busy is the list of checks given to it in `main.gd`.
