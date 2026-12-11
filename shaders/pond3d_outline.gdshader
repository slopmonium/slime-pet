shader_type spatial;
// The 3D pond's dark outlines: the mesh pushed out along its normals and
// drawn inside-out, so only a rim shows (like the slime's and the hats').
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

uniform float width = 0.03; // In the model's own units.
uniform vec4 ink : source_color = vec4(0.25, 0.2, 0.3, 1.0);

void vertex() { VERTEX += NORMAL * width; }
void fragment() { ALBEDO = ink.rgb; }
