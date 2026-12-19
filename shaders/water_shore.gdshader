shader_type spatial;
render_mode blend_mix, depth_draw_always, specular_schlick_ggx;
// Weiches Wasser: Flach -> Tief nach Szenen-Tiefe, animierter Uferschaum, Wellen-Normalen aus Rauschen.
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.36, 0.80, 0.80);
uniform vec3 deep : source_color = vec3(0.08, 0.50, 0.62);
uniform vec3 foam_col : source_color = vec3(0.96, 0.98, 0.97);
uniform float foam_width = 1.6;
uniform float depth_range = 2.2;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	v.xyz /= v.w;
	float thick = max(VERTEX.z - v.z, 0.0);
	vec2 uv1 = wpos.xz * 0.045 + vec2(TIME * 0.012, TIME * 0.007);
	vec2 uv2 = wpos.xz * 0.11 - vec2(TIME * 0.018, -TIME * 0.011);
	float a = texture(noise_tex, uv1).r;
	float b = texture(noise_tex, uv2).r;
	float t = smoothstep(0.0, depth_range, thick);
	vec3 c = mix(shallow, deep, t);
	float f = 1.0 - smoothstep(0.0, foam_width * (0.6 + 0.8 * a), thick);
	float lines = smoothstep(0.55, 0.75, sin(thick * 5.0 - TIME * 1.6 + b * 6.0) * 0.5 + 0.5) * (1.0 - smoothstep(0.0, foam_width * 2.2, thick));
	float foam = clamp(f + lines * 0.6, 0.0, 1.0) * smoothstep(0.25, 0.45, b + 0.2);
	ALBEDO = mix(c, foam_col, foam);
	ALPHA = mix(0.8 + 0.2 * t, 1.0, foam);
	vec3 nm = normalize(vec3((a - 0.5) * 0.6, 1.0, (b - 0.5) * 0.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(nm, 0.0)).xyz);
	ROUGHNESS = mix(0.12, 0.8, foam);
	SPECULAR = 0.6;
}
