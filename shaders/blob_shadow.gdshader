shader_type spatial;
// The soft shadow under the slime (a flat ellipse behind it).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float strength = 0.16;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float aa = max(fwidth(r), 1e-3);
	ALBEDO = vec3(0.0);
	ALPHA = strength * (1.0 - smoothstep(1.0 - aa * 1.5, 1.0, r));
}
