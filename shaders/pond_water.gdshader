shader_type canvas_item;
// The fishing pond's water (pond.gd): an ellipse of water filling the quad
// it's drawn on, seen from just above. Its plane is the unit circle
// (UV * 2 - 1); `size_px` is how big that circle is on screen (half its
// width and height), so lines and fish stay a sensible number of pixels
// thick however flat the ellipse is.
//
// Deeper and darker in the middle, lighter at the shallow edge, the far side
// mirroring the sky. Small waves roll across it and catch the light in
// cartoon glints. Ripples spread from where things touch the water (the
// float, a fish going back, your clicks), and a couple of fish shadows
// circle slowly underneath.

uniform float t = 0.0;  // Seconds (the pond's age).
uniform vec2 size_px = vec2(100.0, 22.0);
// Each: xy its middle (in the plane), z its age (seconds), w its size (0: none).
uniform vec4 ripples[8];
uniform float fish = 1.0;  // How clearly the fish show (0-1).
uniform vec4 deep : source_color = vec4(0.13, 0.34, 0.66, 1.0);
uniform vec4 shallow : source_color = vec4(0.36, 0.71, 0.9, 1.0);
uniform vec4 sky : source_color = vec4(0.86, 0.95, 1.0, 1.0);

// The slope of one rolling wave at `p`.
vec2 wave(vec2 p, vec2 dir, float freq, float speed, float amp) {
	return dir * freq * amp * cos(dot(p, dir) * freq + t * speed);
}

// How much of a fish shadow is at `p`: it swims round an oval path.
float fish_at(vec2 p, float phase, float rad, float speed) {
	float a = t * speed + phase;
	vec2 c = vec2(cos(a), sin(a) * 0.75) * rad;
	vec2 dir = vec2(-sin(a), cos(a) * 0.75) * sign(speed);
	vec2 q = (p - c) * size_px;  // Pixels from its middle.
	vec2 f = normalize(dir * size_px);  // Its heading, on screen.
	vec2 l = vec2(dot(q, f), dot(q, vec2(-f.y, f.x)));
	l.y += sin(l.x * 0.5 - t * 10.0) * 0.8;  // Swishing.
	float body = length(l / vec2(7.0, 2.6));
	float tail = length((l + vec2(8.0, 0.0)) / vec2(2.2, 2.6));
	return (1.0 - smoothstep(0.75, 1.0, min(body, tail))) * (1.0 - smoothstep(0.7, 0.9, length(c)));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = max(fwidth(r), 1e-3);
	float mask = 1.0 - smoothstep(1.0 - aa * 1.5, 1.0, r);

	// Rolling waves: their slopes catch the light.
	vec2 g = wave(p, normalize(vec2(1.0, 0.3)), 9.0, 1.4, 0.010)
		+ wave(p, normalize(vec2(-0.6, 1.0)), 13.0, -1.9, 0.006)
		+ wave(p, normalize(vec2(0.2, -1.0)), 21.0, 2.7, 0.003);

	// Ripple rings, about a pixel and a half wide whichever way they run.
	float rings = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 rp = ripples[i];
		if (rp.w <= 0.0) {
			continue;
		}
		vec2 d = p - rp.xy;
		float dist = max(length(d), 1e-4);
		vec2 dir = d / dist;
		float rad = (0.05 + rp.z * 0.3) * rp.w;
		float band = (dist - rad) * length(dir * size_px);  // Pixels.
		float fade = clamp(1.0 - rp.z / 1.4, 0.0, 1.0);
		float env = exp(-band * band / 2.6) * fade;
		rings += env * min(rp.w, 1.0);
		float wake = exp(-band * band / 30.0) * fade * rp.w;  // The swell around it.
		g += dir * wake * sin(band * 0.9) * 0.08;
	}

	// Deeper in the middle; the far side mirrors the sky.
	float depth = 1.0 - r * r;
	vec3 col = mix(shallow.rgb, deep.rgb, smoothstep(0.05, 0.85, depth));
	float far = smoothstep(0.25, -0.95, p.y);
	col = mix(col, sky.rgb, far * 0.32);

	// Fish shadows, under the waves.
	float f = max(fish_at(p, 0.0, 0.5, 0.35), fish_at(p, 2.6, 0.32, -0.5));
	col = mix(col, deep.rgb * 0.55, f * 0.45 * fish);

	// Light from the upper left on the waves: a little shading, then glints.
	float lit = dot(g, normalize(vec2(-0.75, -0.65)));
	col *= 1.0 + clamp(lit * 1.2, -0.12, 0.12);
	float glint = smoothstep(0.15, 0.17, lit) * (0.45 + 0.55 * far);
	col = mix(col, vec3(1.0), glint * 0.8);

	// The shallow rim near you, and the far bank's shadow on the water.
	float edge = smoothstep(0.8, 0.97, r + 0.025 * sin(atan(p.y, p.x) * 11.0 + t * 1.2));
	col = mix(col, shallow.rgb * 1.15 + 0.05, edge * 0.45 * smoothstep(-0.3, 0.6, p.y));
	col *= 1.0 - 0.22 * smoothstep(0.72, 1.0, r) * smoothstep(0.0, -0.8, p.y);

	col = mix(col, vec3(1.0), clamp(rings, 0.0, 1.0) * 0.6);
	COLOR = vec4(col, COLOR.a * mask);
}
