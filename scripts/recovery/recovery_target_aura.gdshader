shader_type canvas_item;
render_mode unshaded;

uniform vec2 artwork_size;
uniform float padding;
uniform vec4 rim : source_color;
uniform vec4 halo : source_color;
uniform float pulse;

// Artwork can touch the texture border. Outside the image the mask must
// remain empty, even if the current texture sampler clamps to its edge.
float inside_image(vec2 uv) {
	vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	return inside.x * inside.y;
}

void fragment() {
	vec2 unit = 1.0 / artwork_size;
	vec2 uv = (UV - 0.5) * (1.0 + 2.0 * padding * unit) + 0.5;
	float silhouette = texture(TEXTURE, uv).a * inside_image(uv);
	if (silhouette >= 0.999) {
		discard;
	}

	// Three rings in world pixels keep the rim equally wide on tall and wide cargo.
	float edge = 0.0;
	vec2 glow = vec2(0.0);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * TAU / 12.0;
		vec2 offset = vec2(cos(a), sin(a)) * unit;
		vec2 inner = uv + offset * 3.2;
		vec2 middle = uv + offset * 6.0;
		vec2 outer = uv + offset * (10.0 + pulse * 3.0);
		edge = max(edge, texture(TEXTURE, inner).a * inside_image(inner));
		glow.x += texture(TEXTURE, middle).a * inside_image(middle);
		glow.y += texture(TEXTURE, outer).a * inside_image(outer);
	}
	float haze = (glow.x * 0.115 + glow.y * 0.048) * (0.78 + 0.22 * pulse);
	float alpha = mix(min(haze, 0.8) * halo.a, rim.a, edge) * (1.0 - silhouette);
	COLOR = vec4(mix(halo.rgb, rim.rgb, edge), alpha);
}
