shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform bool recovering = false;

void fragment() {
	float depth = clamp(UV.y, 0.0, 1.0);
	float transition = smoothstep(0.0, 0.32, depth);
	float wake = sin(UV.y * 99.0 + TIME * 1.65 + sin(UV.x * 26.0 + TIME * 0.53));
	float crosswave = sin(UV.x * 60.0 - TIME * 1.24 + depth * 20.0);
	vec2 offset = vec2(wake * 0.0033, crosswave * 0.0016) * (0.25 + depth);
	vec3 reflected = texture(scene_color, clamp(SCREEN_UV + offset, vec2(0.0), vec2(1.0))).rgb;
	vec3 water = mix(reflected, vec3(0.055, 0.19, 0.22), depth * 0.26);
	float glint = pow(max(0.0, wake * 0.8 + crosswave * 0.2), 5.0) * (1.0 - depth);
	water += vec3(0.17, 0.33, 0.34) * glint * 0.28;
	if (recovering) {
		water += vec3(0.18, 0.23, 0.19) * (0.25 + 0.7 * glint);
	}
	COLOR = vec4(water, transition);
}
