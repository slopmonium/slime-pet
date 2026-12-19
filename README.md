# Slime Buddy 🟢

![Slime Buddy preview](preview.gif)

A small 3D jelly slime that lives on your desktop. It hops along the top of your taskbar while you work: it squishes when it lands, splats against screen edges, dangles when you pick it up and jiggles when you pet it. Feed it, dress it up in hats, play with it, or leave it to its own devices. It'll dance, blow bubbles, melt into a puddle, fly a kite, put on a magic show, doodle in chalk, go fishing, bounce on a trampoline or pelt your cursor with snowballs.

Clicks anywhere except the slime go straight through to the windows behind it, so it never gets in your way.

**▶ Try it in your browser:** https://slopmonium.github.io/slime-pet/ (works on phones too)

## Features

- **A real soft body.** It's a shape-matching jelly simulation, not an animation, so every landing, wobble and splat is different.
- **Snacks.** Apples, cookies, candy, rainbow berries that change its color, sugar cubes that turn it into a jelly cube for a while, and kitty fruit that gives it cat ears, fur, whiskers and a cat mouth.
- **Hats.** Nine 3D hats that stay snug on its head through every squash and hop. Witch brims flap, sprout leaves droop, pom-poms bounce. It knits its own scarves, too, each one new, and wears them with any hat.
- **Toys to share.** A ball, a stick to fetch, paper planes, building blocks, a rain cloud, a kite, buried treasure, tiny slimelings (toss two together, or one at the slime, and they squish into one for a moment), snowballs, butterflies, a magician's top hat, a balloon to keep in the air, a stick of chalk, a soccer goal, bowling pins, a trampoline, a fishing pond, a heap of autumn leaves, a seesaw, a xylophone that really plays, knitting needles and enough snow for a snowman. Now and then a little bird drops by, too. Grab any of them and join in, or start a game from the *Play* menu. The desktop stays tidy: toys fade away when nobody plays with them.
- **A life of its own.** Thirty-three activities, picked by mood and energy. It remembers which games you join in with and picks those more often, and gets better at the games it plays a lot. It calms down when you're busy and perks up when you come back.
- **Several slimes.** Adopt more (up to 100), name them, and bring out whichever you like; each keeps its own stats, looks, skills and slimelings. Invite one over to visit: they say hi, bump, squish-hug, stroll together and pass the ball.
- **Looks after itself.** Hunger, happiness and energy are saved between runs, and it never starves while the app is closed.
- **Desktop citizen.** Multi-monitor, high-DPI, dark mode aware, with a *Quality* setting that keeps the GPU idle while it naps.

## Getting started

**Download** a ready-made build for Linux or Windows from the [Releases](https://github.com/slopmonium/slime-pet/releases) page, unpack it and run it.

**Or run from source** with [Godot 4.7](https://godotengine.org/download) (the standard build; 4.4 or newer should work):

1. Open Godot, click **Import** and choose this folder's `project.godot`.
2. Press **F5**.

> If the slime appears inside the editor instead of on your desktop, open the **Game** tab, click **Game Window Options** (top-right) and untick **Embed Game on Next Play**.

## Playing

| Do this | What happens |
| --- | --- |
| **Rub** the cursor over it | Petting: ripples, hearts and a happy blush |
| **Click** it | A poke. It giggles, or wakes up |
| **Drag** it | Pick it up by the scruff and fling it about (gently, or it gets dizzy) |
| **Drag** a toy | Throw it about; the slime comes to play |
| **Right-click** it | Its menu, a thought bubble over its head: feed, play, clean up (puts the toys away), nap, colors and hats, and settings |

On a touchscreen, touch and hold to open the menu. The [player's guide](docs/guide.md) covers everything else: snacks, hats, toys and games, care and the web version.

## Platforms

| Platform | Status |
| --- | --- |
| Windows 10/11 | Supported |
| macOS | Supported (build from the editor for now) |
| Linux (X11) | Supported; needs a compositor for transparency |
| Linux (Wayland) | Runs through XWayland |
| Web | Any modern browser with WebGL 2, on a pretend desktop |

Any GPU with OpenGL 3.3 or OpenGL ES 3.0 will do. Everything is made in code and shaders, so there are no image or model assets.

## Documentation

- [Player's guide](docs/guide.md): every interaction, snack, hat, toy and activity, plus monitors, quality settings, the web version and known limitations.
- [How it works](docs/architecture.md): the click-through window, the soft body, hat and toy physics, and a map of the code.
- [Tweaking](docs/tweaking.md): the knobs for hunger, jiggliness, activities, hats, toys and more.
- [Building and releasing](docs/building.md): CI releases, the slimmed-down export templates, supply-chain hardening and the tests.

## License

[MIT](LICENSE). The UI font, [Nunito](https://github.com/googlefonts/nunito) by The Nunito Project Authors, is under the [SIL Open Font License 1.1](assets/fonts/OFL.txt).
