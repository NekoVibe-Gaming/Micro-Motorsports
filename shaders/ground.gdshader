shader_type spatial;
// Gelände: Vertexfarben (sRGB) + Welt-Rauschen für Wiesen-Fleckigkeit und Detail.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}
void fragment() {
	vec3 c = COLOR.rgb;
	c = c * c * (c * 0.305306 + 0.682171) + 0.012523 * c; // sRGB -> linear (approx.)
	float big = texture(noise_tex, wp.xz * 0.0021).r;
	float mid = texture(noise_tex, wp.xz * 0.019).r;
	float fine = texture(noise_tex, wp.xz * 0.21).r;
	float flat_ = smoothstep(0.7, 0.95, wn.y);
	vec3 dry = c * vec3(1.18, 1.08, 0.78);
	vec3 lush = c * vec3(0.78, 0.9, 0.82);
	c = mix(c, lush, smoothstep(0.5, 0.25, big) * 0.8 * flat_);
	c = mix(c, dry, smoothstep(0.55, 0.8, big) * 0.6 * flat_);
	c *= 0.8 + 0.34 * mid;
	c *= 0.93 + 0.14 * fine;
	float grain = texture(noise_tex, wp.xz * 1.3).r;
	c *= 0.94 + 0.12 * grain;
	ALBEDO = c;
	ROUGHNESS = 0.93;
	SPECULAR = 0.25;
}
