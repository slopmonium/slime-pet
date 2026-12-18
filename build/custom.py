# SCons profile for Slime Buddy's export templates (Godot 4.7.2).
#
# Pass it to Godot's build with `profile=<path to this file>`; it is read as
# Python by SCons. Options that don't apply to the platform being built (the
# Linux-only ones below on Windows, say) are ignored.
#
# Everything here aims at the smallest binary that still runs the pet. If you
# start using an engine feature that is switched off here, turn it back on
# (and regenerate slime.gdbuild, see the README).

target = "template_release"
production = "yes"  # Static C++ runtime, no debug symbols.
optimize = "size_extra"  # -Os / /O1, and no forced inlining.
# Link-time optimisation (lto=full) is set by build-template.sh on the command
# line: production=yes ignores an lto value set here.
deprecated = "no"  # No compatibility shims for removed APIs.

# Rendering: only the Compatibility renderer (OpenGL 3.3 / ES 3.0).
# build-template.sh also passes d3d12=no and metal=no on the command line,
# because the Windows and macOS defaults for those override this file.
opengl3 = "yes"
vulkan = "no"
angle = "no"  # ANGLE needs prebuilt third-party libraries; native GL is used.

# Engine features the pet doesn't use.
disable_physics_2d = "yes"  # The soft body is simulated in GDScript.
disable_physics_3d = "yes"
disable_navigation_2d = "yes"
disable_navigation_3d = "yes"
disable_xr = "yes"
minizip = "no"  # ZIP packs; the game's data is embedded in the executable.
accesskit = "no"  # Screen reader bridge; needs a prebuilt third-party SDK.
sdl = "no"  # Gamepads.
# Kept: brotli (the default UI font is WOFF2) and threads.
# Kept: advanced GUI. The right-click menu is a PopupMenu, which lives there;
# the unused classes in that group are removed by slime.gdbuild instead.

# Modules: only what the game needs at runtime.
modules_enabled_by_default = "no"
module_gdscript_enabled = "yes"
module_text_server_fb_enabled = "yes"  # Simple text layout, no HarfBuzz/ICU.
module_freetype_enabled = "yes"  # Font rasterising for the text server.
module_svg_enabled = "yes"  # The default theme's icons (menu arrows, checkboxes) are SVGs; ~140 KB.

# Linux: X11 only. The project forces the X11 display server (XWayland on
# Wayland desktops), since Wayland does not let a window place itself.
x11 = "yes"
wayland = "no"
libdecor = "no"
# D-Bus: how Godot reads the desktop's light/dark setting (the XDG desktop
# portal). libdbus is loaded at run time if present; nothing extra is needed
# to build.
dbus = "yes"
speechd = "no"
fontconfig = "no"
udev = "no"
# Audio (the xylophone): PulseAudio (which PipeWire desktops also speak) and
# ALSA. Both libraries are loaded at run time, so nothing extra is needed to
# build, and a system without them just stays silent. Windows (WASAPI),
# macOS (Core Audio) and the web always have their audio driver.
alsa = "yes"
pulseaudio = "yes"

# Windows: no WinRT (it's only used for text-to-speech).
winrt = "no"

# Web: JavaScriptBridge's callbacks, so the game hears the page being
# hidden or closed and saves then (main.gd). Godot only builds them together
# with JavaScriptBridge.eval(), which the game never calls. About 5 KB more
# to download (gzip), 14 KB unpacked.
javascript_eval = "yes"
