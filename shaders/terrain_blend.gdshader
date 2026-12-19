shader_type spatial;
// Weiches Terrain-Blending: Vertex-Farbe (Gras/Ufer/Wald aus Blender) + per Pixel Hang-Fels und Höhen-Schnee mit Rausch-Rändern.
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 rock_col : source_color = vec3(0.46, 0.42, 0.39);
uniform vec3 rock_dark : source_color = vec3(0.28, 0.26, 0.25);
uniform vec3 snow_col : source_color = vec3(0.95, 0.96, 0.99);
uniform vec3 snow_shade : source_color = vec3(0.74, 0.80, 0.92);
uniform float snow_height = 52.0;
uniform float rock_slope = 0.34;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n1 = texture(noise_tex, wpos.xz * 0.0035).r;
	float n2 = texture(noise_tex, wpos.xz * 0.027).r;
	float n3 = texture(noise_tex, wpos.xz * 0.19).r;
	vec3 c = COLOR.rgb * (0.84 + 0.32 * (n2 * 0.55 + n3 * 0.45));
	float slope = 1.0 - wnrm.y;
	float rock = smoothstep(rock_slope, rock_slope + 0.16, slope + (n3 - 0.5) * 0.18) * smoothstep(2.0, 9.0, wpos.y);
	vec3 rc = mix(rock_dark, rock_col, smoothstep(0.25, 0.75, n3 * 0.6 + n2 * 0.4 + wnrm.y * 0.3));
	float strata = smoothstep(0.35, 0.8, sin(wpos.y * 0.55 + n2 * 5.0 + wpos.x * 0.01) * 0.5 + 0.5);
	rc *= 0.82 + 0.22 * strata;
	c = mix(c, rc, rock);
	float sh = wpos.y + (n1 - 0.5) * 34.0 + (n2 - 0.5) * 12.0;
	float snow = smoothstep(snow_height - 5.0, snow_height + 3.0, sh) * (1.0 - smoothstep(0.42, 0.62, slope + (n3 - 0.5) * 0.25));
	c = mix(c, mix(snow_shade, snow_col, smoothstep(0.55, 0.9, wnrm.y)), snow);
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.55, snow);
	SPECULAR = 0.25;
}
