// Bends the slime's rest-shape mesh to follow its soft body.
//
// The soft body is 72 particles on the surface. Each frame slime_view.gd
// uploads every particle's offset from its rest spot (`disp`, rest units,
// body rotation removed). A vertex moves by a smooth blend of the offsets of
// the particles near it (normalized Gaussian weights), and its normal is
// bent by the same blend's derivative, so lighting follows the squish.
//
// Positions are worked out here in world space (1 unit = 1 screen pixel,
// y up), so the mesh instance itself keeps an identity transform.
//
// The mesh can also turn into a cube (`cube`, 0..1, after a sugar cube): each
// vertex goes straight out from the centre onto the cube's surface, the same
// way slime_shape.gd's to_cube() moves the particles. The cube's edges are
// rounded off a little (a superellipsoid, |x|^k + |y|^k + |z|^k = 1), so its
// outline stays smooth where the mesh's triangles cross an edge, and normals
// turn smoothly round the edges too.
//
// Or it can be a slimeling merged with others (`lobes`): a few gumdrops
// melted together side by side, like slime_shape.gd's to_lobes().

const int PARTICLES = 72;

uniform vec3 rest_pts[72];
uniform vec3 disp[72];
uniform mat3 body_basis = mat3(1.0); // Rotation * size (rest units -> pixels).
uniform vec3 body_origin = vec3(0.0); // Centre of mass, world space.
uniform float sigma = 20.0; // Blend radius, rest units.
uniform vec4 bounds = vec4(-100000.0, 100000.0, -100000.0, 100000.0); // Left, right, floor, ceiling.
uniform vec4 press = vec4(0.0); // What's pressing on it (another slime): the way out (x, y), how far that way it can be, and how round its edges come out (pixels).
uniform float cube = 0.0; // How far it has turned into the cube.
uniform mat3 cube_basis = mat3(1.0); // How the cube is turned.
uniform float cube_half = 37.0; // Half its side, rest units.
uniform float cube_round = 10.0; // The k above: higher = sharper edges.
uniform vec3 cube_offset = vec3(0.0); // Re-centres it (slime_shape.gd cube_offset()).
uniform vec3 lobes = vec3(0.0); // How many lobes (under 2: none), how far apart, its feet below its centre.
uniform vec3 lobe_offset = vec3(0.0); // Re-centres them (slime_shape.gd lobe_offset()).
uniform vec2 lobe_size = vec2(50.0, 68.0); // A lobe's half width and height, rest units.

varying vec3 rest_pos;
varying vec3 rest_normal;
varying vec3 cube_pos; // Where the vertex is on the cube before it's turned (-cube_half..cube_half).

// The normal of the (unturned) cube's face that point `c` is on.
vec3 cube_face(vec3 c) {
	vec3 a = abs(c);
	if (a.x >= a.y && a.x >= a.z) {
		return vec3(sign(c.x), 0.0, 0.0);
	}
	if (a.y >= a.z) {
		return vec3(0.0, sign(c.y), 0.0);
	}
	return vec3(0.0, 0.0, sign(c.z));
}

// How tall `n` lobes `s` lobe widths apart, melted together, are at x
// (slime_shape.gd melted()).
float melted(float x, float n, float s) {
	float hw = lobe_size.x;
	float h = lobe_size.y;
	float top = 0.0;
	for (int i = 0; i < 3; i++) {
		if (float(i) >= n) {
			break;
		}
		float u = abs(x - (float(i) - (n - 1.0) * 0.5) * 2.0 * s * hw) / hw;
		float f = u < 1.0 ? h * pow(1.0 - pow(u, 2.5), 0.6) : 0.0;
		if (top > 0.0 && f > 0.0) {
			float kk = 0.3 * h * smoothstep(0.0, 0.15 * h, min(top, f));
			float hh = max(kk - abs(top - f), 0.0) / max(kk, 0.001);
			top = max(top, f) + hh * hh * kk * 0.25;
		} else {
			top = max(top, f);
		}
	}
	return top;
}

// Where rest point p goes as the lobes (slime_shape.gd to_lobes()).
vec3 to_lobes(vec3 p) {
	float wide = 1.0 + (lobes.x - 1.0) * lobes.y;
	float x = p.x * wide;
	float e = 0.12 * lobe_size.y;
	float k = (melted(x, lobes.x, lobes.y) + e) / (melted(p.x, 1.0, 0.0) + e);
	return vec3(x, (p.y + lobes.z) * k - lobes.z, p.z * sqrt(k)) + lobe_offset;
}

// `cp` is where p is on the cube before it's turned (for the cube_pos varying).
void deform(vec3 p, vec3 n, out vec3 wp, out vec3 wn, out vec3 cp) {
	float k = 1.0 / (sigma * sigma);
	float w_sum = 0.0;
	vec3 d_sum = vec3(0.0);
	vec3 g_sum = vec3(0.0);
	mat3 dg_sum = mat3(0.0);
	for (int i = 0; i < PARTICLES; i++) {
		vec3 r = p - rest_pts[i];
		float w = exp(-dot(r, r) * k);
		vec3 g = r * (-2.0 * k); // d(w)/dp = w * g
		w_sum += w;
		d_sum += disp[i] * w;
		g_sum += g * w;
		dg_sum += outerProduct(disp[i] * w, g);
	}
	w_sum = max(w_sum, 1e-20);
	vec3 offset = d_sum / w_sum;
	// The shape it's in: its own, the cube, or on the way between.
	vec3 q = p / max(max(abs(p.x), max(abs(p.y), abs(p.z))), 1e-6); // On a sharp cube.
	vec3 qk = pow(abs(q), vec3(cube_round));
	q /= pow(qk.x + qk.y + qk.z, 1.0 / cube_round); // Onto the rounded one.
	cp = q * cube_half;
	vec3 cn = sign(q) * pow(abs(q), vec3(cube_round - 1.0)); // Its normal (unnormalized).
	vec3 base = mix(p, cube_basis * cp + cube_offset, cube);
	n = normalize(mix(n, cube_basis * normalize(cn), cube));
	if (lobes.x >= 2.0) {
		base = to_lobes(p);
		// Normals: through the inverse transpose of the map's Jacobian,
		// worked out numerically.
		float d = 0.5;
		mat3 lj = mat3(
				(to_lobes(p + vec3(d, 0.0, 0.0)) - to_lobes(p - vec3(d, 0.0, 0.0))) / (2.0 * d),
				(to_lobes(p + vec3(0.0, d, 0.0)) - to_lobes(p - vec3(0.0, d, 0.0))) / (2.0 * d),
				(to_lobes(p + vec3(0.0, 0.0, d)) - to_lobes(p - vec3(0.0, 0.0, d))) / (2.0 * d));
		n = normalize(transpose(inverse(lj)) * n);
	}
	// Jacobian of p -> p + offset(p); normals use its inverse transpose.
	mat3 jac = mat3(1.0) + (dg_sum * w_sum - outerProduct(d_sum, g_sum)) / (w_sum * w_sum);
	vec3 bent = transpose(inverse(jac)) * n;
	wp = body_origin + body_basis * (base + offset);
	wn = normalize(body_basis * bent);
}

vec3 keep_in_bounds(vec3 wp, float margin) {
	if (press.xy != vec2(0.0)) {
		// The same rounding as SoftBody.Surface.limit().
		float past = dot(wp.xy, press.xy) - press.z;
		float t = clamp(past + press.w, 0.0, 2.0 * press.w);
		float kept = press.w > 0.0 ? min(past, press.w) - t * t / (4.0 * press.w) : min(past, 0.0);
		wp.xy -= press.xy * (past - kept);
	}
	wp.x = clamp(wp.x, bounds.x - margin, bounds.y + margin);
	wp.y = clamp(wp.y, bounds.z - margin, bounds.w + margin);
	return wp;
}
