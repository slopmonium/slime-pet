# Building and releasing

## Ready-made builds

The game is built for Linux, Windows and the web on GitHub Actions ([`.github/workflows/build.yml`](../.github/workflows/build.yml)) when you push a tag like `v1.0.0` (or create a release with a new `v*` tag on GitHub). Ordinary pushes don't build it, except to cache templates (below). A tag build publishes a GitHub release, with a `SHA256SUMS.txt` and [build provenance attestations](https://docs.github.com/actions/security-for-github-actions/using-artifact-attestations) you can check with `gh attestation verify <file> --repo slopmonium/slime-pet`. It also publishes the web version to GitHub Pages. That needs two settings, once: **Settings ▸ Pages ▸ Source** set to *GitHub Actions*, and, because the deploy runs from a tag, a tag rule `v*` under **Settings ▸ Environments ▸ github-pages ▸ Deployment branches and tags** (GitHub only allows the default branch there at first, and rejects the deploy otherwise). To try a build without releasing it, start the workflow by hand: **Actions ▸ Build ▸ Run workflow**; the builds are then attached to that run as artifacts.

The export templates (below) take most of a build's time, so they're cached between runs. A tag build reuses them as long as nothing that goes into them has changed: the Godot version and commit, the build options, the build profile or the build scripts. Otherwise it compiles them again. GitHub keeps a cache made by a tag run for that tag alone, so tag runs only read the cache, and runs on `main` fill it: a push to `main` that changes one of those files builds and caches the new templates (and test-exports the game), and a scheduled run twice a week keeps the cache from expiring (GitHub drops entries that go unused for 7 days). A tag pushed before that run has finished builds its own. To force a fresh build, delete the `template-*` entries under **Actions ▸ Caches**.

| Download | Run it |
| --- | --- |
| `slime-buddy-linux-x86_64.tar.gz` | Unpack and run `slime-buddy.x86_64` |
| `slime-buddy-windows-x86_64.zip` | Unpack and run `slime-buddy.exe`. It isn't code-signed, so SmartScreen may ask first (**More info ▸ Run anyway**). Drop it in your Startup folder (`Win+R` → `shell:startup`) to have your slime there every time you log in |

Each is a single executable with the game packed inside. The Linux one is about 19 MB.

macOS builds are switched off in CI for now, because GitHub's hosted macOS runners were often unavailable and held up every build. On a Mac, export it from the editor (below), or build a template with `build/build-template.sh macos` and use the **macOS** export preset (that template build hasn't been run on a Mac yet, so it may need fixes). To turn the CI build back on, uncomment the `macos` entry in the workflow's template matrix; it then produces `slime-buddy-macos-universal.zip` (Apple silicon and Intel, ad-hoc signed but not notarized, so open it the first time with right-click ▸ **Open**).

## Exporting from the editor

`export_presets.cfg` points each platform at a custom export template in `build/templates/` (see below). To export with Godot's standard templates instead, install them (**Editor ▸ Manage Export Templates ▸ Download and Install**), then in **Project ▸ Export** clear the preset's **Custom Template ▸ Release** field and click **Export Project** (untick **Export With Debug**).

## Tests

`tests/` has a test for each part of having several slimes: the roster and saving it (`roster`), names (`names`), switching slimes (`swap`, and `swap_games`: switching in the middle of every game), the Slimes page (`slimes_page`), two slimes out at once (`two_slimes`), visits (`visits`), playing together (`play_together`), and the click-through polygon covering everything drawn (`click_regions`). `ball_corner` checks that the ball doesn't get stuck under the slime in a corner. `flick` checks that a flick on a touchscreen throws things the way you flicked. Each runs the game headless, prints `ok` and `FAIL` lines and `FAILS=<count>`, starts from a fresh save and puts yours back after. Run them all, or some by name, with the Godot editor:

```
GODOT=/path/to/godot tests/run.sh [name ...]
```

They seed the random numbers (with 1, or `TEST_SEED`), so a run is the same every time; to try other seeds, `TEST_SEED=7 tests/run.sh play_together`. `tests/.gdignore` keeps them out of exports and out of the build profile's class detection. They run on every push and pull request ([`.github/workflows/tests.yml`](../.github/workflows/tests.yml)).

## How the builds are made small

A normal Godot export template contains the whole engine: Vulkan, physics, navigation, audio, video, XR, networking and hundreds of node types. The pet uses very little of that, so CI compiles its own templates from Godot's source with everything else left out:

- [`build/custom.py`](../build/custom.py): the SCons build options. Size-optimized with link-time optimization; only the OpenGL (Compatibility) renderer; no physics, navigation, XR, gamepads or Wayland; only the GDScript, font, simple text and SVG modules. D-Bus stays on (it's how Godot reads the Linux desktop's dark mode setting); libdbus is loaded at run time, so it needs nothing extra to build. So do the Linux sound drivers (PulseAudio and ALSA, for the xylophone): they're loaded at run time too, and no audio file formats are compiled in, since the notes are made in code.
- [`build/slime.gdbuild`](../build/slime.gdbuild): a Godot [build profile](https://docs.godotengine.org/en/stable/contributing/development/compiling/optimizing_for_size.html) listing the engine classes the game never uses (about 260 class trees), so they aren't compiled in. It's generated from the project by [`build/detect_classes.gd`](../build/detect_classes.gd), which works like the editor's **Project ▸ Tools ▸ Engine Compilation Configuration Editor ▸ Detect from Project** but keeps a class whenever in doubt.
- Imported textures are stored as PNG rather than WebP (`rendering/textures/lossless_compression/force_png`), so the WebP module can stay out. The SVG module stays in: the menu's icons are SVGs, rendered at each monitor's scale, and it only costs about 140 KB. So does Brotli, which reads the WOFF2 fonts (Godot's own and the UI's Nunito).

The result: the Linux build is about 19 MB, where Godot's standard Linux template alone is 73 MB.

**If you change the code to use an engine class the game didn't use before** (a new node type, say), regenerate the profile and commit it; the next tag build fails until you do:

```sh
godot --headless --path . --import
godot --headless --path . --script res://build/detect_classes.gd -- build/slime.gdbuild
```

If you start using a whole feature that `custom.py` switches off (physics, sound...), turn it back on there.

## Building the templates yourself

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

The web template is built without threads, so it runs on hosts like GitHub Pages that can't send the cross-origin isolation headers threads need, and its page is [`web/shell.html`](../web/shell.html). Serve `dist/web` over HTTP to try it (`python3 -m http.server -d dist/web`); opening `index.html` as a file doesn't work.

The script fetches Godot's source at the exact commit pinned in [`build/versions.env`](../build/versions.env) and builds it with the two files above. With so little to compile, the Linux template builds in about 4 minutes on 4 cores.

## Supply chain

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

## Doing the same for another project

[Godot CI playbook](godot-ci-playbook.md) is a generic version of everything above, with what was learned along the way, written so that an agent can set up the same pipeline for any Godot 4 project.
