shader_type spatial;
// The slime's jelly body, drawn to look like the 2D cartoon: flat colours with
// a soft light patch, a darker bottom, a glowing rim, glossy highlights, and
// two "skins" painted on the front: the belly contents under the highlights
// and the face over them. Colours are sRGB, mixed the same way
// the 2D drawing code mixed them. (The Compatibility renderer passes an
// unshaded material's colour straight to the screen, so no conversion.)
render_mode unshaded, cull_back, depth_draw_opaque, skip_vertex_transform, shadows_disabled, fog_disabled;

#include "res://shaders/slime_deform.gdshaderinc"

uniform vec3 color = vec3(0.37, 0.84, 0.63); // sRGB.
uniform sampler2D belly : hint_default_transparent, filter_linear, repeat_disable; // Seen through the jelly.
uniform sampler2D face : hint_default_transparent, filter_linear, repeat_disable; // Drawn on top of the gloss.
uniform vec4 skin_rect = vec4(-56.0, -32.0, 112.0, 76.0); // Rest units: x, y (bottom), width, height.
uniform vec2 rest_span = vec2(41.0, -27.0); // Rest-shape top and bottom heights.
uniform float shine = 1.0;
uniform float cube_pixels = 8.0; // As a cube: "pixels" across each face.

varying float vertical;

void vertex() {
	rest_pos = VERTEX;
	rest_normal = NORMAL;
	vec3 wp;
	vec3 wn;
	vec3 cp;
	deform(VERTEX, NORMAL, wp, wn, cp);
	cube_pos = cp;
	wp = keep_in_bounds(wp, 0.0);
	vertical = clamp((rest_span.x - rest_pos.y) / (rest_span.x - rest_span.y), 0.0, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * wn);
}

float ellipse_mask(vec2 o, float angle, vec2 radii) {
	vec2 ax = vec2(cos(angle), sin(angle));
	vec2 q = vec2(dot(o, ax), dot(o, vec2(-ax.y, ax.x))) / radii;
	float d = length(q);
	float aa = max(fwidth(d), 1e-4);
	return 1.0 - smoothstep(1.0 - aa, 1.0 + aa, d);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 col = color;

	// Light patch up and to the left, fading to the edge colour toward the
	// outline (like the 2D triangle fan), darker toward the bottom.
	vec3 edge = mix(col, col * 0.86, vertical * vertical);
	vec3 light = col + (1.0 - col) * 0.38;
	float c = max(dot(n, normalize(vec3(-0.18, 0.42, 1.0))), 0.0);
	float s = sqrt(1.0 - c * c);
	vec3 base = mix(light, edge, smoothstep(0.0, 1.0, s));

	// Soft glow just inside the lower edge.
	float facing = n.z;
	float band = smoothstep(0.18, 0.32, facing) * (1.0 - smoothstep(0.42, 0.6, facing));
	float below = smoothstep(-0.15, -0.55, n.y);
	base = mix(base, col + (1.0 - col) * 0.55, 0.35 * band * below);

	// As a cube: flat faces lit from above and in front, each made of little
	// squares of slightly different shades (blocky, like pixel art), with a
	// darker ring round the edge and a square glint on the front.
	if (cube > 0.0) {
		vec3 f = cube_face(cube_pos);
		vec2 on_face = f.x != 0.0 ? cube_pos.zy : (f.y != 0.0 ? cube_pos.xz : cube_pos.xy);
		vec3 fn = normalize(mat3(VIEW_MATRIX) * (body_basis * (cube_basis * f)));
		float lit = clamp(dot(fn, normalize(vec3(-0.3, 0.8, 0.55))) * 0.5 + 0.5, 0.0, 1.0);
		vec3 cc = col * mix(0.7, 1.12, lit);
		float size = 2.0 * cube_half / cube_pixels;
		vec2 cell = floor(on_face / size);
		float grain = fract(sin(dot(cell + vec2(f.x * 17.0 + f.y * 5.0, f.z * 11.0), vec2(12.9898, 78.233))) * 43758.5453);
		cc *= 0.95 + 0.1 * grain;
		vec2 e = abs(on_face) / cube_half;
		cc *= max(e.x, e.y) > 1.0 - 2.0 / cube_pixels ? 0.88 : 1.0;
		if (f.z > 0.5 && (cell == vec2(-3.0, 2.0) || cell == vec2(-2.0, 2.0) || cell == vec2(-3.0, 1.0))) {
			cc = mix(cc, vec3(1.0), 0.7);
		}
		base = mix(base, min(cc, vec3(1.0)), cube);
	}

	// Belly contents, painted on the front.
	vec2 uv = (rest_pos.xy - skin_rect.xy) / skin_rect.zw;
	uv.y = 1.0 - uv.y;
	float front = smoothstep(0.05, 0.3, rest_normal.z);
	vec4 sk = texture(belly, uv) * front;
	base = base * (1.0 - sk.a) + sk.rgb;

	// Glossy highlights: a crisp ellipse and a little dot, fixed to the light.
	vec3 h1 = normalize(vec3(-0.52, 0.6, 0.6));
	vec3 h2 = normalize(vec3(-0.8, 0.22, 0.56));
	float hl = ellipse_mask(n.xy - h1.xy, 0.55, vec2(0.19, 0.095)) * step(0.0, n.z) * 0.8;
	float dot2 = ellipse_mask(n.xy - h2.xy, 0.0, vec2(0.06, 0.06)) * step(0.0, n.z) * 0.7;
	base = mix(base, vec3(1.0), max(hl, dot2) * shine * (1.0 - cube));

	// The face goes on last, so the highlights never cover it.
	sk = texture(face, uv) * front;
	base = base * (1.0 - sk.a) + sk.rgb;

	ALBEDO = clamp(base, 0.0, 1.0);
}
