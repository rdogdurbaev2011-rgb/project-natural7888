shader_type canvas_item;

// Transparent-center / coloured-edge vignette.
// amount : overall opacity of the edges (0 -> invisible)
// close  : how far the darkness creeps toward the centre
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float close : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(0.70, 0.02, 0.02, 1.0);

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	c.x *= 0.5625; // roughly compensate 16:9 so the vignette stays elliptical
	float d = length(c);
	float inner = 0.95 - close * 0.62;
	float v = smoothstep(inner - 0.34, inner + 0.06, d) * amount;
	COLOR = vec4(edge_color.rgb, clamp(v, 0.0, 1.0) * edge_color.a);
}