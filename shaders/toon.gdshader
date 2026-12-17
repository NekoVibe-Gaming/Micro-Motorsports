shader_type spatial;
// M4 Toon: 3 weiche Lichtstufen, warme Schatten, sanfter Rim.
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 shade : source_color = vec4(0.46, 0.50, 0.66, 1.0);
uniform float rim = 0.18;

void fragment() {
	ALBEDO = albedo.rgb * COLOR.rgb;
	ROUGHNESS = 0.6;
	SPECULAR = 0.1;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float s = smoothstep(-0.08, 0.08, nl) * 0.6 + smoothstep(0.35, 0.6, nl) * 0.4;
	s *= mix(0.35, 1.0, ATTENUATION);
	vec3 lit = mix(shade.rgb, vec3(1.0), s);
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * rim * s;
	DIFFUSE_LIGHT += vec3(r) * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += smoothstep(0.97, 0.99, dot(NORMAL, h)) * 0.12 * LIGHT_COLOR * ATTENUATION;
}
