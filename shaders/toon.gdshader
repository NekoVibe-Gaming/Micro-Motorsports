shader_type spatial;
// M4 Toon: 3 weiche Lichtstufen, warme Schatten, sanfter Rim.
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 shade : source_color = vec4(0.55, 0.52, 0.68, 1.0);
uniform float rim = 0.18;

void fragment() {
	ALBEDO = albedo.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float s = smoothstep(-0.05, 0.05, nl) * 0.55 + smoothstep(0.45, 0.55, nl) * 0.45;
	s *= mix(0.35, 1.0, ATTENUATION);
	vec3 lit = mix(shade.rgb, vec3(1.0), s);
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
	float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * rim * s;
	DIFFUSE_LIGHT += vec3(r) * LIGHT_COLOR / PI;
}
