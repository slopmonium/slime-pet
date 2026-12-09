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

const int PARTICLES = 72;

uniform vec3 rest_pts[72];
uniform vec3 disp[72];
uniform mat3 body_basis = mat3(1.0); // Rotation * size (rest units -> pixels).
uniform vec3 body_origin = vec3(0.0); // Centre of mass, world space.
uniform float sigma = 20.0; // Blend radius, rest units.
uniform vec4 bounds = vec4(-100000.0, 100000.0, -100000.0, 100000.0); // Left, right, floor, ceiling.

varying vec3 rest_pos;
varying vec3 rest_normal;

void deform(vec3 p, vec3 n, out vec3 wp, out vec3 wn) {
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
	// Jacobian of p -> p + offset(p); normals use its inverse transpose.
	mat3 jac = mat3(1.0) + (dg_sum * w_sum - outerProduct(d_sum, g_sum)) / (w_sum * w_sum);
	vec3 bent = transpose(inverse(jac)) * n;
	wp = body_origin + body_basis * (p + offset);
	wn = normalize(body_basis * bent);
}

vec3 keep_in_bounds(vec3 wp, float margin) {
	wp.x = clamp(wp.x, bounds.x - margin, bounds.y + margin);
	wp.y = clamp(wp.y, bounds.z - margin, bounds.w + margin);
	return wp;
}
