shader_type canvas_item;

uniform vec4 paint : source_color;
uniform vec4 lamps : source_color;
uniform float bands;

// Keep plate reflections, outlines and warm warning lights from the original hull.
void fragment() {
	vec3 base = COLOR.rgb;
	float value = max(base.r, max(base.g, base.b));
	float chrome = smoothstep(0.08, 0.42, value) * (1.0 - smoothstep(0.84, 1.0, value));
	float cyan = smoothstep(0.08, 0.38, min(base.g, base.b) - base.r);
	float warning = smoothstep(0.1, 0.45, base.r - base.b);
	float panel = abs(UV.x - 0.5) + UV.y * 0.12;
	float stripe = 1.0 - smoothstep(0.010, 0.013, abs(panel - 0.302));
	if (bands > 1.5) {
		stripe = max(stripe, 1.0 - smoothstep(0.004, 0.007, abs(panel - 0.324)));
	}
	vec3 enamel = mix(paint.rgb, lamps.rgb, stripe * step(0.5, bands));
	vec3 shell = mix(base, enamel * value, chrome * (1.0 - warning) * 0.87);
	COLOR.rgb = mix(shell, lamps.rgb * value, cyan);
}
