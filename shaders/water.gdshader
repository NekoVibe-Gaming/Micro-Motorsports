shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
// See: Wellen, Tiefenfarbe zur Mitte, Uferschaum, bewegte Normalen.
uniform vec2 center;
uniform vec2 radii;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lk = length((wp.xz - center) / radii);
	VERTEX.y += (sin(wp.x * 0.13 + TIME * 1.2) * 0.04 + cos(wp.z * 0.17 + TIME * 0.9) * 0.04) * smoothstep(1.0, 0.85, lk);
}
float h(vec2 p) {
	return texture(noise_tex, p * 0.018 + vec2(TIME * 0.006, TIME * 0.004)).r * 0.6
		+ texture(noise_tex, p * 0.047 - vec2(TIME * 0.009, -TIME * 0.007)).r * 0.4;
}
void fragment() {
	float lk = length((wp.xz - center) / radii);
	float n = h(wp.xz);
	float dx = h(wp.xz + vec2(0.6, 0.0)) - n;
	float dz = h(wp.xz + vec2(0.0, 0.6)) - n;
	NORMAL_MAP = normalize(vec3(0.5 - dx * 6.0, 0.5 - dz * 6.0, 1.0));
	NORMAL_MAP_DEPTH = 1.0;
	vec3 deep = vec3(0.015, 0.11, 0.2);
	vec3 shallow = vec3(0.07, 0.38, 0.4);
	vec3 c = mix(deep, shallow, smoothstep(0.5, 0.99, lk));
	float foam = smoothstep(0.9, 0.985, lk + (n - 0.5) * 0.06);
	foam *= 0.55 + 0.45 * sin(lk * 140.0 - TIME * 1.6 + n * 6.0);
	float sparkle = smoothstep(0.78, 0.86, texture(noise_tex, wp.xz * 0.12 + vec2(TIME * 0.03, 0.0)).r);
	ALBEDO = mix(c, vec3(0.92, 0.95, 0.95), clamp(foam, 0.0, 1.0) * 0.85);
	ROUGHNESS = mix(0.04, 0.7, clamp(foam, 0.0, 1.0));
	SPECULAR = 0.7;
	EMISSION = vec3(sparkle * 0.25);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(ALBEDO, vec3(0.55, 0.7, 0.85), fres * 0.45 * (1.0 - foam));
}
