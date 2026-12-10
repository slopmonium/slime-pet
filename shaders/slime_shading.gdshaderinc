// The jelly's cartoon shading, shared by the slime's body and its arm (both
// unshaded; colours are sRGB). `n` is the view-space normal; `vertical` is
// 0 at the top of the body and 1 at its bottom.

// Light patch up and to the left, fading to the edge colour toward the
// outline (like the 2D triangle fan), darker toward the bottom, with a soft
// glow just inside the lower edge.
vec3 jelly_base(vec3 n, vec3 col, float vertical) {
	vec3 edge = mix(col, col * 0.86, vertical * vertical);
	vec3 light = col + (1.0 - col) * 0.38;
	float c = max(dot(n, normalize(vec3(-0.18, 0.42, 1.0))), 0.0);
	float s = sqrt(1.0 - c * c);
	vec3 base = mix(light, edge, smoothstep(0.0, 1.0, s));
	float facing = n.z;
	float band = smoothstep(0.18, 0.32, facing) * (1.0 - smoothstep(0.42, 0.6, facing));
	float below = smoothstep(-0.15, -0.55, n.y);
	return mix(base, col + (1.0 - col) * 0.55, 0.35 * band * below);
}

float ellipse_mask(vec2 o, float angle, vec2 radii) {
	vec2 ax = vec2(cos(angle), sin(angle));
	vec2 q = vec2(dot(o, ax), dot(o, vec2(-ax.y, ax.x))) / radii;
	float d = length(q);
	float aa = max(fwidth(d), 1e-4);
	return 1.0 - smoothstep(1.0 - aa, 1.0 + aa, d);
}

// Glossy highlights, fixed to the light: a crisp ellipse and a little dot.
// How much white to mix in (0..1).
float jelly_gloss(vec3 n) {
	vec3 h1 = normalize(vec3(-0.52, 0.6, 0.6));
	vec3 h2 = normalize(vec3(-0.8, 0.22, 0.56));
	float hl = ellipse_mask(n.xy - h1.xy, 0.55, vec2(0.19, 0.095)) * step(0.0, n.z) * 0.8;
	float dot2 = ellipse_mask(n.xy - h2.xy, 0.0, vec2(0.06, 0.06)) * step(0.0, n.z) * 0.7;
	return max(hl, dot2);
}
