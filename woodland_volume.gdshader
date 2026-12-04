shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform bool bark = true;
uniform bool playable_timber = false;
uniform vec3 timber_tint = vec3(1.0);
uniform sampler2D lichen_texture : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 grain_position;
varying vec4 pigment;

float hash3(vec3 cell) {
	return fract(sin(dot(cell, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float grain(vec3 point) {
	vec3 cell = floor(point);
	vec3 t = fract(point);
	t = t * t * (3.0 - 2.0 * t);
	float a = mix(hash3(cell), hash3(cell + vec3(1, 0, 0)), t.x);
	float b = mix(hash3(cell + vec3(0, 1, 0)), hash3(cell + vec3(1, 1, 0)), t.x);
	float c = mix(hash3(cell + vec3(0, 0, 1)), hash3(cell + vec3(1, 0, 1)), t.x);
	float d = mix(hash3(cell + vec3(0, 1, 1)), hash3(cell + vec3(1, 1, 1)), t.x);
	return mix(mix(a, b, t.y), mix(c, d, t.y), t.z);
}

void vertex() {
	grain_position = VERTEX;
	pigment = COLOR;
}

void fragment() {
	vec3 p = grain_position;
	vec3 scale = bark ? vec3(33.0, 3.5, 33.0) : vec3(14.0, 20.0, 14.0);
	float detail = grain(p * scale) * 0.66 + grain(p * 64.0) * 0.34;
	vec3 lichen = texture(lichen_texture, vec2(UV.x * 2.0, UV.y * 0.8)).rgb;
	float veins = smoothstep(0.13, 0.49, detail);
	vec3 color = pigment.rgb * (0.50 + detail * 0.57 + veins * 0.21);
	ALBEDO = mix(color, color * (lichen * 2.1 + 0.25), 0.29);
	if (bark && playable_timber) {
		vec2 grain_uv = vec2(UV.x * 46.0, UV.y * 1.8);
		float bark_grain = grain(vec3(grain_uv, 1.0));
		float grooves = smoothstep(0.13, 0.43, bark_grain);
		vec3 bark_color = mix(vec3(0.16, 0.08, 0.039), vec3(0.46, 0.29, 0.14), grooves);
		float moss = (1.0 - smoothstep(0.09, 0.20, pigment.r)) * smoothstep(0.38, 0.81, detail);
		ALBEDO = mix(bark_color * (0.66 + detail * 0.52), vec3(0.26, 0.30, 0.12), moss * 0.7) * timber_tint;
	}
	ROUGHNESS = bark ? 0.90 : 0.76;
	SPECULAR = 0.22;
}
