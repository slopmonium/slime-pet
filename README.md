# Slime Buddy 🟢

![Slime Buddy preview](preview.gif)

A little 3D jelly slime that lives on your desktop. It hops around along the top of your taskbar while you work. It's a real soft body: it squishes when it lands, splats against the screen edges, dangles and swings when you pick it up, and jiggles when you rub it. You can feed it, pet it and throw it. When it's bored it finds things to do: it dances, blows bubbles, melts into a puddle, plays with its ball and more. Clicks anywhere except the slime go straight through to the windows behind it.

**Try it in your browser:** https://slopmonium.github.io/slime-pet/ (on a phone too). The web version lives on a little pretend desktop instead of yours; see [The web version](#the-web-version).

Made with **Godot 4.7** (tested with 4.7.2; should work in 4.4 or newer). Everything is made in code and shaders, so there are no image or model assets.

## Running it

1. Download Godot 4.7 from https://godotengine.org/download (the standard build is fine; you don't need .NET).
2. Open Godot, click **Import**, choose this folder's `project.godot`, then **Import & Edit**.
3. Press **F5** (or the ▶ Run button).

> **If the slime shows up inside the editor instead of on your desktop:** Godot 4.4+ can run games embedded in its **Game** tab. This project ships with that turned off. If it's on anyway, open the **Game** tab, click its **Game Window Options** button (top-right) and untick **Embed Game on Next Play**.

To make a standalone app you can double-click (no Godot needed), see [Exporting](#exporting) below.

## Playing with your slime

| Do this | What happens |
| --- | --- |
| **Rub** the cursor back and forth over it | Petting. The jelly ripples under your cursor, then hearts, blushing, and happiness goes up |
| **Hover** over it | A card with its mood, happiness, fullness and energy |
| **Click** it | A poke. It dents under your click and giggles, or wakes up if asleep |
| **Drag** it | Pick it up by the scruff. It dangles and swings below the cursor. Fling it and it splats off the screen edges (too hard and it gets dizzy). Carry it onto another monitor and it moves there |
| **Click a bubble** it blew | Pop! |
| **Drag its ball** | Pick it up and throw it. The slime watches you hold it, then chases after it |
| **Right-click** it | The menu: Feed, Pet, Nap, Color, Hat Shop, Size, Theme, Quality, Always on top, Move to next screen, Quit |

**Feeding:** *Feed ▸ Apple / Cookie / Candy / Rainbow Berry / Sugar Cube* puts a snack in the air near the slime, where it hangs, bobbing gently, until you pick it up, however long that takes. The slime looks at it and, if it's hungry for it, asks for it with a thought bubble, but waits for you. Once you let go, the snack drops, and the slime hops over and gobbles it up. You can watch the snack dissolve inside its belly. You can also drag a snack around, toss it at the slime, or hold it up in the air and watch the slime jump for it.

- 🍎 **Apple:** filling.
- 🍪 **Cookie:** filling, makes it happier.
- 🍬 **Candy:** a sugar rush. Lots of energy, and extra-bouncy hopping and dancing for a while.
- 🫐 **Rainbow Berry:** changes its color!

When it's stuffed it turns down apples and cookies, but there's always room for dessert (candy and berries).

**Sugar Cube:** eating one turns the slime into a jelly cube for 30 seconds, with a blocky pixel-art face and a checked surface. It still squishes, hops and dangles like a cube of jelly, then sparkles back into its usual shape. Another sugar cube restarts the 30 seconds.

**Hats:** *Hat Shop…* opens a little shop window with every hat on a turning slime head. Click one and the slime puts it on (click *No Hat* to take it off). It keeps wearing it between runs. The hats are 3D, like the slime, and sit on its head as it's drawn, so they ride every squash, tilt and turn. They're not glued on: a hat hops up off the head when the slime lands, tips and rocks back when it's jerked about, and leans downhill when it's tilted. The stiff hats stay solid. The soft ones (both witch hats and the sprout) are jelly like the slime: the whole hat sways as the head moves, squashes when it lands and stretches when it leaps, and their floppy parts flop and swing back slowly, at about the slime's own wobble.
- 🤠 **Cowboy Hat:** stiff felt, with a wide brim curled up at the sides.
- 🎩 **Top Hat:** stiff, tall and dapper.
- 🧙 **Witch Hat:** a big, floppy brim that drapes and flaps, and a tall, crooked crown that sways and flops over.
- 🪄 **Pale Witch Hat:** weathered and pale, with a rumpled crown whose top flops over so the tip hangs, a silver vine band, and a broad, dark-lined brim, well past the slime's sides, that sags at the sides, drapes over the head and flaps as it moves.
- 🌱 **Sprout:** a seedling growing out of its head, with a stout stem and two long leaves that droop and flap.
- 🥳 **Party Hat:** a striped cone with a springy pom-pom.
- 👑 **Royal Crown:** gold points, pearls and gems.
- 🧶 **Beanie:** knitted, with a ribbed cuff and a bouncy pom-pom.
- 🚁 **Propeller Cap:** the propeller turns slowly, and spins up when the slime zooms around.

**Things it does on its own** when nothing else is going on (what it picks depends on its mood and energy):

| | |
| --- | --- |
| 🎵 **Dance** | Bops to a beat, swaying side to side and humming music notes (only when it's happy) |
| 🫧 **Blow bubbles** | Puffs its cheeks, blows soap bubbles and watches them float off. Click them to pop them |
| 🫠 **Melt** | Relaxes into a puddle for a few seconds, then pops back into shape (poke it to hurry it up) |
| 🙆 **Stretch** | Reaches up as tall as it can, wiggles, and flops back down. Sometimes with a yawn |
| 🌀 **Twirl** | A little hop with a full 3D spin |
| 🏀 **Boing** | Bounces in place, higher each time |
| 🐾 **Pounce** | Crouches, wiggles its bottom with a determined look... and pounces at your cursor |
| 👀 **Peek around** | Turns to look one way, then the other |
| ⚽ **Play ball** | Pops a beach ball out of the top of its head, then hops after it, bounces it off its head and kicks it around |
| 💦 **Shake off** | Shakes itself like a wet dog, flinging droplets everywhere |
| 🐌 **Slither** | Flattens out and inches along the floor like a slug, turning back at the walls |

**The ball** is yours to play with too: drag it, throw it at the slime and it bounces off the jelly. It doesn't hang around forever. It fades away after 25 seconds with nobody touching it, or after 90 seconds without *you* touching it, however much the slime plays with it. While a ball is lying around, the slime keeps an eye on it and is much more likely to go and play with it.

It also still wanders around, comes over to say hi to your cursor, and does happy wiggles.

**It calms down when you're busy.** After 15 seconds without you touching it (a click, a drag, petting, feeding, popping a bubble or using its menu), it gradually gets less restless. The time between its idle activities and thought bubbles stretches out exponentially, by half again every 45 seconds, until it's doing things about a tenth as often. Interact with it and it's straight back to full energy. Blinking, breathing and looking around never slow down, so it still looks alive.

**Monitors, high DPI and dark mode:**

- **Several monitors:** carry the slime off the edge of one monitor onto the next and it moves there, wherever your display settings put that monitor (beside, above, below). *Move to next screen* also works, going left to right. It remembers which monitor it was on by where that monitor sits, so it finds it again after monitors are plugged in or out. If its monitor is unplugged, it moves to the nearest one left.
- **High DPI:** it follows your display scaling (125%, 150%, 200%, Retina...), so it, its bubbles and its menu are the same size and stay sharp on every monitor. Carry it onto a monitor with a different scale and it smoothly resizes as it arrives. The *Size* menu works on top of that.
- **Dark mode:** the speech and thought bubbles, the stats card and the menu go dark when your system is set to dark mode, and switch as soon as you change it. *Theme ▸ Light / Dark* overrides it.

**Graphics quality:** *Quality* in the menu sets how hard your graphics card works. Below High, the frame rate drops once things have been calm for a moment and jumps straight back as soon as anything happens. Calm means the slime sitting or sleeping, nothing in your hand, the cursor off it, no ball out, and no snack falling or rolling (one hanging in the air waiting for you counts as calm).

| Quality | Edges | Mesh | Frames per second | When calm |
| --- | --- | --- | --- | --- |
| High | Smoothest (4× multisampling) | Full | 60 | 60 |
| Medium (default) | Smooth (2×) | Full | 60 | 30 |
| Low | Smooth (2×) | A quarter of the points | 30 | 20 |

**Care:** fullness lasts about 3 hours and energy about 40 minutes awake. When energy runs low the slime falls asleep for a few minutes on its own. A thought bubble shows what it wants. It also **grows a little with every snack**, up to 1.5× its starting size. Everything is saved, and it never starves while the app is closed: stats stop dropping at a floor, and it greets you when you come back.

## Platforms

| | |
| --- | --- |
| **Windows 10/11** | Supported |
| **macOS** | Supported |
| **Linux (X11)** | Supported. Needs a compositor for transparency (every mainstream desktop has one); without it the background is black. Dark mode is read through the XDG desktop portal (part of GNOME, KDE and most desktops) |
| **Linux (Wayland)** | Runs through XWayland. The project forces Godot's X11 driver because Godot's native Wayland driver doesn't support click-through yet. With fractional scaling, how sharp it looks depends on whether your compositor lets X11 apps scale themselves (GNOME: `xwayland-native-scaling`; KDE: *Apply scaling themselves*) |

Any GPU with OpenGL 3.3 (or OpenGL ES 3.0) works.

### The web version

Every release also goes up on GitHub Pages: https://slopmonium.github.io/slime-pet/. It runs in any recent desktop or mobile browser with WebGL 2 (Chrome, Edge, Firefox, Safari 15+). A browser can't put a window on your real desktop, so the page draws a small one: a wallpaper, a couple of app windows and a taskbar, with the slime hopping along the top of the taskbar. It follows your browser's dark mode (it gets a night sky) and resizes with the page.

Everything works as on the desktop, except:

- **On a phone or tablet:** drag, throw and tap work the same. **Touch and hold** (anywhere) and let go for the menu. There's no hovering on a touchscreen, so pet it with *Pet* from the menu, and the stats card doesn't show.
- No *Always on top*, *Move to next screen* or *Quit* (close the tab), and no click-through.
- Its stats are saved in the browser (IndexedDB), when you switch away from the tab and every 30 seconds.
- The UI's light/dark mode is read when the page loads. The page's wallpaper switches straight away, but the slime's bubbles and menu only catch up on a reload (or pick *Theme* in the menu).

## How it works

### The window

Godot can't draw outside its own window, so the trick is to make the window the whole screen and then make most of it "not there":

1. **The window** is borderless, transparent (`display/window/size/transparent` plus per-pixel transparency), always on top, and sized to the screen's *usable* area, so the slime's floor is the top of your taskbar or dock (`scripts/app/desktop_window.gd`).
2. **Click-through:** every frame, `scripts/app/click_through.gd` collects a shape for everything on screen (slime, snacks, ball, speech bubbles, particles) and passes it to `Window.mouse_passthrough_polygon`. The OS only sends mouse events inside that polygon to the window. Everywhere else, clicks reach the app underneath.
3. **One polygon, many things:** the OS takes a single polygon. `scripts/app/passthrough.gd` merges overlapping shapes, then joins separate ones with zero-width "bridges" (out along a line and back along the same line, which adds no area).
4. **On Windows** that polygon also *clips drawing* (Godot uses `SetWindowRgn`), which is why bubbles and particles are included in it too.
5. **While you drag**, the whole window takes the mouse, so a fast flick can't escape the shape and drop the slime.
6. The slime's eyes follow your cursor anywhere on screen because it reads the global mouse position (`DisplayServer.mouse_get_position()`) rather than waiting for mouse events.

### Monitors, scaling and dark mode

- **Monitor layout** (`scripts/app/monitor_layout.gd`): each monitor's rectangle on the desktop, its usable area and its UI scale, re-read every 2 seconds so changes (resolution, scaling, taskbar, monitors plugged in, unplugged or rearranged) are followed.
- **Crossing monitors:** a window can only sit on one monitor, so the window moves instead. While you hold the slime, its collision box covers every monitor's area rather than just the window's, so it can be pulled past the edge. As soon as the cursor is over another monitor, `main.gd` asks `desktop_window.gd` to move the window there, and everything placed in window pixels (the slime's particles, snacks, particles, the hand) is shifted by the window's movement, so nothing jumps on the desktop. The slime's size then eases to the new monitor's scale.
- **UI scale** (`scripts/app/display_scale.gd`) follows the OS's setting. On **Windows** that's per monitor (its effective DPI). Godot only declares itself *system* DPI aware, which would make Windows blur the window on monitors with a different scale, so CI patches the exported `.exe`'s manifest to *per-monitor (v2)* DPI aware ([`build/windows-dpi-manifest.py`](build/windows-dpi-manifest.py)). On **macOS**, Godot measures every screen in pixels of the sharpest one, so one scale fits all. **X11** has one setting for the whole desktop: `GDK_SCALE` or `QT_SCALE_FACTOR` if set, else `Xft.dpi` (read with `xrdb`), else a guess from the monitor's pixel density.
- **Dark mode** (`scripts/app/appearance.gd`, colours in `scripts/util/ui_palette.gd`): `DisplayServer.is_dark_mode()`, with Godot's theme-change callback plus a re-check every 2 seconds. The menu's checkmarks and arrows are small SVGs rendered at the monitor's scale in the current palette, so they stay sharp.

### The 3D slime

- **Only the slime is 3D, and only where it is:** the window itself draws only 2D. The slime is rendered off-screen on a small *stage* that follows it around (`scripts/util/stage_3d.gd`). The stage is its own viewport, a little bigger than the slime, with an orthographic camera set up so that one 3D unit is exactly one screen pixel (3D *y* points up, screen *y* points down). Its picture is drawn into the window on whole pixels, behind the snacks, particles and bubbles, which are 2D. This saves the GPU from clearing, multisampling and resolving a screen-sized 3D buffer every frame. In a test on a 1920×1080 screen with Mesa's software renderer (llvmpipe), GPU time per frame went from 23 ms to 8 ms at the same quality (4 ms on *Low*).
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

### Hats

- **Where a hat sits** (`scripts/slime/slime_hat.gd`): every frame it finds four points around the head (left, right, front, back) at the height where the hat's band goes, bent exactly as the mesh is drawn (`SlimeView.surface_world()`, the vertex shader's bending done on the CPU for four points). They give the hat's *seat*: where it is, which way is up and which way it faces. The seat rises if the top of the head stretches higher (so the head never pokes through), and it can't tip far toward or away from you (you'd be looking into the hat). A hat worn at an angle rests on the low edge of its band, not its middle, so it never sinks into the head.
- **How it moves** (`scripts/hats/hat_rig.gd`): the hat rests on the seat but isn't glued to it. It lifts off when the head drops away faster than gravity (the bounce after a landing), then a spring settles it back. It tilts with a lag, driven by the head's jerks and by gravity, and rocks back. A soft hat (`soft`, set in its design) is jelly as well: two damped springs, pushed by how the head speeds up and slows down, give its top's sway and how squashed it is, at 3 and 4 Hz (the slime's body wobbles at 5). The shaders bend the whole mesh by them, the band staying put. This runs at a fixed 120 Hz, with the seat moving smoothly between frames.
- **Soft parts** (`scripts/hats/hat_part.gd`): brims, the witch's crown, pom-poms and leaves are trees of nodes. Some nodes are pinned to the hat. Like the slime's own jelly, every other node has a damped spring pulling it back to its spot on the hat, set by how fast it wobbles: its stiffness picks 2 to 5 Hz, never faster than the slime, so parts sway and flop instead of buzzing. Each node's spring pulls toward its own spot on the hat rather than off its parent, so sagging tips don't drag the rest down. The springs hold the shape up against gravity only as far as the hat feels its weight: sitting still it looks as designed, in the air (where everything falls together) a brim doesn't flip up, and on landing it flops down. A firm part (the cowboy hat's brim) doesn't wobble at all: its nodes start each step on their spots and only give way where the head pushes into them. Each node also keeps its distance from its parent, and brims are rings of spokes with links around each ring, so they move like cloth; those are solved with **position-based dynamics** (Müller et al., 2007). Each node's turn (which bends the mesh) is built on its parent's, so a curved crown doesn't twist flat however it's swung, and no joint bends more than about 45° from rest, so a whipped tip can't fold back on itself. Nodes are pushed out of the slime's body (`scripts/hats/hat_body.gd`), so a brim drapes over the head instead of sinking into it. The body's shape is fitted each frame through the middle of its sides and the top of its head as they're drawn. It's an ellipsoid over the gumdrop's dome, squashing and stretching with it, and squares off into a rounded box when the slime is a cube, so brims clear its corners. Once a hat has been still for half a second its parts stop simulating and ride along rigidly, and a jolt or quick turn of the head wakes them, so a resting hat costs next to nothing.
- **Drawing** (`shaders/hat*.gdshader*`): each hat is one mesh (`scripts/hats/hat_mesh.gd`, built from surfaces of revolution, bent into shape). Each vertex follows up to four of the rig's nodes by weight (*linear blend skinning*, done in the vertex shader from uniform arrays). A soft hat's jelly then bends it in hat space: the higher up, the further it sways, and a squash lowers it and bulges it out. The hat is drawn on the slime's 3D stage, so the two hide each other where they should. It's drawn in the same cartoon style, with a soft light/shade edge, a glint on shiny things and an inside-out outline.
- **The shop** (`scripts/app/hat_shop.gd`, `scripts/hats/hat_showcase.gd`): on the desktop it's a normal window of its own; in a browser it floats inside the page, and a tap outside it closes it. It fits the screen: as many cards to a row as fit (two to five, shrinking them a little if that fits one more), and if they're still too tall it scrolls (drag it or use the mouse wheel). A card is picked when you let go of it without dragging, so scrolling on a phone doesn't pick one. All the hats are drawn by one small 3D stage, each on its own turning, bobbing slime head, and the shop draws that picture over its cards.

The renderer is *Compatibility* (OpenGL), which is the most reliable for transparent windows and the lightest on your GPU. The frame rate is at most 60, lower while all is calm (`scripts/app/frame_pacer.gd`, see *Graphics quality* above), and the project doesn't stop your screen from sleeping.

### Files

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
| `context_menu.gd` | The right-click menu. Only emits signals (`feed_chosen`, `color_chosen`, …) |
| `hat_shop.gd` | The hat shop window: a card for each hat; signals `hat_chosen` |
| `settings.gd`, `save_store.gd` | Size/screen/on-top/theme/quality settings, and saving/loading them with the pet |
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
| `activities/` | One file per idle activity (Strategy pattern), plus `catalog.gd`, which picks one by weight |
| `gaze.gd`, `appetite.gd`, `mood.gd` | Where it looks; spotting and eating food; its mood text and face |
| `form.gd` | Which shape it's in: its own, or (for a while after a sugar cube) a cube |
| `slime_hat.gd` | The hat it's wearing: where it sits on the head, its hit area, and handing it to the view |
| `skin_painter.gd`, `overlay.gd` | Drawing the face/belly texture; the speech bubble and stats card |
| **`scripts/hats/`** | **Hats** |
| `hat_catalog.gd`, `designs/` | Every hat (one file each, extending `HatDesign` in `hat_design.gd`): name, where it sits, its parts and its mesh |
| `hat_rig.gd`, `hat_part.gd`, `hat_body.gd` | A hat's physics: sitting on the head (lift and tilt), its soft parts, and the body they stay out of |
| `hat_mesh.gd`, `hat_model.gd` | Building a hat's mesh; drawing it, bent by its rig |
| `hat_showcase.gd` | The shop's pictures: every hat on a little turning head, on one 3D stage |
| **`scripts/world/`** | **Things around the slime** |
| `pantry.gd`, `food.gd` | The snacks on screen; one snack's physics, drawing and stats |
| `toybox.gd`, `ball.gd` | The slime's ball (at most one); the ball's physics, drawing, dragging and fading away |
| `fx.gd` | Particles: hearts, droplets, crumbs, sparkles, z's, music notes, bubbles |
| `scripts/util/shapes.gd` | Small polygon helpers |
| `scripts/util/ui_palette.gd` | The UI's light and dark colours |
| `scripts/util/render_quality.gd` | The *Quality* presets: multisampling, mesh detail, frame rates |
| `scripts/util/stage_3d.gd` | A small 3D scene drawn into the 2D window, covering just the rectangle it's given |
| `scripts/util/blob_shadow.gd` | A soft shadow ellipse |
| `shaders/*.gdshader*` | Mesh bending, cartoon shading, outline, shadow; hats (skinning, shading, outline) |
| `build/` | How the release builds are made (see [Exporting](#exporting)). Godot ignores this folder |
| `web/shell.html` | The web version's page: the pretend desktop, laying out the game's canvas above the taskbar, the loading screen, and starting the game |
| `export_presets.cfg` | Export settings for Linux, Windows, macOS and the web |

### Tweaking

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

The save file lives in Godot's user folder:
- Windows: `%APPDATA%\Godot\app_userdata\Slime Buddy\`
- macOS: `~/Library/Application Support/Godot/app_userdata/Slime Buddy/`
- Linux: `~/.local/share/godot/app_userdata/Slime Buddy/`

Delete it to start over with a brand-new slime.

## Exporting

### Ready-made builds

The game is built for Linux, Windows and the web on GitHub Actions ([`.github/workflows/build.yml`](.github/workflows/build.yml)) when you push a tag like `v1.0.0` (or create a release with a new `v*` tag on GitHub). Ordinary pushes don't build it, except to cache templates (below). A tag build publishes a GitHub release, with a `SHA256SUMS.txt` and [build provenance attestations](https://docs.github.com/actions/security-for-github-actions/using-artifact-attestations) you can check with `gh attestation verify <file> --repo slopmonium/slime-pet`. It also publishes the web version to GitHub Pages. That needs two settings, once: **Settings ▸ Pages ▸ Source** set to *GitHub Actions*, and, because the deploy runs from a tag, a tag rule `v*` under **Settings ▸ Environments ▸ github-pages ▸ Deployment branches and tags** (GitHub only allows the default branch there at first, and rejects the deploy otherwise). To try a build without releasing it, start the workflow by hand: **Actions ▸ Build ▸ Run workflow**; the builds are then attached to that run as artifacts.

The export templates (below) take most of a build's time, so they're cached between runs. A tag build reuses them as long as nothing that goes into them has changed: the Godot version and commit, the build options, the build profile or the build scripts. Otherwise it compiles them again. GitHub keeps a cache made by a tag run for that tag alone, so tag runs only read the cache, and runs on `main` fill it: a push to `main` that changes one of those files builds and caches the new templates (and test-exports the game), and a scheduled run twice a week keeps the cache from expiring (GitHub drops entries that go unused for 7 days). A tag pushed before that run has finished builds its own. To force a fresh build, delete the `template-*` entries under **Actions ▸ Caches**.

| Download | Run it |
| --- | --- |
| `slime-buddy-linux-x86_64.tar.gz` | Unpack and run `slime-buddy.x86_64` |
| `slime-buddy-windows-x86_64.zip` | Unpack and run `slime-buddy.exe`. It isn't code-signed, so SmartScreen may ask first (**More info ▸ Run anyway**). Drop it in your Startup folder (`Win+R` → `shell:startup`) to have your slime there every time you log in |

Each is a single executable with the game packed inside. The Linux one is about 19 MB.

macOS builds are switched off in CI for now, because GitHub's hosted macOS runners were often unavailable and held up every build. On a Mac, export it from the editor (below), or build a template with `build/build-template.sh macos` and use the **macOS** export preset (that template build hasn't been run on a Mac yet, so it may need fixes). To turn the CI build back on, uncomment the `macos` entry in the workflow's template matrix; it then produces `slime-buddy-macos-universal.zip` (Apple silicon and Intel, ad-hoc signed but not notarized, so open it the first time with right-click ▸ **Open**).

### Exporting from the editor

`export_presets.cfg` points each platform at a custom export template in `build/templates/` (see below). To export with Godot's standard templates instead, install them (**Editor ▸ Manage Export Templates ▸ Download and Install**), then in **Project ▸ Export** clear the preset's **Custom Template ▸ Release** field and click **Export Project** (untick **Export With Debug**).

### How the builds are made small

A normal Godot export template contains the whole engine: Vulkan, physics, navigation, audio, video, XR, networking and hundreds of node types. The pet uses very little of that, so CI compiles its own templates from Godot's source with everything else left out:

- [`build/custom.py`](build/custom.py): the SCons build options. Size-optimised with link-time optimisation; only the OpenGL (Compatibility) renderer; no physics, navigation, XR, audio, gamepads or Wayland; only the GDScript, font, simple text and SVG modules. D-Bus stays on (it's how Godot reads the Linux desktop's dark mode setting); libdbus is loaded at run time, so it needs nothing extra to build.
- [`build/slime.gdbuild`](build/slime.gdbuild): a Godot [build profile](https://docs.godotengine.org/en/stable/contributing/development/compiling/optimizing_for_size.html) listing the engine classes the game never uses (about 260 class trees), so they aren't compiled in. It's generated from the project by [`build/detect_classes.gd`](build/detect_classes.gd), which works like the editor's **Project ▸ Tools ▸ Engine Compilation Configuration Editor ▸ Detect from Project** but keeps a class whenever in doubt.
- Imported textures are stored as PNG rather than WebP (`rendering/textures/lossless_compression/force_png`), so the WebP module can stay out. The SVG module stays in: the right-click menu's arrows and checkmarks are SVG icons, rendered at each monitor's scale, and it only costs about 140 KB.

The result: the Linux build is about 19 MB, where Godot's standard Linux template alone is 73 MB.

**If you change the code to use an engine class the game didn't use before** (a new node type, say), regenerate the profile and commit it; the next tag build fails until you do:

```sh
godot --headless --path . --import
godot --headless --path . --script res://build/detect_classes.gd -- build/slime.gdbuild
```

If you start using a whole feature that `custom.py` switches off (physics, sound...), turn it back on there.

### Building the templates yourself

You need Python 3.9+, Git, and your platform's compiler: GCC on Linux, Visual Studio (C++ workload) on Windows (run the script from Git Bash), Xcode on macOS, or Emscripten for the web. Then:

```sh
python -m pip install --require-hashes --only-binary :all: --no-deps -r build/requirements.txt
build/build-template.sh linuxbsd ../godot-build build/templates   # or windows, or macos
godot --headless --path . --export-release Linux dist/linux/slime-buddy.x86_64
```

For the web, install the pinned Emscripten first (on Linux), then build and export from the same shell:

```sh
source "$(build/get-emsdk.sh ../emsdk)"
build/build-template.sh web ../godot-build build/templates
godot --headless --path . --export-release Web dist/web/index.html
node build/web-smoke-test.mjs dist/web   # optional: runs it in headless Chrome
```

The web template is built without threads, so it runs on hosts like GitHub Pages that can't send the cross-origin isolation headers threads need, and its page is [`web/shell.html`](web/shell.html). Serve `dist/web` over HTTP to try it (`python3 -m http.server -d dist/web`); opening `index.html` as a file doesn't work.

The script fetches Godot's source at the exact commit pinned in [`build/versions.env`](build/versions.env) and builds it with the two files above. With so little to compile, the Linux template builds in about 4 minutes on 4 cores.

### Supply chain

The pipeline downloads as little as possible, and pins everything it does download:

- Godot's source is fetched by commit id (the one the `4.7.2-stable` tag points to), not by tag or branch name, and checked after checkout.
- The official Godot editor used for exporting is checked against the SHA-512 from the release's `SHA512-SUMS.txt`.
- Emscripten (web only) comes from `emsdk` fetched by commit id. `build/get-emsdk.sh` downloads the two archives emsdk installs, Emscripten and Node.js, itself, checks them against SHA-256 hashes in `build/versions.env`, and fails if emsdk downloads anything else. The web template is built with `javascript_eval=no`, so the game can't run JavaScript in the page.
- SCons is the only Python package, installed with `--require-hashes --only-binary :all: --no-deps` from a wheel pinned by SHA-256.
- No third-party GitHub Actions: only GitHub's own (`actions/*`), each pinned to a full commit SHA. Dependabot proposes updates after a 7-day cooldown.
- No prebuilt third-party SDKs: ANGLE, AccessKit, Vulkan/MoltenVK, D3D12 and SDL are all disabled rather than downloaded. Everything else compiled in comes from Godot's own source tree.
- Workflow tokens are read-only except in the release and Pages jobs (each with only the permissions it needs), checkouts don't keep credentials, no workflow runs on `pull_request_target`, and no untrusted text is expanded into shell commands.
- Release builds reuse templates from the CI cache, saved only by this workflow's runs on `main`, from the same pinned sources and under a hash of every file that goes into them. Tag runs never write to the cache, and with no `pull_request` workflow nothing from a pull request can.
- The Windows DPI fix is a short standard-library Python script in this repo that swaps one exact, known manifest for another of the same length, and fails if it finds anything else.

## Known limitations

- It walks along the bottom of the screen, not on top of other windows: Godot can't see where other apps' windows are without a native plugin.
- It shows up in the taskbar / Alt-Tab like any other app.
- It lives on one monitor at a time. You can carry it across, but while it's halfway across, the part over the other monitor isn't drawn (one window can only cover one monitor). It doesn't hop or get thrown across on its own: the screen edges are still walls.
- On Linux (X11) there is one UI scale for the whole desktop, as X11 has no per-monitor scaling.
