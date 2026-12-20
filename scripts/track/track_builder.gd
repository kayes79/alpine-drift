class_name TrackBuilder
extends RefCounted

const SNOW_SHADER_PATH: String = "res://assets/shaders/alpine_snow.gdshader"


static func build_track_world(parent: Node3D, track_data: TrackData) -> void:
	var theme: String = str(track_data.track_def.get("theme", "day_alpine"))
	_build_environment_and_lights(parent, theme)
	_build_terrain_mesh(parent, track_data, theme)
	_build_distant_mountains(parent, track_data, theme)
	_build_obstacles_and_forest(parent, track_data, theme)
	_build_gates_and_arches(parent, track_data)
	if theme == "night_floodlight":
		_build_floodlights(parent, track_data)


static func _build_environment_and_lights(parent: Node3D, theme: String) -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 360.0
	sun.shadow_bias = 0.06

	match theme:
		"golden_glacier":
			sky_mat.sky_top_color = Color(0.16, 0.28, 0.56)
			sky_mat.sky_horizon_color = Color(0.95, 0.62, 0.42)
			sky_mat.ground_bottom_color = Color(0.24, 0.28, 0.36)
			sky_mat.ground_horizon_color = Color(0.82, 0.58, 0.45)
			sky_mat.sun_angle_max = 18.0
			sun.light_color = Color(1.0, 0.80, 0.60)
			sun.light_energy = 1.65
			sun.rotation_degrees = Vector3(-24.0, 52.0, 0.0)
			env.ambient_light_color = Color(0.55, 0.62, 0.82)
			env.ambient_light_energy = 0.55
			env.fog_light_color = Color(0.84, 0.72, 0.66)
			env.fog_density = 0.0017
		"night_floodlight":
			sky_mat.sky_top_color = Color(0.02, 0.04, 0.11)
			sky_mat.sky_horizon_color = Color(0.07, 0.12, 0.24)
			sky_mat.ground_bottom_color = Color(0.03, 0.05, 0.09)
			sky_mat.ground_horizon_color = Color(0.08, 0.12, 0.22)
			sun.light_color = Color(0.62, 0.76, 1.0)
			sun.light_energy = 0.55
			sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
			env.ambient_light_color = Color(0.18, 0.26, 0.44)
			env.ambient_light_energy = 0.45
			env.fog_light_color = Color(0.07, 0.11, 0.20)
			env.fog_density = 0.0022
		_:
			# Crisp sunlit alpine day
			sky_mat.sky_top_color = Color(0.14, 0.45, 0.88)
			sky_mat.sky_horizon_color = Color(0.68, 0.86, 0.98)
			sky_mat.ground_bottom_color = Color(0.45, 0.56, 0.72)
			sky_mat.ground_horizon_color = Color(0.75, 0.87, 0.97)
			sun.light_color = Color(1.0, 0.97, 0.91)
			sun.light_energy = 1.6
			sun.rotation_degrees = Vector3(-46.0, 32.0, 0.0)
			env.ambient_light_color = Color(0.58, 0.75, 0.96)
			env.ambient_light_energy = 0.62
			env.fog_light_color = Color(0.76, 0.88, 0.98)
			env.fog_density = 0.0014

	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.12
	env.ssao_enabled = true
	env.ssao_intensity = 1.2
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	parent.add_child(world_env)
	parent.add_child(sun)


static func _build_terrain_mesh(parent: Node3D, track_data: TrackData, theme: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Normalized lateral offsets across piste (-1..1) and canyon flanks (-3.2..3.2)
	var lat_factors: PackedFloat32Array = PackedFloat32Array([
		-3.2, -2.5, -1.9, -1.45, -1.15, -1.0, -0.82, -0.62, -0.42, -0.22,
		0.0,
		0.22, 0.42, 0.62, 0.82, 1.0, 1.15, 1.45, 1.9, 2.5, 3.2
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
				snow_mat.set_shader_parameter("snow_color", Color(0.98, 0.94, 0.92))
				snow_mat.set_shader_parameter("deep_snow_color", Color(0.84, 0.82, 0.90))
				snow_mat.set_shader_parameter("ice_color", Color(0.45, 0.78, 0.96))
			"night_floodlight":
				snow_mat.set_shader_parameter("snow_color", Color(0.84, 0.90, 0.98))
				snow_mat.set_shader_parameter("deep_snow_color", Color(0.62, 0.72, 0.88))
				snow_mat.set_shader_parameter("ice_color", Color(0.36, 0.74, 0.98))
				snow_mat.set_shader_parameter("kicker_color", Color(0.20, 0.90, 1.0))

	var terrain := MeshInstance3D.new()
	terrain.name = "SlopeTerrain"
	terrain.mesh = mesh
	terrain.material_override = snow_mat
	parent.add_child(terrain)


static func _build_distant_mountains(parent: Node3D, track_data: TrackData, theme: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(track_data.track_def.get("seed", 1000)) + 404

	var rock_color := Color(0.28, 0.34, 0.44)
	var cap_color := Color(0.92, 0.95, 1.0)
	if theme == "golden_glacier":
		rock_color = Color(0.34, 0.30, 0.36)
		cap_color = Color(0.98, 0.90, 0.84)
	elif theme == "night_floodlight":
		rock_color = Color(0.10, 0.14, 0.24)
		cap_color = Color(0.64, 0.74, 0.88)

	var peak_mesh: ArrayMesh = _create_mountain_peak_mesh(rock_color, cap_color)
	var peak_mat := StandardMaterial3D.new()
	peak_mat.vertex_color_use_as_albedo = true
	peak_mat.roughness = 0.88

	var peak_transforms: Array[Transform3D] = []
	var s: float = -80.0
	while s < track_data.total_length + 340.0:
		var c: Dictionary = track_data.sample_centerline(clampf(s, track_data.min_s, track_data.max_s))
		var cpos: Vector3 = c["pos"]
		for side: int in [-1, 1]:
			var dist: float = rng.randf_range(120.0, 260.0)
			var pos := Vector3(cpos.x + float(side) * dist, cpos.y - 45.0, -s + rng.randf_range(-35.0, 35.0))
			var sx: float = rng.randf_range(55.0, 120.0)
			var sy: float = rng.randf_range(95.0, 220.0)
			var sz: float = rng.randf_range(55.0, 120.0)
			var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(sx, sy, sz))
			peak_transforms.append(Transform3D(basis, pos))
		s += 110.0

	# Dramatic backdrop peaks beyond the finish line
	var end_c: Dictionary = track_data.sample_centerline(track_data.total_length)
	var end_pos: Vector3 = end_c["pos"]
	for i: int in range(-3, 4):
		var pos := Vector3(end_pos.x + float(i) * 115.0, end_pos.y - 70.0, end_pos.z - rng.randf_range(280.0, 420.0))
		var scale_v := Vector3(rng.randf_range(90.0, 150.0), rng.randf_range(160.0, 290.0), rng.randf_range(90.0, 150.0))
		var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(scale_v)
		peak_transforms.append(Transform3D(basis, pos))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = peak_mesh
	mm.instance_count = peak_transforms.size()
	for i: int in range(peak_transforms.size()):
		mm.set_instance_transform(i, peak_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "AlpinePeaks"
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

	# 2. Dense scenic forest & cliffs lining both sides of the piste
	var forest_step: float = 9.0 if theme == "day_alpine" else 13.0
	var s: float = -20.0
	while s < track_data.total_length + 60.0:
		var c: Dictionary = track_data.sample_centerline(s)
		var hw: float = float(c["half_width"])
		for side: int in [-1, 1]:
			var trees_here: int = 3 if theme == "day_alpine" else 2
			for _j: int in range(trees_here):
				var lat: float = float(side) * (hw + rng.randf_range(2.8, hw * 2.0))
				var surf: Dictionary = track_data.get_surface_height_and_meta(s + rng.randf_range(-3.0, 3.0), lat)
				var pos: Vector3 = surf["pos"]
				var rot_y: float = rng.randf_range(0.0, TAU)
				if theme == "golden_glacier" and rng.randf() < 0.45:
					var sc: float = rng.randf_range(1.6, 4.2)
					var b := Basis.from_euler(Vector3(0.0, rot_y, 0.0)).scaled(Vector3(sc, sc * 0.9, sc * 0.85))
					rock_transforms.append(Transform3D(b, pos + Vector3(0.0, sc * 0.25, 0.0)))
				else:
					var h_sc: float = rng.randf_range(0.85, 1.75)
					var w_sc: float = rng.randf_range(0.9, 1.45)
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


static func _create_mountain_peak_mesh(rock_color: Color, cap_color: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cone(st, Vector3(0.0, 0.0, 0.0), 1.0, 0.38, 0.62, 6, rock_color, rock_color.lerp(cap_color, 0.35))
	_add_cone(st, Vector3(0.0, 0.62, 0.0), 0.38, 0.01, 0.38, 6, cap_color.darkened(0.08), cap_color)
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
