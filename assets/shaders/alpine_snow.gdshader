shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 snow_color : source_color = vec3(0.95, 0.97, 1.0);
uniform vec3 deep_snow_color : source_color = vec3(0.84, 0.90, 0.98);
uniform vec3 ice_color : source_color = vec3(0.55, 0.82, 0.98);
uniform vec3 kicker_color : source_color = vec3(1.0, 0.45, 0.16);
uniform float sparkle_strength : hint_range(0.0, 2.0) = 0.65;

varying vec3 v_world_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ice_mask = clamp(COLOR.r, 0.0, 1.0);
	float piste_mask = clamp(COLOR.g, 0.0, 1.0);
	float kicker_mask = clamp(COLOR.b, 0.0, 1.0);

	// Subtle groomed corduroy stripes on the main piste
	float corduroy = sin(UV.x * 90.0) * 0.018 * piste_mask * (1.0 - ice_mask);

	// Subtle large-scale snow drift variation
	float drift = sin(v_world_pos.x * 0.11 + v_world_pos.z * 0.07) * 0.025;

	vec3 base_snow = mix(deep_snow_color, snow_color, piste_mask) + vec3(corduroy + drift);
	vec3 surface_col = mix(base_snow, ice_color, ice_mask);

	// Kicker launch chevron stripes
	float stripe = step(0.55, fract(UV.y * 2.5));
	surface_col = mix(surface_col, kicker_color, kicker_mask * (0.45 + 0.45 * stripe));

	// Micro snow-crystal sparkle glints
	vec3 cell = floor(v_world_pos * 10.0);
	float rnd = hash31(cell);
	vec3 view_dir = normalize(VIEW);
	float glint_gate = step(0.982, rnd);
	float view_sparkle = pow(max(0.0, dot(NORMAL, view_dir)), 3.0);
	float sparkle = glint_gate * view_sparkle * sparkle_strength * (1.0 - ice_mask * 0.6);

	ALBEDO = clamp(surface_col, vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(0.62, 0.11, ice_mask);
	SPECULAR = mix(0.35, 0.85, ice_mask);
	METALLIC = ice_mask * 0.08;
	EMISSION = vec3(sparkle) + kicker_color * (kicker_mask * 0.12);
}
