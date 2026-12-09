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

const int PARTICLES = 72;

uniform vec3 rest_pts[72];
uniform vec3 disp[72];
uniform mat3 body_basis = mat3(1.0); // Rotation * size (rest units -> pixels).
uniform vec3 body_origin = vec3(0.0); // Centre of mass, world space.
uniform float sigma = 20.0; // Blend radius, rest units.
uniform vec4 bounds = vec4(-100000.0, 100000.0, -100000.0, 100000.0); // Left, right, floor, ceiling.
uniform float cube = 0.0; // How far it has turned into the cube.
uniform mat3 cube_basis = mat3(1.0); // How the cube is turned.
uniform float cube_half = 37.0; // Half its side, rest units.
uniform float cube_round = 10.0; // The k above: higher = sharper edges.
uniform vec3 cube_offset = vec3(0.0); // Re-centres it (slime_shape.gd cube_offset()).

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
	// Jacobian of p -> p + offset(p); normals use its inverse transpose.
	mat3 jac = mat3(1.0) + (dg_sum * w_sum - outerProduct(d_sum, g_sum)) / (w_sum * w_sum);
	vec3 bent = transpose(inverse(jac)) * n;
	wp = body_origin + body_basis * (base + offset);
	wn = normalize(body_basis * bent);
}

vec3 keep_in_bounds(vec3 wp, float margin) {
	wp.x = clamp(wp.x, bounds.x - margin, bounds.y + margin);
	wp.y = clamp(wp.y, bounds.z - margin, bounds.w + margin);
	return wp;
}
