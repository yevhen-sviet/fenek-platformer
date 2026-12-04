shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform float phase : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 from_center = (UV - vec2(0.5)) * 2.0;
	float distance_to_center = length(from_center);
	float radius = mix(0.065, 0.90, phase);
	float shell = (1.0 - smoothstep(0.025, 0.16, abs(distance_to_center - radius)));
	float strength = shell * smoothstep(0.0, 0.075, phase) * (1.0 - smoothstep(0.43, 1.0, phase));
	vec2 radial = from_center / max(distance_to_center, 0.001);
	vec2 offset = radial * SCREEN_PIXEL_SIZE * (5.0 + strength * 8.0) * strength;
	vec2 at = SCREEN_UV + offset;
	vec2 spread = SCREEN_PIXEL_SIZE * 3.2 * strength;
	vec3 softened = texture(scene_color, at).rgb * 0.38;
	softened += texture(scene_color, at + vec2(spread.x, 0.0)).rgb * 0.155;
	softened += texture(scene_color, at - vec2(spread.x, 0.0)).rgb * 0.155;
	softened += texture(scene_color, at + vec2(0.0, spread.y)).rgb * 0.155;
	softened += texture(scene_color, at - vec2(0.0, spread.y)).rgb * 0.155;
	COLOR = vec4(softened + vec3(0.04, 0.055, 0.055) * strength, clamp(strength * 1.36, 0.0, 1.0));
}
