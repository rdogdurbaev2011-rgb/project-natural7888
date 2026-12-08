shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float glitch_strength : hint_range(0.0, 1.0) = 0.15;
uniform float proximity_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float alpha_cut : hint_range(0.0, 0.5) = 0.08;
uniform bool use_luma_key = false;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void vertex() {
	// Y-axis billboard facing camera with eerie glitch shudder
	mat4 mv = VIEW_MATRIX * mat4(
		vec4(normalize(INV_VIEW_MATRIX[0].xyz), 0.0) * length(MODEL_MATRIX[0].xyz),
		vec4(0.0, 1.0, 0.0, 0.0) * length(MODEL_MATRIX[1].xyz),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0) * length(MODEL_MATRIX[2].xyz),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = mv;
}

void fragment() {
	vec2 uv = UV;
	float t = floor(TIME * 18.0);
	float band = floor(uv.y * 22.0);
	float rand_band = hash11(band + t * 7.13);
	float g_amt = glitch_strength + proximity_intensity * 0.45;

	if (rand_band > (1.0 - 0.18 * g_amt)) {
		uv.x += (hash11(t + band) - 0.5) * 0.11 * g_amt;
	}

	float chroma = 0.008 * (0.4 + g_amt * 2.4);
	vec4 tex_c = texture(albedo_tex, uv);
	float r_ch = texture(albedo_tex, uv + vec2(chroma, 0.0)).r;
	float b_ch = texture(albedo_tex, uv - vec2(chroma, 0.0)).b;

	vec3 col = vec3(r_ch, tex_c.g, b_ch);
	float a = tex_c.a;

	if (use_luma_key) {
		float luma = dot(tex_c.rgb, vec3(0.299, 0.587, 0.114));
		vec2 centered = uv * 2.0 - 1.0;
		float radial = 1.0 - smoothstep(0.62, 0.96, length(centered * vec2(1.15, 0.95)));
		a = smoothstep(0.04, 0.22, luma) * radial;
	}

	// Scanlines & uncanny contrast boost when near
	float scan = 0.90 + 0.10 * sin(uv.y * 240.0 + TIME * 24.0);
	col *= scan;
	col = mix(col, col * vec3(1.25, 0.72, 0.72), proximity_intensity * 0.55);

	if (a < alpha_cut) {
		discard;
	}

	ALBEDO = col;
	ALPHA = a;
}
