// Bends a hat's mesh to follow its rig (scripts/hats/hat_rig.gd).
//
// The rig has up to NODES nodes: node 0 is the hat itself, the rest are the
// nodes of its moving parts (a floppy brim, a bendy crown, a pom-pom). Each
// frame it uploads, for every node, the move that takes the node's rest spot
// to where it is now: world = node_t + node_s * rotate(node_q, rest). Every
// vertex follows up to four nodes, blended by weight (linear blend
// skinning): CUSTOM0 holds their numbers and CUSTOM1 the weights, which add
// up to 1. Vertices are in hat units; positions come out in world space
// (1 unit = 1 screen pixel, y up), so the mesh instance keeps an identity
// transform.

const int NODES = 128;

uniform vec3 node_t[128];
uniform vec4 node_q[128]; // Quaternions (x, y, z, w).
uniform float node_s = 1.0; // Pixels per hat unit.
// What pure white is drawn as: the slime's own colour, for things that are
// part of it (cat ears: designs/cat_ears.gd). White on every other hat.
uniform vec3 tint = vec3(1.0);

vec3 tinted(vec3 c) {
	return min(c.r, min(c.g, c.b)) > 0.998 ? tint : c;
}

vec3 rotate_by(vec4 q, vec3 v) {
	vec3 t = 2.0 * cross(q.xyz, v);
	return v + q.w * t + cross(q.xyz, t);
}

void skin(vec3 p, vec3 n, vec4 nodes, vec4 weights, out vec3 wp, out vec3 wn) {
	wp = vec3(0.0);
	wn = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		float w = weights[k];
		if (w <= 0.0) {
			continue;
		}
		int i = clamp(int(nodes[k] + 0.5), 0, NODES - 1);
		vec4 q = node_q[i];
		wp += w * (node_t[i] + node_s * rotate_by(q, p));
		wn += w * rotate_by(q, n);
	}
	wn = normalize(wn);
}
