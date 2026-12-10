# How it works

A tour of the code: the transparent window trick, the soft-body slime, the hats, and where everything lives. To change how the slime behaves, see [Tweaking](tweaking.md).

## The window

Godot can't draw outside its own window, so the trick is to make the window the whole screen and then make most of it "not there":

1. **The window** is borderless, transparent (`display/window/size/transparent` plus per-pixel transparency), always on top, and sized to the screen's *usable* area, so the slime's floor is the top of your taskbar or dock (`scripts/app/desktop_window.gd`).
2. **Click-through:** every frame, `scripts/app/click_through.gd` collects a shape for everything on screen (slime, snacks, toys, speech bubbles, particles) and passes it to `Window.mouse_passthrough_polygon`. The OS only sends mouse events inside that polygon to the window. Everywhere else, clicks reach the app underneath.
3. **One polygon, many things:** the OS takes a single polygon. `scripts/app/passthrough.gd` merges overlapping shapes, then joins separate ones with zero-width "bridges" (out along a line and back along the same line, which adds no area).
4. **On Windows** that polygon also *clips drawing* (Godot uses `SetWindowRgn`), which is why bubbles and particles are included in it too.
5. **While you drag**, or while the menu is open, the whole window takes the mouse, so a fast flick can't escape the shape and drop the slime, and a click anywhere closes the menu.
6. The slime's eyes follow your cursor anywhere on screen because it reads the global mouse position (`DisplayServer.mouse_get_position()`) rather than waiting for mouse events.

## Monitors, scaling and dark mode

- **Monitor layout** (`scripts/app/monitor_layout.gd`): each monitor's rectangle on the desktop, its usable area and its UI scale, re-read every 2 seconds so changes (resolution, scaling, taskbar, monitors plugged in, unplugged or rearranged) are followed.
- **Crossing monitors:** a window can only sit on one monitor, so the window moves instead. While you hold the slime, its collision box covers every monitor's area rather than just the window's, so it can be pulled past the edge. As soon as the cursor is over another monitor, `main.gd` asks `desktop_window.gd` to move the window there, and everything placed in window pixels (the slime's particles, snacks, particles, the hand) is shifted by the window's movement, so nothing jumps on the desktop. The slime's size then eases to the new monitor's scale.
- **UI scale** (`scripts/app/display_scale.gd`) follows the OS's setting. On **Windows** that's per monitor (its effective DPI). Godot only declares itself *system* DPI aware, which would make Windows blur the window on monitors with a different scale, so CI patches the exported `.exe`'s manifest to *per-monitor (v2)* DPI aware ([`build/windows-dpi-manifest.py`](../build/windows-dpi-manifest.py)). On **macOS**, Godot measures every screen in pixels of the sharpest one, so one scale fits all. **X11** has one setting for the whole desktop: `GDK_SCALE` or `QT_SCALE_FACTOR` if set, else `Xft.dpi` (read with `xrdb`), else a guess from the monitor's pixel density.
- **Dark mode** (`scripts/app/appearance.gd`, colours in `scripts/util/ui_palette.gd`): `DisplayServer.is_dark_mode()`, with Godot's theme-change callback plus a re-check every 2 seconds. The menu's icons are small SVGs rendered at the monitor's scale, so they stay sharp.

## The menu

- **Drawn, not a popup** (`scripts/app/slime_menu.gd`): the right-click menu is a node in the app's own window, drawn in code like the bubbles, so it can be any shape and animate. Its body is a rounded box with a gentle dome for a top, built as one polygon (`_outline()`). The dome is the slime's own profile, and a faint face sits in it that blinks and looks at your cursor. It pops open with an overshoot, and when you change page its body eases to the new page's size, with the contents shrunk to fit it on the way so nothing sticks out. A clicked button squashes and springs back (`_item_scale()`), and what it does waits until it has (`CLICK_TIME`). All of this is drawn through `draw_set_transform()`, so helpers that set their own transform (`Treasure.draw_coin()`, `Food.draw_food()`) can't be used in it.
- **Pages, not submenus:** each page is a list of items (chips, colour swatches, hat tiles, segmented choices and switches) that `_measure()` lays out in a grid. A page too big for the screen is scaled down to fit. The menu sits above the slime's head, leaning to whichever side has more room, and is kept on screen.
- **It only reports:** a pick emits a signal (`feed_chosen`, `hat_chosen`, …) and `main.gd` acts on it. `hover_changed` tells the slime what you're pointing at, and `Slime.menu_hover()` turns that into a look (`menu_focus`, which `gaze.gd` puts first) and a face (`menu_mood`, which `mood.gd` reads).
- **Icons** (`scripts/app/menu_icons.gd`): every icon is a small SVG kept as text in the script, rendered with `Image.load_svg_from_string()` at the monitor's UI scale and cached. The outline colour is swapped for the palette's ink, so they stay readable in dark mode.
- **Font** (`scripts/util/ui_font.gd`): Nunito, a rounded font under the [SIL Open Font License](../assets/fonts/OFL.txt), as one variable-weight WOFF2 file of 39 KB holding the Latin letters. `FontVariation` picks each weight (body text 750, labels 800, titles 900). `UiFont.install()` makes it the default font, so the bubbles and the menu both use it. Any letter it lacks falls back to Godot's built-in font.

## The 3D slime

- **Only the slime (and, with *3D extras*, its slimelings and the paper plane) is 3D, and only where it is:** the window itself draws only 2D. The slime is rendered off-screen on a small *stage* that follows it around (`scripts/util/stage_3d.gd`). The stage is its own viewport, a little bigger than the slime, with an orthographic camera set up so that one 3D unit is exactly one screen pixel (3D *y* points up, screen *y* points down). Its picture is drawn into the window on whole pixels, behind the snacks, particles and bubbles, which are 2D. This saves the GPU from clearing, multisampling and resolving a screen-sized 3D buffer every frame. In a test on a 1920×1080 screen with Mesa's software renderer (llvmpipe), GPU time per frame went from 23 ms to 8 ms at the same quality (4 ms on *Low*).
- **Soft body** (`scripts/slime/soft_body.gd`): the slime's body is 72 particles spread over its surface, held together by **shape matching** (Müller et al., 2005). Every physics step it finds the rotation, plus a little volume-preserving stretch, that best fits the particles to their rest shape. Then it pulls each particle part of the way back toward where that fit says it belongs. Each particle bumps into the floor and screen edges on its own, so landings, wall splats and dangling all come out of the simulation. It runs at a fixed 120 Hz and costs about 0.1 ms per frame.
  - A spring-damper on each particle's distance from its goal makes wobbles settle.
  - A strain limit stops a wild shake from pulling it into a noodle.
  - The body rights itself faster when it tips forward or back than when it tips sideways, so it swings when you shake it but keeps its face toward you.
- **Behavior moves it only through physics:** a hop is a kick of velocity. Squash, stretch, lean, puffing up and melting change the *target shape* the jelly tries to hold. Turning and twirling change which way it wants to face.
- **Rendering** (`shaders/`):
  - `slime_deform.gdshaderinc` bends a smooth mesh of the rest shape (2,562 vertices) to follow the particles. Each vertex moves by a smoothly weighted blend of the nearby particles' offsets. Its normal is bent by the same blend's derivative, so the lighting follows the squish.
  - `slime_body.gdshader` paints it to look like the 2D cartoon, using flat cartoon colors rather than realistic lighting. It has a soft light patch, a darker bottom, a glow along the lower edge, and crisp glossy highlights that stay fixed to the "light" as the body turns.
  - `slime_outline.gdshader` is the dark outline: the same bent mesh pushed outward and drawn inside-out, so only a rim shows around the edge.
  - `blob_shadow.gdshader` is the soft shadow on the floor, drawn in 2D (`scripts/util/blob_shadow.gd`).
- **Face and belly:** they're drawn with ordinary 2D drawing calls into a small off-screen texture (a `SubViewport`, `scripts/slime/slime_view.gd`). The body shader wraps that texture onto the front of the slime, so the face squashes, stretches and turns with the body. When it peeks to the side, its face really goes around the side.
- **Its arm** (`scripts/slime/slime_arm.gd`): when it holds the chalk, its jelly arm is a tube mesh rebuilt each frame through points the chalk gives (`Chalk.arm_shape()`), drawn on the same 3D stage as the body, shaded by the same code (`shaders/slime_shading.gdshaderinc`) and outlined the same way. It starts inside the body, so the depth buffer hides its base and the two outlines meet where it comes out, and it swells a little there, so it looks pulled out of the jelly.

## Hats

- **Where a hat sits** (`scripts/slime/slime_hat.gd`): every frame it finds four points around the head (left, right, front, back) at the height where the hat's band goes, bent exactly as the mesh is drawn (`SlimeView.surface_world()`, the vertex shader's bending done on the CPU for four points). They give the hat's *seat*: where it is, which way is up and which way it faces. The seat rises if the top of the head stretches higher (so the head never pokes through), and it can't tip far toward or away from you (you'd be looking into the hat). A hat worn at an angle rests on the low edge of its band, not its middle, so it never sinks into the head.
- **How it moves** (`scripts/hats/hat_rig.gd`): the hat stays on the seat; it never lifts off. It rocks a little on it: a damped spring, driven by the head's jerks and by gravity, tips it a few degrees and back, eased in so it never stops dead at its limit. This runs at a fixed 120 Hz, with the seat moving smoothly between frames.
- **Soft parts** (`scripts/hats/hat_part.gd`): brims, the witch's crown, pom-poms and leaves are trees of nodes. Some nodes are pinned to the hat. Like the slime's own jelly, every other node has a damped spring pulling it back to its spot on the hat, set by how fast it wobbles: its stiffness picks 2 to 5 Hz, never faster than the slime, so parts sway and flop instead of buzzing. Each node's spring pulls toward its own spot on the hat rather than off its parent, so sagging tips don't drag the rest down. The springs hold the shape up against gravity only as far as the hat feels its weight: sitting still it looks as designed, in the air (where everything falls together) a brim doesn't flip up, and on landing it flops down. A node of stiffness 1 is firm (the cowboy hat's brim, the lower crowns of the witch hats): it doesn't wobble at all, starting each step on its spot and only giving way where the head pushes into it. A part can be softer up and down than across (`flap`): the witch brims flap up and down without twisting round, and linked neighbours are tied to flap together, so a brim moves in broad waves rather than scalloping between its spokes. Each node also keeps its distance from its parent, and brims are rings of spokes with links around each ring, so they move like cloth; those are solved with **position-based dynamics** (Müller et al., 2007). Each node's turn (which bends the mesh) is built on its parent's, so a curved crown doesn't twist flat however it's swung, and no joint bends more than about 45° from rest, so a whipped tip can't fold back on itself. Nodes are pushed out of the slime's body (`scripts/hats/hat_body.gd`), so a brim drapes over the head instead of sinking into it. The body's shape is fitted each frame through the middle of its sides and the top of its head as they're drawn. It's an ellipsoid over the gumdrop's dome, squashing and stretching with it, and squares off into a rounded box when the slime is a cube, so brims clear its corners. Once a hat has been still for half a second its parts stop simulating and ride along rigidly, and a jolt or quick turn of the head wakes them, so a resting hat costs next to nothing.
- **Holding things:** what the slime carries on its head (the paper plane, a snowball, a block, a caught butterfly, a perched bird) goes to `Slime.hold_point()`, not the top of the hat. A hat design names a spot that suits it in hat space (`HatDesign.hold`; by default the very top), and `SlimeHat.hold_point()` maps it to the screen as the hat is now. If the spot is near one of the hat's soft nodes (within `HOLD_REACH`), it follows that node as the mesh does, so a bird on a witch's brim bobs with the brim. Without a hat, it's the top of the head.
- **Drawing** (`shaders/hat*.gdshader*`): each hat is one mesh (`scripts/hats/hat_mesh.gd`, built from surfaces of revolution, bent into shape). Each vertex follows up to four of the rig's nodes by weight (*linear blend skinning*, done in the vertex shader from uniform arrays). The hat is drawn on the slime's 3D stage, so the two hide each other where they should. It's drawn in the same cartoon style, with a soft light/shade edge, a glint on shiny things and an inside-out outline.
- **Hat pictures** (`scripts/hats/hat_showcase.gd`): the menu's *Style* page shows every hat, each on its own turning, bobbing slime head in the slime's colour. All of them are drawn by one small 3D stage into one picture, which the menu draws over its tiles. The stage only renders while the page is showing.

## Toys

- **One base class** (`scripts/world/toy.gd`): every toy is a `Toy`, a 2D node that draws itself in code. It knows whether it's in your hand, fades itself away when nobody has played with it for a while, and bounces off the slime by asking for its body (a rectangle and a velocity) rather than knowing what a slime is. The hand drags a toy that's grabbable and taps one that isn't (treasure, butterflies, the magic hat). A toy can read where your cursor is (`cursor_at()`), which is how a snowball knows it hit you. A toy tells the app about anything else through one signal, `happened` ("treasure", "rain", "merge", "toppled", "snow_hit", "snow_splat", "poof", "encore", "gift"…), and `main.gd` turns that into the slime's reaction.
- **The toybox** (`scripts/world/toybox.gd`) is the toys' parent. Toys come out in *sets* (a block tower, one dig's treasure); bringing out a fourth set sends the oldest away, never the newest or one you're holding.
- **Activities and toys:** an activity that plays with a toy names its kind (`toy`), so picking that toy up or throwing it invites the slime to that activity, and the *Play* menu starts one by name. A toy that belongs to someone else's game says so (`game`: the dove, bunny and flowers belong to the magic show). Its `finish()` runs however the activity ends (done, a snack, you picking the slime up), so it never leaves a stick stuck in mid-air.
- **Favourite games** (`scripts/slime/favourites.gd`): grabbing, throwing or tapping a game's toy, or choosing the game from *Play*, adds a fondness point to that game (once per 20 seconds, so a flurry of throws counts once). A game the slime played with you never joining in loses half a point. `catalog.gd` multiplies each game's weight by 1.12 to the power of its points, and the points are saved with the pet.
- **Practice** (`scripts/slime/skills.gd`): every second the slime spends in a game counts as practice at it, and its skill is `1 - e^(-seconds / 900)`. A game reads its own with `_skill()` (0 to nearly 1) and uses it to tighten its aim or its timing. The seconds and its records are saved with the pet.
- **Sticky toys:** a toy with `sticky` set (the chalk) rides on the cursor once clicked instead of being dragged. The hand keeps it as `dragging` with `carrying` set, so the window still takes the whole mouse, and passes the left button on as `pen(down, at)`. A right-click, a shake, 30 seconds of rest or leaving the screen puts it down (`release()`). A finger drags it as usual, with the pen down.
- **On the desktop itself:** a chalk doodle draws behind the slime (`z_index` -1), and when you click where a doodle and another toy overlap, the other toy wins. A bird can be drawn to crumbs: when the slime eats, the toybox passes `crumbs()` on to every toy.
- **Physics, all in GDScript:** the engine's 2D physics isn't built into the slimmed-down export templates, so each toy moves itself. The paper plane is a little glider: lift that grows with its speed curves its path upward, so a gentle throw sails down in long swoops and a hard one loops the loop. The kite is lifted and pushed by a gusty breeze and held by its string, and the tug on the string is what drags the slime along; its tail is a chain of points that trails behind (Verlet). The stick is a rigid rod whose two ends bounce off the floor and walls separately, so it tumbles and skids.
- **Building blocks** (`scripts/world/box_world.gd`) use a small rigid-body solver after Erin Catto's Box2D-Lite: boxes collide by separating axes and clipping (up to two contact points), and contacts are solved with sequential impulses and warm starting, which is what lets a tall stack stand still. The slime is an ellipse in it, moved from outside each step: it shoves blocks about, and blocks can rest on its head, but they never push it. Your hand holds a block with a soft spring, so you can yank one out of the middle of a tower. Once all the blocks are still the solver sleeps, and it costs nothing.
- **Toys meeting toys** (`scripts/world/toy_physics.gd`): every toy still moves itself, but once a frame, before they move, the toybox has the shared physics sort out where they meet. A toy that bumps into things gives its shape as `solids()`: circles, each with a mass (in blocks: a block weighs about 1, the ball 0.7, a slimeling 0.6, the stick 0.75 as three circles along it, a snowball up to 0.45, a balloon and a paper plane 0.04) and a bounce. Two circles that overlap push each other apart with equal and opposite impulses shared out by mass, plus a little friction, and each toy applies its share in `bumped()`, its own way (a slimeling's soft body dents, a snowball thrown hard bursts, the stick spins). Circles meet blocks inside the block tower's own solver (`BlockTower.hit_circle()`), against the block's mass and moment of inertia, so a thrown ball sends blocks spinning off a tower while a paper plane barely moves one. Hits slower than 60 pixels/second don't bounce, so a ball can rest on top of a tower. Something in your hand has infinite mass: it moves with your hand (`Toy.moving`) and swats everything else.
- **Rain on toys:** a raindrop stops on the first toy whose `rain_shape()` it falls into (its solids, or the plane's whole wingspan, or a block) and calls its `rained_on()`: a paper plane soaks it up (`wet`: heavier, more drag, less lift, so it slows and sinks, then dries over 6 seconds), a balloon is patted down, a snowball melts a little, and a butterfly flutters out from under the cloud. Rain that reaches the floor washes chalk doodles away (`rain_on_floor()`), and a ball or slimeling landing in a puddle splashes it (`Toybox.splash()`).
- **Wind:** a flying kite blows on the toys around it. `Kite.wind_at()` gives the breeze anywhere (its strength and direction, weakest at the floor and full strength a kite string's length up), and every frame the toybox adds up all the flying kites' breezes at each toy into `Toy.air`. A paper plane works out its lift and drag from its speed through the air (`vel - air`), so a tailwind carries it along (and, as it's slower through the air, it sinks sooner); a balloon's drag eases it toward the air's speed, so it drifts downwind, and a breeze wakes one resting on the floor.

## Rendering and frame rate

The renderer is *Compatibility* (OpenGL), which is the most reliable for transparent windows and the lightest on your GPU. The frame rate is at most 60, lower while all is calm (`scripts/app/frame_pacer.gd`, see [Graphics quality](guide.md#graphics-quality)), and the project doesn't stop your screen from sleeping.

## Files

| File | What's in it |
| --- | --- |
| `scripts/main.gd` | The composition root: creates the parts below and wires their signals together. Holds no game logic |
| **`scripts/app/`** | **The desktop-pet shell** |
| `desktop_window.gd` | Transparent window on one monitor, moving between monitors, following changes to them, always-on-top; signals `world_changed` |
| `browser_window.gd` | The same for the web version: the window is the canvas, which the page sizes to fit above its taskbar |
| `monitor_layout.gd`, `display_scale.gd` | Where the monitors are and their usable areas; each one's UI scale |
| `appearance.gd` | Light or dark UI, following the OS (or the *Theme* menu) |
| `click_through.gd` | Collects shapes from everything clickable and updates the OS click-through polygon each frame |
| `passthrough.gd` | Merges those shapes into the single click-through polygon |
| `hand.gd` | The mouse (and touch): pokes, drags, petting, bubble pops, right-click or touch and hold; signals `touched` on every interaction |
| `slime_menu.gd` | The right-click menu: the slime's thought bubble, with pages. Only emits signals (`feed_chosen`, `hat_chosen`, …) |
| `menu_icons.gd` | The menu's icons, as SVG text, rendered and cached at each size |
| `settings.gd`, `save_store.gd` | Size/screen/on-top/theme/quality/3D-extras settings, and saving/loading them with the pet |
| `frame_pacer.gd` | Sets the frame rate: full while anything is busy (it's given checks to ask), lower once all has been calm for a moment |
| `slime_effects.gd` | Listens to the slime's signals (landed, ate, hummed…) and spawns particles. The slime never touches particles itself |
| **`scripts/slime/`** | **The slime** |
| `slime.gd` | `Slime`: a facade. Owns the parts below, runs them in order each frame, and is the only thing the outside world talks to |
| `body.gd` | Position, bounds, landing/wall contacts, squash and lean goals; drives the soft body |
| `soft_body.gd` | The jelly physics (shape-matching soft body) |
| `slime_shape.gd`, `slime_view.gd` | The rest shape and mesh, and the cube it can turn into; drawing the mesh and outline (on a 3D stage), the shadow and the face/belly texture |
| `needs.gd`, `feelings.gd`, `speech.gd`, `belly.gd` | Stats; short-lived emotions and blinking; speech/thought bubbles; snacks digesting inside |
| `attention.gd` | How long since you last interacted, and the resulting pace for idle behaviour (the falloff) |
| `brain.gd`, `states/` | The behaviour state machine (State pattern): idle, crouch, air, held, sleep, activity |
| `activities/` | One file per activity (Strategy pattern), plus `catalog.gd`, which picks one by weight and lists the games for the *Play* menu |
| `gaze.gd`, `appetite.gd`, `mood.gd` | Where it looks; spotting and eating food; its mood text and face |
| `form.gd` | Which shape it's in: its own, or (for a while after a sugar cube) a cube |
| `favourites.gd` | How fond it is of each game, from how often you join in |
| `skills.gd` | How good it's got at each game with practice, and its records |
| `slime_hat.gd` | The hat it's wearing: where it sits on the head, its hit area, and handing it to the view |
| `slime_arm.gd` | Its jelly arm (holding the chalk), drawn in 3D with the body |
| `skin_painter.gd`, `overlay.gd` | Drawing the face/belly texture; the speech and thought bubbles |
| **`scripts/hats/`** | **Hats** |
| `hat_catalog.gd`, `designs/` | Every hat (one file each, extending `HatDesign` in `hat_design.gd`): name, where it sits, its parts and its mesh |
| `hat_rig.gd`, `hat_part.gd`, `hat_body.gd` | A hat's physics: sitting on the head (and rocking), its soft parts, and the body they stay out of |
| `hat_mesh.gd`, `hat_model.gd` | Building a hat's mesh; drawing it, bent by its rig |
| `hat_showcase.gd` | The menu's hat pictures: every hat on a little turning head, on one 3D stage |
| **`scripts/world/`** | **Things around the slime** |
| `pantry.gd`, `food.gd` | The snacks on screen; one snack's physics, drawing and stats |
| `toy.gd`, `toybox.gd` | What every toy shares (the hand, fading away, bouncing off the slime, meeting other toys); the toys on screen, in sets of which at most three are out |
| `toy_physics.gd` | The toys' shared physics: round toys bumping into each other and into blocks |
| `ball.gd`, `stick.gd`, `paper_plane.gd`, `kite.gd` | The ball, the fetch stick, the paper plane and the kite: each one's physics and drawing |
| `paper_plane_model.gd` | The paper plane in 3D (*3D extras*): a folded dart on its own small stage, shaded paper (`shaders/paper.gdshader`) with its edges drawn as screen-facing ribbons (`shaders/paper_edges.gdshader`), since paper has no thickness to outline the way the slime and hats are |
| `block_tower.gd`, `box_world.gd` | Building blocks: carrying, placing, the tower and noticing when it topples; the rigid-box physics they use |
| `rain_cloud.gd`, `treasure.gd`, `dirt_pile.gd`, `slimeling.gd` | The rain cloud and its puddles; coins and gems; the pile left by digging; the tiny slimes (with *3D extras*, each has its own `SlimeBody` and `SlimeView`, the big slime's soft body and renderer at a third of the size) |
| `snowball.gd`, `butterfly.gd` | A snowball (rolled, carried, thrown, bursting into snow); a butterfly (fluttering, fleeing the slime, resting on your cursor or its head) |
| `magic_hat.gd`, `dove.gd`, `bunny.gd`, `bouquet.gd` | The magic show: the upside-down top hat and wand, and what comes out of it |
| `balloon.gd`, `bird.gd` | The keepy-uppy balloon (floaty physics, its string, counting bats); the visiting bird (flying in, hopping, trusting the slime, perching on its head, being frightened off) |
| `chalk.gd`, `doodle.gd` | The stick of chalk (and the shape of the slime's arm holding it, or you drawing with it); a doodle, its shapes, and drawing it bit by bit |
| `fx.gd` | Particles: hearts, droplets, crumbs, sparkles, z's, music notes, bubbles, puffs of snow and smoke |
| `scripts/util/shapes.gd` | Small polygon helpers |
| `scripts/util/ui_palette.gd` | The UI's light and dark colours |
| `scripts/util/ui_font.gd`, `assets/fonts/` | The UI's font (Nunito, with its licence) at each weight |
| `scripts/util/render_quality.gd` | The *Quality* presets: multisampling, mesh detail, frame rates |
| `scripts/util/stage_3d.gd` | A small 3D scene drawn into the 2D window, covering just the rectangle it's given |
| `scripts/util/blob_shadow.gd` | A soft shadow ellipse |
| `shaders/*.gdshader*` | Mesh bending, cartoon shading, outline, shadow; hats (skinning, shading, outline) |
| `build/` | How the release builds are made (see [Building](building.md)). Godot ignores this folder |
| `web/shell.html` | The web version's page: the pretend desktop, laying out the game's canvas above the taskbar, the loading screen, and starting the game |
| `export_presets.cfg` | Export settings for Linux, Windows, macOS and the web |
