shader_type spatial;
// A hat, drawn to sit with the slime's cartoon look: flat colours, lit from
// the top left with a soft edge between light and shade, and a crisp glint
// on shiny things. Each vertex carries its colour (sRGB) and how shiny it is
// (in the colour's alpha), so one mesh holds the whole hat.
render_mode unshaded, cull_back, depth_draw_opaque, skip_vertex_transform, shadows_disabled, fog_disabled;

#include "res://shaders/hat_skin.gdshaderinc"

void vertex() {
	vec3 wp;
	vec3 wn;
	skin(VERTEX, NORMAL, CUSTOM0, CUSTOM1, wp, wn);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * wn);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 col = tinted(COLOR.rgb);
	vec3 to_light = normalize(vec3(-0.35, 0.65, 0.68));
	float c = dot(n, to_light);
	// Shade on the far side, a soft step into the lit side, a lighter patch
	// facing the light.
	float lit = smoothstep(-0.12, 0.12, c);
	vec3 base = mix(col * vec3(0.66, 0.68, 0.78), col, lit);
	base = mix(base, col + (1.0 - col) * 0.22, smoothstep(0.62, 0.8, c));
	// A glint, where the light would bounce straight at you.
	float g = dot(n, normalize(to_light + vec3(0.0, 0.0, 1.0)));
	float aa = max(fwidth(g), 1e-3);
	base = mix(base, vec3(1.0), smoothstep(0.975 - aa, 0.975 + aa, g) * COLOR.a * 0.9);
	ALBEDO = clamp(base, 0.0, 1.0);
}
