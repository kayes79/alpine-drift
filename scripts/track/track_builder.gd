class_name TrackBuilder
extends RefCounted

const SNOW_SHADER_PATH: String = "res://assets/shaders/alpine_snow.gdshader"


static func build_track_world(parent: Node3D, track_data: TrackData, high_graphics: bool = true) -> void:
	var theme: String = str(track_data.track_def.get("theme", "day_alpine"))
	_build_environment_and_lights(parent, theme, high_graphics)
	_build_terrain_mesh(parent, track_data, theme)
	_build_distant_mountains(parent, track_data, theme)
	_build_obstacles_and_forest(parent, track_data, theme)
	_build_piste_markers_and_fences(parent, track_data)
	_build_rails_and_boost_gates(parent, track_data)
	_build_alpine_scenery(parent, track_data, theme)
	_build_gates_and_arches(parent, track_data)
	if theme == "night_floodlight":
		_build_floodlights(parent, track_data)


static func _build_environment_and_lights(parent: Node3D, theme: String, high_graphics: bool) -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high_graphics else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 360.0 if high_graphics else 220.0
	sun.shadow_bias = 0.06

	match theme:
		"golden_glacier":
			sky_mat.sky_top_color = Color(0.10, 0.20, 0.46)
			sky_mat.sky_horizon_color = Color(0.92, 0.56, 0.34)
			sky_mat.ground_bottom_color = Color(0.18, 0.22, 0.30)
			sky_mat.ground_horizon_color = Color(0.75, 0.50, 0.38)
			sky_mat.sun_angle_max = 16.0
			sun.light_color = Color(1.0, 0.78, 0.54)
			sun.light_energy = 1.2
			sun.rotation_degrees = Vector3(-26.0, 52.0, 0.0)
			env.ambient_light_color = Color(0.42, 0.50, 0.72)
			env.ambient_light_energy = 0.36
			env.fog_light_color = Color(0.78, 0.62, 0.54)
			env.fog_depth_begin = 110.0
			env.fog_depth_end = 520.0
		"night_floodlight":
			sky_mat.sky_top_color = Color(0.02, 0.04, 0.11)
			sky_mat.sky_horizon_color = Color(0.07, 0.12, 0.26)
			sky_mat.ground_bottom_color = Color(0.03, 0.05, 0.09)
			sky_mat.ground_horizon_color = Color(0.08, 0.12, 0.22)
			sun.light_color = Color(0.60, 0.76, 1.0)
			sun.light_energy = 0.48
			sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
			env.ambient_light_color = Color(0.16, 0.24, 0.42)
			env.ambient_light_energy = 0.36
			env.fog_light_color = Color(0.06, 0.10, 0.20)
			env.fog_depth_begin = 85.0
			env.fog_depth_end = 420.0
		_:
			# Crisp sunlit alpine day with strong sky/snow contrast
			sky_mat.sky_top_color = Color(0.08, 0.34, 0.80)
			sky_mat.sky_horizon_color = Color(0.52, 0.76, 0.96)
			sky_mat.ground_bottom_color = Color(0.32, 0.44, 0.62)
			sky_mat.ground_horizon_color = Color(0.60, 0.78, 0.94)
			sun.light_color = Color(1.0, 0.96, 0.88)
			sun.light_energy = 1.15
			sun.rotation_degrees = Vector3(-42.0, 38.0, 0.0)
			env.ambient_light_color = Color(0.40, 0.58, 0.86)
			env.ambient_light_energy = 0.36
			env.fog_light_color = Color(0.62, 0.78, 0.94)
			env.fog_depth_begin = 130.0
			env.fog_depth_end = 560.0

	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.25
	env.ssao_enabled = high_graphics
	env.ssao_intensity = 1.35
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 0.65
	env.fog_sky_affect = 0.12

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	parent.add_child(world_env)
	parent.add_child(sun)


static func _build_terrain_mesh(parent: Node3D, track_data: TrackData, theme: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Wide natural alpine mountainside cross-section (-6.4x to +6.4x piste width)
	var lat_factors: PackedFloat32Array = PackedFloat32Array([
		-6.4, -4.8, -3.5, -2.5, -1.8, -1.35, -1.08, -0.95, -0.75, -0.50, -0.25,
		0.0,
		0.25, 0.50, 0.75, 0.95, 1.08, 1.35, 1.8, 2.5, 3.5, 4.8, 6.4
	])
	var cols: int = lat_factors.size()
	var rows: int = track_data.sample_s.size()

	var grid_pos: Array[Vector3] = []
	var grid_col: Array[Color] = []
	var grid_uv: Array[Vector2] = []
	grid_pos.resize(rows * cols)
	grid_col.resize(rows * cols)
	grid_uv.resize(rows * cols)

	for r: int in range(rows):
		var s: float = track_data.sample_s[r]
		var hw: float = track_data.half_widths[r]
		for c_idx: int in range(cols):
			var lat: float = lat_factors[c_idx] * hw
			var sample: Dictionary = track_data.get_surface_height_and_meta(s, lat)
			var idx: int = r * cols + c_idx
			grid_pos[idx] = sample["pos"]
			grid_col[idx] = Color(
				float(sample["ice_amount"]),
				float(sample["piste_mask"]),
				float(sample["kicker_amount"]),
				1.0
			)
			grid_uv[idx] = Vector2(lat * 0.08, s * 0.08)

	for r: int in range(rows - 1):
		for c_idx: int in range(cols - 1):
			var i00: int = r * cols + c_idx
			var i10: int = r * cols + (c_idx + 1)
			var i01: int = (r + 1) * cols + c_idx
			var i11: int = (r + 1) * cols + (c_idx + 1)

			# Triangle 1 (Godot clockwise winding facing upward +Y)
			st.set_color(grid_col[i00])
			st.set_uv(grid_uv[i00])
			st.add_vertex(grid_pos[i00])

			st.set_color(grid_col[i01])
			st.set_uv(grid_uv[i01])
			st.add_vertex(grid_pos[i01])

			st.set_color(grid_col[i10])
			st.set_uv(grid_uv[i10])
			st.add_vertex(grid_pos[i10])

			# Triangle 2 (Godot clockwise winding facing upward +Y)
			st.set_color(grid_col[i10])
			st.set_uv(grid_uv[i10])
			st.add_vertex(grid_pos[i10])

			st.set_color(grid_col[i01])
			st.set_uv(grid_uv[i01])
			st.add_vertex(grid_pos[i01])

			st.set_color(grid_col[i11])
			st.set_uv(grid_uv[i11])
			st.add_vertex(grid_pos[i11])

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()

	var snow_mat := ShaderMaterial.new()
	var shader: Shader = load(SNOW_SHADER_PATH) as Shader
	if shader != null:
		snow_mat.shader = shader
		match theme:
			"golden_glacier":
				snow_mat.set_shader_parameter("snow_color", Color(0.86, 0.82, 0.80))
				snow_mat.set_shader_parameter("deep_snow_color", Color(0.60, 0.62, 0.74))
				snow_mat.set_shader_parameter("ice_color", Color(0.24, 0.62, 0.92))
			"night_floodlight":
				snow_mat.set_shader_parameter("snow_color", Color(0.72, 0.80, 0.92))
				snow_mat.set_shader_parameter("deep_snow_color", Color(0.42, 0.52, 0.72))
				snow_mat.set_shader_parameter("ice_color", Color(0.22, 0.66, 0.96))
				snow_mat.set_shader_parameter("kicker_color", Color(0.15, 0.88, 1.0))

	var terrain := MeshInstance3D.new()
	terrain.name = "SlopeTerrain"
	terrain.mesh = mesh
	terrain.material_override = snow_mat
	parent.add_child(terrain)


static func _build_distant_mountains(parent: Node3D, track_data: TrackData, theme: String) -> void:
	var rng := RandomNumberGenerator.new()
	var base_seed: int = int(track_data.track_def.get("seed", 1000)) + 404
	rng.seed = base_seed

	var rock_color := Color(0.24, 0.30, 0.40)
	var shadow_rock := Color(0.16, 0.21, 0.31)
	var snow_color := Color(0.86, 0.91, 0.98)
	if theme == "golden_glacier":
		rock_color = Color(0.32, 0.26, 0.33)
		shadow_rock = Color(0.20, 0.17, 0.25)
		snow_color = Color(0.95, 0.84, 0.78)
	elif theme == "night_floodlight":
		rock_color = Color(0.08, 0.12, 0.22)
		shadow_rock = Color(0.04, 0.07, 0.14)
		snow_color = Color(0.56, 0.68, 0.84)

	# Build 3 distinct sculpted multi-ridge alpine massif meshes so the horizon looks organic & monumental
	var massif_meshes: Array[ArrayMesh] = [
		_create_alpine_massif_mesh(base_seed + 11, rock_color, shadow_rock, snow_color),
		_create_alpine_massif_mesh(base_seed + 29, rock_color, shadow_rock, snow_color),
		_create_alpine_massif_mesh(base_seed + 53, rock_color, shadow_rock, snow_color),
	]
	var buckets: Array = [[], [], []]

	var s: float = -120.0
	while s < track_data.total_length + 420.0:
		var c: Dictionary = track_data.sample_centerline(clampf(s, track_data.min_s, track_data.max_s))
		var cpos: Vector3 = c["pos"]
		for side: int in [-1, 1]:
			var side_slope: float = float(c["side_slope"])
			var is_valley: bool = (float(side) * side_slope) < 0.0
			# Distant panoramic range across the valley, closer alpine ridges on the mountain flank
			var dist: float = rng.randf_range(340.0, 520.0) if is_valley else rng.randf_range(260.0, 410.0)
			var y_off: float = -140.0 if is_valley else -70.0
			var pos := Vector3(cpos.x + float(side) * dist, cpos.y + y_off, -s + rng.randf_range(-55.0, 55.0))
			# Monumental natural proportions: broad massif base (240..420m wide), majestic height (120..215m)
			var sx: float = rng.randf_range(240.0, 410.0)
			var sy: float = rng.randf_range(120.0, 215.0)
			var sz: float = rng.randf_range(200.0, 350.0)
			var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(sx, sy, sz))
			buckets[rng.randi_range(0, 2)].append(Transform3D(basis, pos))
		s += 175.0

	# Sweeping alpine horizon backdrop beyond the finish line
	var end_c: Dictionary = track_data.sample_centerline(track_data.total_length)
	var end_pos: Vector3 = end_c["pos"]
	for i: int in range(-3, 4):
		var pos := Vector3(end_pos.x + float(i) * 210.0, end_pos.y - 115.0, end_pos.z - rng.randf_range(420.0, 590.0))
		var scale_v := Vector3(rng.randf_range(290.0, 460.0), rng.randf_range(160.0, 275.0), rng.randf_range(230.0, 360.0))
		var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(scale_v)
		buckets[absi(i) % 3].append(Transform3D(basis, pos))

	var peak_mat := StandardMaterial3D.new()
	peak_mat.vertex_color_use_as_albedo = true
	peak_mat.roughness = 0.90

	for b_idx: int in range(3):
		var tlist: Array = buckets[b_idx]
		if tlist.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = massif_meshes[b_idx]
		mm.instance_count = tlist.size()
		for i: int in range(tlist.size()):
			mm.set_instance_transform(i, tlist[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "AlpineMassif_%d" % b_idx
		mmi.multimesh = mm
		mmi.material_override = peak_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)


static func _build_obstacles_and_forest(parent: Node3D, track_data: TrackData, theme: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(track_data.track_def.get("seed", 1000)) + 999

	var pine_transforms: Array[Transform3D] = []
	var rock_transforms: Array[Transform3D] = []

	# 1. On-piste gameplay obstacles
	for obs: Dictionary in track_data.obstacles:
		var pos: Vector3 = obs["pos"]
		var rot_y: float = rng.randf_range(0.0, TAU)
		if str(obs["kind"]) == "rock":
			var r: float = float(obs["radius"])
			var h: float = float(obs["height"])
			var b := Basis.from_euler(Vector3(rng.randf_range(-0.15, 0.15), rot_y, rng.randf_range(-0.15, 0.15))).scaled(Vector3(r, h * 0.65, r * 0.92))
			rock_transforms.append(Transform3D(b, pos + Vector3(0.0, h * 0.25, 0.0)))
		else:
			var h: float = float(obs["height"])
			var r: float = float(obs["radius"])
			var b := Basis.from_euler(Vector3(0.0, rot_y, 0.0)).scaled(Vector3(r * 1.1, h / 6.5, r * 1.1))
			pine_transforms.append(Transform3D(b, pos))

	# 2. Natural alpine forest & rocks distributed across the mountainside (denser uphill, sparser opening to valley)
	var forest_step: float = 9.5 if theme == "day_alpine" else 13.5
	var s: float = -20.0
	while s < track_data.total_length + 60.0:
		var c: Dictionary = track_data.sample_centerline(s)
		var hw: float = float(c["half_width"])
		var side_slope: float = float(c["side_slope"])
		for side: int in [-1, 1]:
			var is_valley: bool = (float(side) * side_slope) < -0.05
			var trees_here: int = (1 if is_valley else 4) if theme == "day_alpine" else (1 if is_valley else 2)
			for _j: int in range(trees_here):
				var min_lat: float = hw + (6.5 if is_valley else 3.2)
				var max_lat: float = hw * (3.6 if is_valley else 4.2)
				var lat: float = float(side) * rng.randf_range(min_lat, max_lat)
				var surf: Dictionary = track_data.get_surface_height_and_meta(s + rng.randf_range(-3.5, 3.5), lat)
				var pos: Vector3 = surf["pos"]
				var rot_y: float = rng.randf_range(0.0, TAU)
				if theme == "golden_glacier" and rng.randf() < 0.48:
					var sc: float = rng.randf_range(1.8, 4.6)
					var b := Basis.from_euler(Vector3(0.0, rot_y, 0.0)).scaled(Vector3(sc, sc * 0.9, sc * 0.85))
					rock_transforms.append(Transform3D(b, pos + Vector3(0.0, sc * 0.25, 0.0)))
				else:
					var h_sc: float = rng.randf_range(0.85, 1.9)
					var w_sc: float = rng.randf_range(0.9, 1.5)
					var b := Basis.from_euler(Vector3(0.0, rot_y, 0.0)).scaled(Vector3(w_sc, h_sc, w_sc))
					pine_transforms.append(Transform3D(b, pos))
		s += forest_step

	var vcol_mat := StandardMaterial3D.new()
	vcol_mat.vertex_color_use_as_albedo = true
	vcol_mat.roughness = 0.85

	if not pine_transforms.is_empty():
		var pine_mm := MultiMesh.new()
		pine_mm.transform_format = MultiMesh.TRANSFORM_3D
		pine_mm.mesh = _create_pine_tree_mesh()
		pine_mm.instance_count = pine_transforms.size()
		for i: int in range(pine_transforms.size()):
			pine_mm.set_instance_transform(i, pine_transforms[i])
		var pine_mmi := MultiMeshInstance3D.new()
		pine_mmi.name = "PineForest"
		pine_mmi.multimesh = pine_mm
		pine_mmi.material_override = vcol_mat
		parent.add_child(pine_mmi)

	if not rock_transforms.is_empty():
		var rock_mm := MultiMesh.new()
		rock_mm.transform_format = MultiMesh.TRANSFORM_3D
		rock_mm.mesh = _create_boulder_mesh()
		rock_mm.instance_count = rock_transforms.size()
		for i: int in range(rock_transforms.size()):
			rock_mm.set_instance_transform(i, rock_transforms[i])
		var rock_mmi := MultiMeshInstance3D.new()
		rock_mmi.name = "AlpineRocks"
		rock_mmi.multimesh = rock_mm
		rock_mmi.material_override = vcol_mat
		parent.add_child(rock_mmi)


static func _build_piste_markers_and_fences(parent: Node3D, track_data: TrackData) -> void:
	var pole_transforms_l: Array[Transform3D] = []
	var pole_transforms_r: Array[Transform3D] = []
	var fence_transforms: Array[Transform3D] = []

	var s: float = 16.0
	while s < track_data.total_length - 12.0:
		var c: Dictionary = track_data.sample_centerline(s)
		var hw: float = float(c["half_width"])
		var side_slope: float = float(c["side_slope"])
		var c_fwd: Vector3 = c["forward"]
		var fwd_flat := Vector3(c_fwd.x, 0.0, c_fwd.z).normalized()

		# Left & right alpine piste boundary poles
		var pos_l: Vector3 = track_data.get_surface_height_and_meta(s, -(hw + 0.6))["pos"]
		var pos_r: Vector3 = track_data.get_surface_height_and_meta(s, (hw + 0.6))["pos"]
		pole_transforms_l.append(Transform3D(Basis.IDENTITY, pos_l + Vector3(0.0, 1.15, 0.0)))
		pole_transforms_r.append(Transform3D(Basis.IDENTITY, pos_r + Vector3(0.0, 1.15, 0.0)))

		# Orange alpine safety nets along steeper valley drop-off edges
		if absf(side_slope) > 0.16:
			var valley_side: float = -1.0 if side_slope > 0.0 else 1.0
			for seg_off: float in [0.0, 7.5, 15.0]:
				var fs: float = s + seg_off
				if fs >= track_data.total_length - 10.0:
					break
				var fc: Dictionary = track_data.sample_centerline(fs)
				var fhw: float = float(fc["half_width"])
				var fpos: Vector3 = track_data.get_surface_height_and_meta(fs, valley_side * (fhw + 2.0))["pos"]
				var basis := Basis.looking_at(fwd_flat, Vector3.UP) if fwd_flat.length_squared() > 0.001 else Basis.IDENTITY
				fence_transforms.append(Transform3D(basis, fpos + Vector3(0.0, 0.72, 0.0)))

		s += 32.0

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.07
	pole_mesh.bottom_radius = 0.08
	pole_mesh.height = 2.4

	if not pole_transforms_l.is_empty():
		var mat_l := StandardMaterial3D.new()
		mat_l.albedo_color = Color(0.92, 0.22, 0.18)
		mat_l.roughness = 0.4
		_add_multimesh(parent, "PistePolesLeft", pole_mesh, mat_l, pole_transforms_l)

	if not pole_transforms_r.is_empty():
		var mat_r := StandardMaterial3D.new()
		mat_r.albedo_color = Color(0.18, 0.56, 0.96)
		mat_r.roughness = 0.4
		_add_multimesh(parent, "PistePolesRight", pole_mesh, mat_r, pole_transforms_r)

	if not fence_transforms.is_empty():
		var fence_mesh := BoxMesh.new()
		fence_mesh.size = Vector3(0.12, 1.35, 7.2)
		var fence_mat := StandardMaterial3D.new()
		fence_mat.albedo_color = Color(0.98, 0.44, 0.12, 0.76)
		fence_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fence_mat.roughness = 0.65
		_add_multimesh(parent, "SafetyFences", fence_mesh, fence_mat, fence_transforms)


static func _add_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	mat: Material,
	transforms: Array[Transform3D]
) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)


static func create_snowfall_particles(theme: String) -> GPUParticles3D:
	var snow := GPUParticles3D.new()
	snow.name = "AlpineSnowfall"
	snow.amount = 360 if theme == "golden_glacier" else 220
	snow.lifetime = 3.2
	snow.preprocess = 1.6
	snow.visibility_aabb = AABB(Vector3(-35.0, -25.0, -45.0), Vector3(70.0, 50.0, 90.0))

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(24.0, 12.0, 26.0)
	pmat.direction = Vector3(0.18, -1.0, 0.25)
	pmat.spread = 18.0
	pmat.initial_velocity_min = 2.8 if theme == "golden_glacier" else 1.6
	pmat.initial_velocity_max = 5.4 if theme == "golden_glacier" else 3.2
	pmat.gravity = Vector3(0.4, -1.8, 0.0)
	pmat.scale_min = 0.045
	pmat.scale_max = 0.11
	snow.process_material = pmat

	var flake := QuadMesh.new()
	flake.size = Vector2(0.14, 0.14)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.95, 0.98, 1.0, 0.78)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if theme == "night_floodlight":
		fmat.albedo_color = Color(0.84, 0.92, 1.0, 0.85)
	flake.material = fmat
	snow.draw_pass_1 = flake
	return snow


static func _build_rails_and_boost_gates(parent: Node3D, track_data: TrackData) -> void:
	var park_root := Node3D.new()
	park_root.name = "ParkFeatures"
	parent.add_child(park_root)

	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.18, 0.90, 1.0)
	rail_mat.metallic = 0.72
	rail_mat.roughness = 0.18
	rail_mat.emission_enabled = true
	rail_mat.emission = Color(0.12, 0.78, 1.0)
	rail_mat.emission_energy_multiplier = 0.65

	var box_top_mat := StandardMaterial3D.new()
	box_top_mat.albedo_color = Color(0.95, 0.48, 0.14)
	box_top_mat.roughness = 0.25
	box_top_mat.metallic = 0.25
	box_top_mat.emission_enabled = true
	box_top_mat.emission = Color(0.95, 0.42, 0.10)
	box_top_mat.emission_energy_multiplier = 0.35

	var support_mat := StandardMaterial3D.new()
	support_mat.albedo_color = Color(0.16, 0.19, 0.25)
	support_mat.metallic = 0.5
	support_mat.roughness = 0.55

	# 1. Grind Rails & Snowpark Funboxes using exact TrackData p0->p1 coordinates + entry ramps
	var ramp_mat := StandardMaterial3D.new()
	ramp_mat.albedo_color = Color(0.86, 0.91, 0.97)
	ramp_mat.roughness = 0.65

	for r: Dictionary in track_data.rails:
		var h: float = float(r["height"])
		var r_hw: float = float(r["half_width"])
		var is_box: bool = str(r["kind"]) == "box"
		var p_entry: Vector3 = r["p_entry"]
		var p0: Vector3 = r["p0"]
		var p1: Vector3 = r["p1"]
		var dir: Vector3 = r["dir"]
		var span: float = float(r["span"])
		var mid: Vector3 = (p0 + p1) * 0.5

		# Sloped entry ramp leading smoothly from snow level up to p0
		var ramp_vec: Vector3 = p0 - p_entry
		var ramp_len: float = ramp_vec.length()
		if ramp_len > 0.5:
			var ramp_dir: Vector3 = ramp_vec / ramp_len
			var ramp := MeshInstance3D.new()
			var ramp_mesh := BoxMesh.new()
			ramp_mesh.size = Vector3(r_hw * 2.1 if is_box else 1.65, 0.24, ramp_len)
			ramp.mesh = ramp_mesh
			ramp.material_override = ramp_mat
			ramp.position = (p_entry + p0) * 0.5 - Vector3(0.0, 0.12, 0.0)
			ramp.basis = Basis.looking_at(ramp_dir, Vector3.UP)
			park_root.add_child(ramp)

		var deck := MeshInstance3D.new()
		var deck_mesh := BoxMesh.new()
		if is_box:
			deck_mesh.size = Vector3(r_hw * 2.0, 0.30, span)
			deck.material_override = box_top_mat
		else:
			deck_mesh.size = Vector3(0.32, 0.20, span)
			deck.material_override = rail_mat
		deck.mesh = deck_mesh
		deck.position = mid - Vector3(0.0, 0.10, 0.0)
		if dir.length_squared() > 0.001:
			deck.basis = Basis.looking_at(dir, Vector3.UP)
		park_root.add_child(deck)

		# Support posts anchored cleanly beneath the exact 3D rail line
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(r_hw * 1.85 if is_box else 0.24, h + 1.2, 0.40)
		for frac: float in [0.06, 0.35, 0.65, 0.94]:
			var rail_pt: Vector3 = p0.lerp(p1, frac)
			var post := MeshInstance3D.new()
			post.mesh = post_mesh
			post.material_override = support_mat
			post.position = rail_pt - Vector3(0.0, (h + 1.2) * 0.5 + 0.15, 0.0)
			if dir.length_squared() > 0.001:
				var flat_dir := Vector3(dir.x, 0.0, dir.z).normalized()
				if flat_dir.length_squared() > 0.001:
					post.basis = Basis.looking_at(flat_dir, Vector3.UP)
			park_root.add_child(post)

	# 2. Glowing Risk-Reward Shortcut Boost Gates
	var boost_mat := StandardMaterial3D.new()
	boost_mat.albedo_color = Color(1.0, 0.86, 0.18)
	boost_mat.emission_enabled = true
	boost_mat.emission = Color(1.0, 0.78, 0.12)
	boost_mat.emission_energy_multiplier = 2.0

	var gate_pillar := CylinderMesh.new()
	gate_pillar.top_radius = 0.18
	gate_pillar.bottom_radius = 0.22
	gate_pillar.height = 4.6

	var gate_bar := BoxMesh.new()
	gate_bar.size = Vector3(6.8, 0.55, 0.45)

	for bg: Dictionary in track_data.boost_gates:
		var gs: float = float(bg["s"])
		var glat: float = float(bg["lateral"])
		var ghw: float = float(bg["half_width"])
		var g_fwd: Vector3 = bg["forward"]
		var fwd_flat := Vector3(g_fwd.x, 0.0, g_fwd.z).normalized()
		var pl: Vector3 = track_data.get_surface_height_and_meta(gs, glat - ghw)["pos"]
		var pr: Vector3 = track_data.get_surface_height_and_meta(gs, glat + ghw)["pos"]
		var pmid: Vector3 = (pl + pr) * 0.5

		for side_p: Vector3 in [pl, pr]:
			var pillar := MeshInstance3D.new()
			pillar.mesh = gate_pillar
			pillar.material_override = boost_mat
			pillar.position = side_p + Vector3(0.0, 2.2, 0.0)
			park_root.add_child(pillar)

		var bar := MeshInstance3D.new()
		bar.mesh = gate_bar
		bar.material_override = boost_mat
		bar.position = pmid + Vector3(0.0, 4.4, 0.0)
		if fwd_flat.length_squared() > 0.001:
			bar.basis = Basis.looking_at(fwd_flat, Vector3.UP)
		park_root.add_child(bar)


static func _build_alpine_scenery(parent: Node3D, track_data: TrackData, theme: String) -> void:
	var scenery_root := Node3D.new()
	scenery_root.name = "AlpineScenery"
	parent.add_child(scenery_root)

	# 1. Ski-lift towers lining the right mountain flank
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.24, 0.28, 0.34)
	steel_mat.metallic = 0.65
	steel_mat.roughness = 0.42

	var tower_mesh := _create_ski_lift_tower_mesh()
	var tower_transforms: Array[Transform3D] = []
	var s: float = 55.0
	while s < track_data.total_length - 40.0:
		var c: Dictionary = track_data.sample_centerline(s)
		var hw: float = float(c["half_width"])
		var c_fwd: Vector3 = c["forward"]
		var fwd_flat := Vector3(c_fwd.x, 0.0, c_fwd.z).normalized()
		var lat: float = hw + 11.5
		var pos: Vector3 = track_data.get_surface_height_and_meta(s, lat)["pos"]
		var basis := Basis.looking_at(fwd_flat, Vector3.UP) if fwd_flat.length_squared() > 0.001 else Basis.IDENTITY
		tower_transforms.append(Transform3D(basis, pos))
		s += 135.0

	if not tower_transforms.is_empty():
		_add_multimesh(scenery_root, "SkiLiftTowers", tower_mesh, steel_mat, tower_transforms)

	# 2. Cozy alpine wooden mountain chalets with warm glowing windows
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.36, 0.22, 0.13)
	wood_mat.roughness = 0.85

	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.88, 0.92, 0.97)
	roof_mat.roughness = 0.72

	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.82, 0.42)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.74, 0.28)
	win_mat.emission_energy_multiplier = 2.6 if theme == "night_floodlight" else 1.25

	var chalet_s_positions: Array[float] = [
		-8.0,
		track_data.total_length * 0.34,
		track_data.total_length * 0.68,
		track_data.total_length + 18.0,
	]
	for idx: int in range(chalet_s_positions.size()):
		var cs: float = chalet_s_positions[idx]
		var c: Dictionary = track_data.sample_centerline(cs)
		var hw: float = float(c["half_width"])
		var side: float = -1.0 if idx % 2 == 0 else 1.0
		var pos: Vector3 = track_data.get_surface_height_and_meta(cs, side * (hw + 14.0))["pos"]
		_spawn_chalet(scenery_root, pos, side, wood_mat, roof_mat, win_mat)


static func _spawn_chalet(
	parent: Node3D,
	pos: Vector3,
	side: float,
	wood_mat: Material,
	roof_mat: Material,
	win_mat: Material
) -> void:
	var chalet := Node3D.new()
	chalet.position = pos
	chalet.rotation.y = deg_to_rad(72.0 if side < 0.0 else -72.0)
	parent.add_child(chalet)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(8.5, 4.6, 6.4)
	body.mesh = bm
	body.material_override = wood_mat
	body.position = Vector3(0.0, 2.2, 0.0)
	chalet.add_child(body)

	var roof := MeshInstance3D.new()
	var rm := PrismMesh.new()
	rm.size = Vector3(9.6, 3.0, 7.6)
	roof.mesh = rm
	roof.material_override = roof_mat
	roof.position = Vector3(0.0, 5.9, 0.0)
	chalet.add_child(roof)

	# Warm glowing chalet windows facing the piste
	var wm := BoxMesh.new()
	wm.size = Vector3(1.5, 1.3, 0.14)
	for wx: float in [-2.2, 0.0, 2.2]:
		var win := MeshInstance3D.new()
		win.mesh = wm
		win.material_override = win_mat
		win.position = Vector3(wx, 2.5, 3.22)
		chalet.add_child(win)


static func _create_ski_lift_tower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Tall tapered steel mast + horizontal crossbeam
	_add_cone(st, Vector3(0.0, 0.0, 0.0), 0.55, 0.28, 12.5, 6, Color(0.26, 0.30, 0.36), Color(0.34, 0.38, 0.44))
	# Crossbar arms left & right
	var beam_l0 := Vector3(-3.2, 11.8, -0.25)
	var beam_r0 := Vector3(3.2, 11.8, -0.25)
	var beam_l1 := Vector3(-3.2, 12.4, -0.25)
	var beam_r1 := Vector3(3.2, 12.4, -0.25)
	var col := Color(0.32, 0.36, 0.42)
	for z_off: float in [0.0, 0.5]:
		var dz := Vector3(0.0, 0.0, z_off)
		st.set_color(col)
		st.add_vertex(beam_l0 + dz)
		st.add_vertex(beam_l1 + dz)
		st.add_vertex(beam_r0 + dz)
		st.add_vertex(beam_r0 + dz)
		st.add_vertex(beam_l1 + dz)
		st.add_vertex(beam_r1 + dz)
	st.generate_normals()
	return st.commit()


static func _build_gates_and_arches(parent: Node3D, track_data: TrackData) -> void:
	var gates_root := Node3D.new()
	gates_root.name = "GatesAndArches"
	parent.add_child(gates_root)

	var accent: Color = track_data.track_def.get("accent_color", Color(0.2, 0.75, 1.0))

	# Start Arch at s = 6.0
	_spawn_arch(gates_root, track_data, 6.0, Color(0.15, 0.85, 0.45), "StartArch")

	# Checkpoint Gates
	for cp: Dictionary in track_data.checkpoints:
		_spawn_checkpoint_gate(gates_root, track_data, float(cp["s"]), accent)

	# Finish Arch at s = total_length
	_spawn_arch(gates_root, track_data, track_data.total_length, Color(1.0, 0.36, 0.14), "FinishArch")


static func _spawn_arch(parent: Node3D, track_data: TrackData, s: float, banner_color: Color, arch_name: String) -> void:
	var c: Dictionary = track_data.sample_centerline(s)
	var hw: float = minf(float(c["half_width"]) * 0.78, 12.5)
	var surf_l: Dictionary = track_data.get_surface_height_and_meta(s, -hw)
	var surf_r: Dictionary = track_data.get_surface_height_and_meta(s, hw)
	var pos_l: Vector3 = surf_l["pos"]
	var pos_r: Vector3 = surf_r["pos"]
	var mid: Vector3 = (pos_l + pos_r) * 0.5
	var span: float = pos_l.distance_to(pos_r)

	var arch := Node3D.new()
	arch.name = arch_name
	parent.add_child(arch)

	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.15, 0.18, 0.24)
	pole_mat.metallic = 0.5
	pole_mat.roughness = 0.4

	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_color = banner_color
	banner_mat.emission_enabled = true
	banner_mat.emission = banner_color
	banner_mat.emission_energy_multiplier = 0.8

	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(0.65, 8.2, 0.65)
	for side_pos: Vector3 in [pos_l, pos_r]:
		var p := MeshInstance3D.new()
		p.mesh = pillar_mesh
		p.material_override = pole_mat
		p.position = side_pos + Vector3(0.0, 4.0, 0.0)
		arch.add_child(p)

	var beam := MeshInstance3D.new()
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(span + 1.0, 1.5, 0.75)
	beam.mesh = beam_mesh
	beam.material_override = banner_mat
	beam.position = mid + Vector3(0.0, 7.6, 0.0)
	var c_fwd: Vector3 = c["forward"]
	var fwd_flat := Vector3(c_fwd.x, 0.0, c_fwd.z).normalized()
	if fwd_flat.length_squared() > 0.001:
		beam.basis = Basis.looking_at(fwd_flat, Vector3.UP)
	arch.add_child(beam)


static func _spawn_checkpoint_gate(parent: Node3D, track_data: TrackData, s: float, accent: Color) -> void:
	var c: Dictionary = track_data.sample_centerline(s)
	var hw: float = float(c["half_width"]) * 0.65
	var flag_mat := StandardMaterial3D.new()
	flag_mat.albedo_color = accent
	flag_mat.emission_enabled = true
	flag_mat.emission = accent
	flag_mat.emission_energy_multiplier = 0.55

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.14
	pole_mesh.bottom_radius = 0.18
	pole_mesh.height = 5.2

	var flag_mesh := BoxMesh.new()
	flag_mesh.size = Vector3(1.5, 1.2, 0.12)

	for side: float in [-1.0, 1.0]:
		var pos: Vector3 = track_data.get_surface_height_and_meta(s, side * hw)["pos"]
		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.material_override = flag_mat
		pole.position = pos + Vector3(0.0, 2.5, 0.0)
		parent.add_child(pole)

		var flag := MeshInstance3D.new()
		flag.mesh = flag_mesh
		flag.material_override = flag_mat
		flag.position = pos + Vector3(-side * 0.8, 4.3, 0.0)
		parent.add_child(flag)


static func _build_floodlights(parent: Node3D, track_data: TrackData) -> void:
	var lights_root := Node3D.new()
	lights_root.name = "Floodlights"
	parent.add_child(lights_root)

	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.14, 0.17, 0.22)
	pole_mat.metallic = 0.6

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.96, 0.85)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.92, 0.74)
	lamp_mat.emission_energy_multiplier = 3.5

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.16
	pole_mesh.bottom_radius = 0.28
	pole_mesh.height = 13.0

	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(2.2, 0.65, 0.9)

	var s: float = 30.0
	var toggle_side: float = 1.0
	while s < track_data.total_length + 30.0:
		var c: Dictionary = track_data.sample_centerline(s)
		var hw: float = float(c["half_width"])
		var pos: Vector3 = track_data.get_surface_height_and_meta(s, toggle_side * (hw + 2.5))["pos"]

		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.material_override = pole_mat
		pole.position = pos + Vector3(0.0, 6.2, 0.0)
		lights_root.add_child(pole)

		var lamp := MeshInstance3D.new()
		lamp.mesh = lamp_mesh
		lamp.material_override = lamp_mat
		lamp.position = pos + Vector3(-toggle_side * 0.8, 12.6, 0.0)
		lights_root.add_child(lamp)

		var omni := OmniLight3D.new()
		omni.light_color = Color(1.0, 0.92, 0.78)
		omni.light_energy = 7.0
		omni.omni_range = 46.0
		omni.omni_attenuation = 1.4
		omni.shadow_enabled = false
		omni.position = pos + Vector3(-toggle_side * 2.5, 11.5, 0.0)
		lights_root.add_child(omni)

		toggle_side = -toggle_side
		s += 78.0


static func _create_pine_tree_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Trunk
	_add_cone(st, Vector3(0.0, 0.0, 0.0), 0.26, 0.16, 1.8, 6, Color(0.28, 0.18, 0.11), Color(0.25, 0.16, 0.10))
	# Three snow-dusted evergreen tiers
	_add_cone(st, Vector3(0.0, 1.3, 0.0), 1.65, 0.12, 2.5, 7, Color(0.09, 0.28, 0.18), Color(0.75, 0.86, 0.90))
	_add_cone(st, Vector3(0.0, 2.9, 0.0), 1.25, 0.08, 2.2, 7, Color(0.11, 0.32, 0.21), Color(0.84, 0.92, 0.96))
	_add_cone(st, Vector3(0.0, 4.4, 0.0), 0.82, 0.02, 2.1, 7, Color(0.14, 0.36, 0.24), Color(0.95, 0.98, 1.0))

	st.generate_normals()
	return st.commit()


static func _create_boulder_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cone(st, Vector3(0.0, -0.3, 0.0), 1.05, 0.72, 1.0, 6, Color(0.26, 0.30, 0.36), Color(0.45, 0.50, 0.56))
	_add_cone(st, Vector3(0.0, 0.7, 0.0), 0.72, 0.12, 0.75, 6, Color(0.46, 0.52, 0.58), Color(0.92, 0.95, 1.0))
	st.generate_normals()
	return st.commit()


static func _create_alpine_massif_mesh(
	seed_val: int,
	rock_color: Color,
	shadow_rock: Color,
	snow_color: Color
) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 4
	noise.frequency = 1.65

	var snow_noise := FastNoiseLite.new()
	snow_noise.seed = seed_val + 131
	snow_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	snow_noise.frequency = 2.6

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# 3 organic summit centers forming a realistic multi-peak alpine ridge massif
	var peaks: Array[Dictionary] = [
		{"x": rng.randf_range(-0.12, 0.12), "z": rng.randf_range(-0.10, 0.10), "h": 1.0, "rx": 0.62, "rz": 0.48},
		{"x": rng.randf_range(-0.42, -0.22), "z": rng.randf_range(-0.18, 0.18), "h": rng.randf_range(0.62, 0.80), "rx": 0.44, "rz": 0.42},
		{"x": rng.randf_range(0.22, 0.44), "z": rng.randf_range(-0.18, 0.18), "h": rng.randf_range(0.55, 0.76), "rx": 0.46, "rz": 0.40},
	]

	var grid_n: int = 21
	var verts: Array[Vector3] = []
	var heights: PackedFloat32Array = PackedFloat32Array()
	verts.resize(grid_n * grid_n)
	heights.resize(grid_n * grid_n)

	for iz: int in range(grid_n):
		var v: float = lerpf(-1.0, 1.0, float(iz) / float(grid_n - 1))
		for ix: int in range(grid_n):
			var u: float = lerpf(-1.0, 1.0, float(ix) / float(grid_n - 1))
			var radial: float = sqrt(u * u + v * v)
			var edge_mask: float = clampf(1.0 - smoothstep(0.58, 0.98, radial), 0.0, 1.0)

			var base_h: float = 0.0
			for pk: Dictionary in peaks:
				var du: float = (u - float(pk["x"])) / float(pk["rx"])
				var dv: float = (v - float(pk["z"])) / float(pk["rz"])
				var d: float = sqrt(du * du + dv * dv)
				# Crisp alpine pyramidal ridge falloff with concave sweeping lower slopes
				var contrib: float = pow(maxf(0.0, 1.0 - d), 1.55) * float(pk["h"])
				base_h = maxf(base_h, contrib)

			# Ridged multifractal carving creates authentic alpine arêtes & couloirs
			var ridge: float = clampf(noise.get_noise_2d(u, v) * 0.5 + 0.5, 0.0, 1.0)
			var h: float = maxf(0.0, (base_h * (0.68 + 0.48 * ridge)) * edge_mask)
			var idx: int = iz * grid_n + ix
			heights[idx] = h
			verts[idx] = Vector3(u * 0.5, h, v * 0.5)

	# Compute organic per-vertex slope & altitude snow/rock coloring
	var cols: Array[Color] = []
	cols.resize(grid_n * grid_n)
	var step_u: float = 1.0 / float(grid_n - 1)
	for iz: int in range(grid_n):
		for ix: int in range(grid_n):
			var idx: int = iz * grid_n + ix
			var h: float = heights[idx]
			var hl: float = heights[iz * grid_n + maxi(ix - 1, 0)]
			var hr: float = heights[iz * grid_n + mini(ix + 1, grid_n - 1)]
			var hu: float = heights[maxi(iz - 1, 0) * grid_n + ix]
			var hd: float = heights[mini(iz + 1, grid_n - 1) * grid_n + ix]
			var slope_grad: float = sqrt(pow((hr - hl) / (2.0 * step_u), 2.0) + pow((hd - hu) / (2.0 * step_u), 2.0))

			var u: float = verts[idx].x * 2.0
			var v: float = verts[idx].z * 2.0
			var sn_var: float = snow_noise.get_noise_2d(u, v) * 0.14
			# Snow sticks naturally to upper ridges, saddles, and gentler slopes; steep cliff faces show granite rock!
			var snow_alt: float = smoothstep(0.24, 0.62, h + sn_var)
			var snow_slope: float = 1.0 - smoothstep(0.95, 1.95, slope_grad)
			var snow_mask: float = clampf(snow_alt * (0.38 + 0.62 * snow_slope) + smoothstep(0.76, 0.96, h) * 0.55, 0.0, 1.0)

			var base_rock: Color = shadow_rock.lerp(rock_color, clampf(h * 1.4, 0.0, 1.0))
			cols[idx] = base_rock.lerp(snow_color, snow_mask)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz: int in range(grid_n - 1):
		for ix: int in range(grid_n - 1):
			var i00: int = iz * grid_n + ix
			var i10: int = iz * grid_n + (ix + 1)
			var i01: int = (iz + 1) * grid_n + ix
			var i11: int = (iz + 1) * grid_n + (ix + 1)

			# Skip completely flat outer corners
			if heights[i00] + heights[i10] + heights[i01] + heights[i11] < 0.002:
				continue

			# Clockwise upward-facing triangles
			st.set_color(cols[i00])
			st.add_vertex(verts[i00])
			st.set_color(cols[i10])
			st.add_vertex(verts[i10])
			st.set_color(cols[i11])
			st.add_vertex(verts[i11])

			st.set_color(cols[i00])
			st.add_vertex(verts[i00])
			st.set_color(cols[i11])
			st.add_vertex(verts[i11])
			st.set_color(cols[i01])
			st.add_vertex(verts[i01])

	st.generate_normals()
	return st.commit()


static func _add_cone(
	st: SurfaceTool,
	base_pos: Vector3,
	r_bottom: float,
	r_top: float,
	height: float,
	sides: int,
	col_bottom: Color,
	col_top: Color
) -> void:
	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var b0 := base_pos + Vector3(cos(a0) * r_bottom, 0.0, sin(a0) * r_bottom)
		var b1 := base_pos + Vector3(cos(a1) * r_bottom, 0.0, sin(a1) * r_bottom)
		var t0 := base_pos + Vector3(cos(a0) * r_top, height, sin(a0) * r_top)
		var t1 := base_pos + Vector3(cos(a1) * r_top, height, sin(a1) * r_top)

		# Godot clockwise outward-facing triangles
		st.set_color(col_bottom)
		st.add_vertex(b0)
		st.set_color(col_bottom)
		st.add_vertex(b1)
		st.set_color(col_top)
		st.add_vertex(t0)

		st.set_color(col_bottom)
		st.add_vertex(b1)
		st.set_color(col_top)
		st.add_vertex(t1)
		st.set_color(col_top)
		st.add_vertex(t0)
