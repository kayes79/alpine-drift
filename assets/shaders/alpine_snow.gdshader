shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 snow_color : source_color = vec3(0.84, 0.89, 0.95);
uniform vec3 deep_snow_color : source_color = vec3(0.64, 0.74, 0.86);
uniform vec3 piste_edge_color : source_color = vec3(0.46, 0.62, 0.80);
uniform vec3 rock_color : source_color = vec3(0.24, 0.27, 0.33);
uniform vec3 ice_color : source_color = vec3(0.24, 0.64, 0.94);
uniform vec3 kicker_color : source_color = vec3(0.98, 0.42, 0.14);
uniform float sparkle_strength : hint_range(0.0, 2.0) = 0.45;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float ice_mask = clamp(COLOR.r, 0.0, 1.0);
	float piste_mask = clamp(COLOR.g, 0.0, 1.0);
	float kicker_mask = clamp(COLOR.b, 0.0, 1.0);

	// Crisp groomed corduroy lines on the piste for strong speed sensation
	float corduroy = sin(UV.x * 75.0) * 0.028 * piste_mask * (1.0 - ice_mask);

	// Natural wind-swept snow ripples
	float ripples = sin(v_world_pos.x * 0.18 + v_world_pos.z * 0.11) * 0.022
		+ cos(v_world_pos.x * 0.07 - v_world_pos.z * 0.09) * 0.018;

	// Subtle transition band along groomed piste edges
	float edge_band = smoothstep(0.12, 0.48, piste_mask) * (1.0 - smoothstep(0.52, 0.92, piste_mask));

	vec3 base_snow = mix(deep_snow_color, snow_color, piste_mask) + vec3(corduroy + ripples);
	base_snow = mix(base_snow, piste_edge_color, edge_band * 0.28);

	// Automatic alpine granite rock outcrops on steep off-piste slopes
	float steepness = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);
	float rock_strata = sin(v_world_pos.y * 0.85 + v_world_pos.x * 0.14) * 0.06;
	float rock_mask = smoothstep(0.18, 0.34, steepness + rock_strata) * (1.0 - piste_mask);
	vec3 rock_shaded = rock_color * (0.85 + 0.30 * sin(v_world_pos.y * 1.6 + v_world_pos.z * 0.2));
	base_snow = mix(base_snow, rock_shaded, rock_mask);

	vec3 surface_col = mix(base_snow, ice_color, ice_mask);

	// Kicker launch chevron stripes
	float stripe = step(0.52, fract(UV.y * 2.5));
	surface_col = mix(surface_col, kicker_color, kicker_mask * (0.55 + 0.40 * stripe));

	// Micro snow-crystal sparkle glints (only on snow, not on granite rock)
	vec3 cell = floor(v_world_pos * 8.0);
	float rnd = hash31(cell);
	vec3 view_dir = normalize(VIEW);
	float glint_gate = step(0.985, rnd);
	float view_sparkle = pow(max(0.0, dot(NORMAL, view_dir)), 3.0);
	float sparkle = glint_gate * view_sparkle * sparkle_strength * (1.0 - ice_mask * 0.5) * (1.0 - rock_mask);

	ALBEDO = clamp(surface_col, vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(mix(0.68, 0.92, rock_mask), 0.12, ice_mask);
	SPECULAR = mix(mix(0.32, 0.15, rock_mask), 0.88, ice_mask);
	METALLIC = ice_mask * 0.08;
	EMISSION = vec3(sparkle) + kicker_color * (kicker_mask * 0.10);
}
