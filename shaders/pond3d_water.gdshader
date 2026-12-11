shader_type spatial;
// The 3D pond's water (world/pond_model.gd): a flat disk whose UV is the
// water's own ellipse (0 in the middle, 1 at the shore). Deep in the middle,
// paler at the shore, sky reflected more the flatter you look across it,
// small waves whose slopes catch the sun as glints, ripple rings, two fish
// shadows circling underneath and a shimmer along the shore.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float t = 0.0;
uniform vec2 radii = vec2(2.0, 0.9); // The water's half width and depth (model units).
uniform vec4 ripples[8]; // xy: middle (UV), z: age (seconds), w: size (0: none).
uniform float fish = 1.0; // How plain the fish shadows are (they dart off in a bite).
uniform vec3 deep : source_color = vec3(0.10, 0.32, 0.58);
uniform vec3 shallow : source_color = vec3(0.33, 0.66, 0.86);
uniform vec3 sky : source_color = vec3(0.78, 0.90, 1.0);

varying vec3 local;

float wave(vec2 p) {
	// Waves from five uneven directions, over a surface warped a little, so
	// they never line up into a grid.
	p += 0.2 * vec2(sin(p.y * 2.3 + t * 0.4), sin(p.x * 1.9 - t * 0.35));
	float h = sin(dot(p, vec2(0.95, 0.31)) * 3.4 + t * 1.2) * 0.45;
	h += sin(dot(p, vec2(-0.42, 0.91)) * 4.6 - t * 1.0) * 0.32;
	h += sin(dot(p, vec2(0.66, -0.75)) * 7.3 + t * 1.7) * 0.18;
	h += sin(dot(p, vec2(-0.88, -0.47)) * 11.1 + t * 2.2) * 0.1;
	h += sin(dot(p, vec2(0.17, 0.98)) * 16.7 - t * 2.8) * 0.06;
	return h;
}

float fish_at(vec2 uv, float phase, float speed, vec2 r) {
	float a = t * speed + phase;
	vec2 c = vec2(cos(a) * r.x, sin(a) * r.y);
	vec2 dir = normalize(vec2(-sin(a) * r.x, cos(a) * r.y) * sign(speed));
	vec2 q = (uv - c) * radii; // In model units, so fish aren't squashed.
	vec2 l = vec2(dot(q, dir), dot(q, vec2(-dir.y, dir.x)));
	l.y -= sin(t * 9.0 + phase) * 0.012 * smoothstep(0.0, -0.08, l.x);
	float body = length(l / vec2(0.13, 0.04));
	float tail = length((l - vec2(-0.15, 0.0)) / vec2(0.035, 0.05));
	return 1.0 - smoothstep(0.75, 1.15, min(body, tail));
}

void vertex() { local = VERTEX; }

void fragment() {
	vec2 p = local.xz;
	float r = length(UV);
	float e = 0.01;
	vec2 g = vec2(wave(p + vec2(e, 0.0)) - wave(p - vec2(e, 0.0)), wave(p + vec2(0.0, e)) - wave(p - vec2(0.0, e))) / (2.0 * e);
	float rings = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 rp = ripples[i];
		if (rp.w <= 0.0) {
			continue;
		}
		vec2 rd = p - rp.xy * radii;
		float band = length(rd) - rp.z * 0.5 * rp.w;
		float ring = exp(-band * band * 300.0) * exp(-rp.z * 2.0) * rp.w;
		g += normalize(rd + 1e-4) * ring * cos(band * 60.0) * 8.0;
		rings += ring * smoothstep(0.0, 0.5, cos(band * 60.0));
	}
	// The surface's normal, turned the way the pond is (into view space).
	vec3 n = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(-g.x * 0.02, 1.0, -g.y * 0.02, 0.0))).xyz);
	float fres = pow(1.0 - max(n.z, 0.0), 4.0);
	vec3 col = mix(deep, shallow, smoothstep(0.45, 1.0, r));
	float f = max(fish_at(UV, 0.0, 0.35 / fish, vec2(0.45, 0.5)), fish_at(UV, 2.6, -0.27, vec2(0.62, 0.35)));
	col = mix(col, col * 0.55, f * 0.75);
	col = mix(col, sky, clamp(fres * 1.4 + 0.08, 0.0, 0.75));
	// The sun, behind the pond, so its glints come off the waves toward you.
	vec3 L = normalize(vec3(0.15, 0.75, -0.65));
	float spec = pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 900.0);
	col = mix(col, vec3(1.0), smoothstep(0.5, 0.6, spec) * 0.9);
	col = mix(col, vec3(1.0), min(rings, 1.0) * 0.6);
	col = mix(col, vec3(0.88, 0.96, 1.0), smoothstep(0.9, 0.985, r) * (0.45 + 0.25 * sin(t * 2.0 + atan(UV.y, UV.x) * 7.0)));
	ALBEDO = col;
}
