shader_type canvas_item;

// Enhanced jumpscare distortion for the Nextbot face.
// progress : 0.0 at the start of the scare -> 1.0 at the end
// glitch   : amount of tearing / displacement
// flash    : additive white bloom pop
// invert   : subliminal negative strobe amount
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float glitch : hint_range(0.0, 1.0) = 1.0;
uniform float flash : hint_range(0.0, 0.4) = 0.0;
uniform float invert : hint_range(0.0, 1.0) = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = UV;

	// Horizontal tear bands that rip through the face in short bursts
	float band = floor(uv.y * 40.0);
	float tslot = floor(TIME * 30.0);
	if (hash11(band + tslot * 3.7) > 1.0 - 0.22 * glitch) {
		uv.x += (hash11(tslot + band * 1.3) - 0.5) * 0.045 * glitch;
	}

	// Chromatic aberration grows as the scare runs
	float ca = 0.004 + 0.020 * glitch * progress;
	vec4 base = texture(TEXTURE, uv);
	float r = texture(TEXTURE, uv + vec2(ca, 0.0)).r;
	float b = texture(TEXTURE, uv - vec2(ca, 0.0)).b;
	vec3 col = vec3(r, base.g, b);

	// Contrast + sickly red push (face stays readable)
	col = mix(col, pow(col, vec3(0.85)), progress);
	col = mix(col, col * vec3(1.30, 0.68, 0.68), progress * 0.5);

	// Subliminal negative strobe
	float strobe = step(0.5, fract(TIME * 24.0));
	col = mix(col, vec3(1.0) - col, invert * strobe);

	// Hard bloom pop
	col += flash;

	// Scanlines + tracking noise
	col *= 0.86 + 0.14 * sin(uv.y * 420.0 + TIME * 70.0);
	col += (hash11(floor(uv.y * 260.0) + TIME * 90.0) - 0.5) * 0.06 * glitch;

	COLOR = vec4(col, base.a);
}