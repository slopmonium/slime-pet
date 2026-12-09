shader_type canvas_item;
// The soft shadow under the slime: an ellipse filling the quad it's drawn on,
// black, as opaque as the vertex colour's alpha, with a smooth edge.

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float aa = max(fwidth(r), 1e-3);
	COLOR = vec4(0.0, 0.0, 0.0, COLOR.a * (1.0 - smoothstep(1.0 - aa * 1.5, 1.0, r)));
}
