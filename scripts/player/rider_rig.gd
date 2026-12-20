class_name RiderRig
extends Node3D

const THIGH_LEN: float = 0.45
const SHIN_LEN: float = 0.44
const FRONT_ANKLE := Vector3(0.0, 0.22, -0.34)
const BACK_ANKLE := Vector3(0.0, 0.22, 0.34)

var _hips: Node3D = null
var _torso: Node3D = null
var _head: Node3D = null
var _scarf_tail: Node3D = null

var _front_thigh: Node3D = null
var _front_shin: Node3D = null
var _back_thigh: Node3D = null
var _back_shin: Node3D = null

var _front_upper_arm: Node3D = null
var _front_forearm: Node3D = null
var _back_upper_arm: Node3D = null
var _back_forearm: Node3D = null

var _smooth_crouch: float = 0.0
var _smooth_tuck: float = 0.0
var _smooth_grab: float = 0.0
var _smooth_carve: float = 0.0
var _scarf_phase: float = 0.0


func build(jacket_color: Color) -> void:
	var board_mat := StandardMaterial3D.new()
	board_mat.vertex_color_use_as_albedo = true
	board_mat.metallic = 0.28
	board_mat.roughness = 0.22

	var dark_gear_mat := StandardMaterial3D.new()
	dark_gear_mat.albedo_color = Color(0.10, 0.12, 0.16)
	dark_gear_mat.roughness = 0.65

	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.15, 0.18, 0.24)
	pants_mat.roughness = 0.82

	var jacket_mat := StandardMaterial3D.new()
	jacket_mat.albedo_color = jacket_color
	jacket_mat.roughness = 0.56

	var jacket_trim_mat := StandardMaterial3D.new()
	jacket_trim_mat.albedo_color = jacket_color.darkened(0.32)
	jacket_trim_mat.roughness = 0.62

	var pack_mat := StandardMaterial3D.new()
	pack_mat.albedo_color = Color(0.13, 0.15, 0.19)
	pack_mat.roughness = 0.78

	var helmet_mat := StandardMaterial3D.new()
	helmet_mat.albedo_color = Color(0.93, 0.95, 0.98)
	helmet_mat.roughness = 0.26

	var goggle_mat := StandardMaterial3D.new()
	goggle_mat.albedo_color = Color(1.0, 0.52, 0.10)
	goggle_mat.metallic = 0.88
	goggle_mat.roughness = 0.10

	var scarf_mat := StandardMaterial3D.new()
	scarf_mat.albedo_color = jacket_color.lightened(0.28)
	scarf_mat.roughness = 0.85

	# 1. Sculpted Twin-Tip Snowboard with upturned nose & tail rocker
	var board := MeshInstance3D.new()
	board.name = "TwinTipBoard"
	board.mesh = _create_snowboard_mesh(jacket_color)
	board.material_override = board_mat
	add_child(board)

	# 2. Bindings & Snowboard Boots fixed firmly to the board
	_build_binding_and_boot(FRONT_ANKLE, deg_to_rad(18.0), dark_gear_mat, jacket_trim_mat)
	_build_binding_and_boot(BACK_ANKLE, deg_to_rad(-10.0), dark_gear_mat, jacket_trim_mat)

	# 3. Articulated 2-segment legs (thigh + shin with knee pads)
	_front_thigh = _create_limb_segment(0.095, THIGH_LEN, pants_mat)
	_front_shin = _create_limb_segment(0.082, SHIN_LEN, pants_mat)
	_back_thigh = _create_limb_segment(0.095, THIGH_LEN, pants_mat)
	_back_shin = _create_limb_segment(0.082, SHIN_LEN, pants_mat)
	add_child(_front_thigh)
	add_child(_front_shin)
	add_child(_back_thigh)
	add_child(_back_shin)

	# 4. Pelvis / Hips
	_hips = Node3D.new()
	_hips.name = "Hips"
	add_child(_hips)

	var pelvis_mesh := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.26, 0.18, 0.36)
	pelvis_mesh.mesh = pm
	pelvis_mesh.material_override = pants_mat
	_hips.add_child(pelvis_mesh)

	# 5. Torso (Alpine Snowboard Jacket + Freeride Backpack + Scarf)
	_torso = Node3D.new()
	_torso.name = "Torso"
	_torso.position = Vector3(0.0, 0.08, 0.0)
	_hips.add_child(_torso)

	# Lower jacket hem
	var jacket_lower := MeshInstance3D.new()
	var jl_m := BoxMesh.new()
	jl_m.size = Vector3(0.28, 0.26, 0.40)
	jacket_lower.mesh = jl_m
	jacket_lower.material_override = jacket_trim_mat
	jacket_lower.position = Vector3(0.0, 0.14, 0.0)
	_torso.add_child(jacket_lower)

	# Upper chest / shoulders (athletic snowboard jacket silhouette)
	var chest := MeshInstance3D.new()
	var ch_m := BoxMesh.new()
	ch_m.size = Vector3(0.30, 0.36, 0.46)
	chest.mesh = ch_m
	chest.material_override = jacket_mat
	chest.position = Vector3(0.0, 0.40, 0.0)
	_torso.add_child(chest)

	# High collar / neck gaiter
	var collar := MeshInstance3D.new()
	var col_m := CylinderMesh.new()
	col_m.top_radius = 0.115
	col_m.bottom_radius = 0.135
	col_m.height = 0.14
	collar.mesh = col_m
	collar.material_override = dark_gear_mat
	collar.position = Vector3(0.0, 0.62, 0.0)
	_torso.add_child(collar)

	# Freeride Backpack on the rider's back (-X side in regular stance)
	var pack := MeshInstance3D.new()
	var pk_m := BoxMesh.new()
	pk_m.size = Vector3(0.15, 0.38, 0.28)
	pack.mesh = pk_m
	pack.material_override = pack_mat
	pack.position = Vector3(-0.20, 0.38, 0.0)
	_torso.add_child(pack)

	var pack_stripe := MeshInstance3D.new()
	var ps_m := BoxMesh.new()
	ps_m.size = Vector3(0.03, 0.24, 0.10)
	pack_stripe.mesh = ps_m
	pack_stripe.material_override = scarf_mat
	pack_stripe.position = Vector3(-0.27, 0.40, 0.0)
	_torso.add_child(pack_stripe)

	# Dynamic Scarf tail fluttering behind the neck
	_scarf_tail = Node3D.new()
	_scarf_tail.position = Vector3(-0.04, 0.59, 0.08)
	_torso.add_child(_scarf_tail)

	var scarf_mesh := MeshInstance3D.new()
	var sc_m := BoxMesh.new()
	sc_m.size = Vector3(0.06, 0.09, 0.46)
	scarf_mesh.mesh = sc_m
	scarf_mesh.material_override = scarf_mat
	scarf_mesh.position = Vector3(0.0, 0.0, 0.22)
	_scarf_tail.add_child(scarf_mesh)

	# 6. Head, Alpine Helmet & Reflective Ski Goggles (always looking downhill along -Z)
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0.0, 0.76, 0.0)
	_torso.add_child(_head)

	var helmet := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.175
	hm.height = 0.34
	helmet.mesh = hm
	helmet.material_override = helmet_mat
	helmet.position = Vector3(0.0, 0.04, 0.0)
	_head.add_child(helmet)

	var face_mask := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.14
	fm.height = 0.26
	face_mask.mesh = fm
	face_mask.material_override = dark_gear_mat
	face_mask.position = Vector3(0.0, -0.02, -0.03)
	_head.add_child(face_mask)

	var goggles := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.24, 0.095, 0.12)
	goggles.mesh = gm
	goggles.material_override = goggle_mat
	goggles.position = Vector3(0.0, 0.02, -0.14)
	_head.add_child(goggles)

	# 7. Articulated 2-segment arms (upper arm + forearm + alpine glove)
	_front_upper_arm = _create_limb_segment(0.068, 0.30, jacket_mat)
	_front_forearm = _create_limb_segment(0.058, 0.28, jacket_trim_mat, dark_gear_mat)
	_back_upper_arm = _create_limb_segment(0.068, 0.30, jacket_mat)
	_back_forearm = _create_limb_segment(0.058, 0.28, jacket_trim_mat, dark_gear_mat)
	add_child(_front_upper_arm)
	add_child(_front_forearm)
	add_child(_back_upper_arm)
	add_child(_back_forearm)

	update_pose(0.016, 0.0, 0.0, 0.0, 0.0, false, true, 0.0)


func update_pose(
	delta: float,
	carve: float,
	crouch_charge: float,
	landing_squash: float,
	tuck_amount: float,
	grab_held: bool,
	is_grounded: bool,
	speed_ms: float
) -> void:
	var blend: float = minf(1.0, delta * 12.0)
	var target_crouch: float = clampf(crouch_charge * 0.72 + landing_squash * 0.65 + (0.78 if (grab_held and not is_grounded) else 0.0), 0.0, 1.0)
	_smooth_crouch = lerpf(_smooth_crouch, target_crouch, blend)
	_smooth_tuck = lerpf(_smooth_tuck, clampf(tuck_amount, 0.0, 1.0), blend)
	_smooth_grab = lerpf(_smooth_grab, 1.0 if (grab_held and not is_grounded) else 0.0, blend)
	_smooth_carve = lerpf(_smooth_carve, clampf(carve, -1.0, 1.0), blend)

	# Pelvis drops smoothly as knees bend; shifts slightly toward carve edge
	var hip_y: float = lerpf(0.94, 0.60, maxf(_smooth_crouch, _smooth_tuck * 0.55))
	var hip_x: float = _smooth_carve * 0.14 + _smooth_crouch * 0.05
	var hip_pos := Vector3(hip_x, hip_y, 0.0)
	_hips.position = hip_pos
	_hips.rotation = Vector3(0.0, deg_to_rad(14.0), -_smooth_carve * 0.16)

	# Torso bends forward over toeside during tuck, crouch, or Indy grab
	var torso_bend_x: float = _smooth_tuck * 0.34 + _smooth_crouch * 0.28 + _smooth_grab * 0.45
	_torso.rotation = Vector3(-_smooth_tuck * 0.18, deg_to_rad(-16.0) + _smooth_carve * 0.22, -torso_bend_x)

	# Head counter-rotates to keep eyes locked downhill
	_head.rotation = Vector3(torso_bend_x * 0.25, deg_to_rad(2.0) - _smooth_carve * 0.18, torso_bend_x * 0.65)

	# Flutter scarf proportionally to airspeed
	_scarf_phase += delta * (4.0 + speed_ms * 0.55)
	_scarf_tail.rotation = Vector3(
		0.15 + clampf(speed_ms / 40.0, 0.0, 0.55),
		sin(_scarf_phase) * 0.28,
		cos(_scarf_phase * 1.3) * 0.12
	)

	# Solve analytical 2-bone legs so boots stay locked to bindings while knees bend naturally
	var front_hip: Vector3 = hip_pos + Vector3(0.0, -0.05, -0.15)
	var back_hip: Vector3 = hip_pos + Vector3(0.0, -0.05, 0.15)
	_solve_two_bone(front_hip, FRONT_ANKLE, THIGH_LEN, SHIN_LEN, Vector3(0.92, 0.0, -0.38).normalized(), _front_thigh, _front_shin)
	_solve_two_bone(back_hip, BACK_ANKLE, THIGH_LEN, SHIN_LEN, Vector3(0.92, 0.0, 0.38).normalized(), _back_thigh, _back_shin)

	# Solve articulated arms (dynamic balance + aero tuck + authentic Indy Grab down to board edge!)
	var shoulder_base: Vector3 = _torso.global_position if is_inside_tree() else (hip_pos + Vector3(0.0, 0.54, 0.0))
	var shoulder_local: Vector3 = to_local(shoulder_base) if is_inside_tree() else (hip_pos + Vector3(0.0, 0.54, 0.0))
	var torso_up: Vector3 = _torso.basis.y
	var torso_fwd_z: Vector3 = _torso.basis.z
	var f_shoulder: Vector3 = shoulder_local + torso_up * 0.44 - torso_fwd_z * 0.24
	var b_shoulder: Vector3 = shoulder_local + torso_up * 0.44 + torso_fwd_z * 0.24

	# Front hand target: leads downhill & flares out for balance / grabs
	var f_hand_ride := Vector3(0.28 + _smooth_carve * 0.22, hip_y + 0.32 - _smooth_carve * 0.12, -0.56)
	var f_hand_tuck := Vector3(0.16, hip_y + 0.14, -0.34)
	var f_hand_air := Vector3(0.42, hip_y + 0.56, -0.54)
	var f_hand: Vector3 = f_hand_ride.lerp(f_hand_tuck, _smooth_tuck).lerp(f_hand_air, _smooth_grab)

	# Back hand target: counter-balances while carving, reaches down to grab board edge during Indy Grab!
	var b_hand_ride := Vector3(-0.24 + _smooth_carve * 0.18, hip_y + 0.36 + _smooth_carve * 0.14, 0.54)
	var b_hand_tuck := Vector3(0.14, hip_y + 0.16, 0.30)
	var b_hand_grab := Vector3(0.21, 0.12, 0.02)
	var b_hand: Vector3 = b_hand_ride.lerp(b_hand_tuck, _smooth_tuck).lerp(b_hand_grab, _smooth_grab)

	_solve_two_bone(f_shoulder, f_hand, 0.31, 0.29, Vector3(-0.35, -0.4, -0.85).normalized(), _front_upper_arm, _front_forearm)
	_solve_two_bone(b_shoulder, b_hand, 0.31, 0.29, Vector3(-0.45, -0.35, 0.82).normalized(), _back_upper_arm, _back_forearm)


func _solve_two_bone(
	p_root: Vector3,
	p_end: Vector3,
	len_a: float,
	len_b: float,
	bend_hint: Vector3,
	seg_a: Node3D,
	seg_b: Node3D
) -> void:
	var diff: Vector3 = p_end - p_root
	var dist: float = clampf(diff.length(), 0.12, len_a + len_b - 0.015)
	var dir: Vector3 = diff.normalized() if diff.length_squared() > 0.0001 else Vector3.DOWN

	var cos_angle: float = clampf((len_a * len_a + dist * dist - len_b * len_b) / (2.0 * len_a * dist), -1.0, 1.0)
	var along: float = len_a * cos_angle
	var perp_len: float = sqrt(maxf(0.0, len_a * len_a - along * along))

	var bend_dir: Vector3 = (bend_hint - dir * bend_hint.dot(dir))
	if bend_dir.length_squared() < 0.0001:
		bend_dir = Vector3.RIGHT
	else:
		bend_dir = bend_dir.normalized()

	var p_mid: Vector3 = p_root + dir * along + bend_dir * perp_len
	_orient_segment(seg_a, p_root, p_mid)
	_orient_segment(seg_b, p_mid, p_end)


func _orient_segment(node: Node3D, p_from: Vector3, p_to: Vector3) -> void:
	node.position = (p_from + p_to) * 0.5
	var seg_vec: Vector3 = p_from - p_to
	var seg_len: float = seg_vec.length()
	if seg_len < 0.001:
		return
	var y_axis: Vector3 = seg_vec / seg_len
	var ref: Vector3 = Vector3.FORWARD if absf(y_axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x_axis: Vector3 = ref.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	node.basis = Basis(x_axis, y_axis, z_axis)


func _build_binding_and_boot(ankle_pos: Vector3, yaw: float, boot_mat: Material, trim_mat: Material) -> void:
	var mount := Node3D.new()
	mount.position = Vector3(ankle_pos.x, 0.06, ankle_pos.z)
	mount.rotation.y = yaw
	add_child(mount)

	# Binding baseplate
	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.28, 0.04, 0.19)
	plate.mesh = pm
	plate.material_override = trim_mat
	plate.position = Vector3(0.0, 0.02, 0.0)
	mount.add_child(plate)

	# Binding highback
	var hb := MeshInstance3D.new()
	var hbm := BoxMesh.new()
	hbm.size = Vector3(0.04, 0.22, 0.16)
	hb.mesh = hbm
	hb.material_override = trim_mat
	hb.position = Vector3(-0.13, 0.12, 0.0)
	hb.rotation.z = deg_to_rad(10.0)
	mount.add_child(hb)

	# Chunky snowboard boot
	var boot := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.27, 0.20, 0.14)
	boot.mesh = bm
	boot.material_override = boot_mat
	boot.position = Vector3(0.02, 0.12, 0.0)
	mount.add_child(boot)


func _create_limb_segment(radius: float, length: float, mat: Material, end_cap_mat: Material = null) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = length
	cap.radial_segments = 8
	cap.rings = 4
	mi.mesh = cap
	mi.material_override = mat
	root.add_child(mi)

	if end_cap_mat != null:
		var glove := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = radius * 1.18
		gm.height = radius * 2.36
		glove.mesh = gm
		glove.material_override = end_cap_mat
		glove.position = Vector3(0.0, -length * 0.48, 0.0)
		root.add_child(glove)

	return root


func _create_snowboard_mesh(accent: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Profile stations along Z from nose (-0.98) to tail (+0.98): [z, half_width, rocker_y]
	var stations: Array = [
		[-0.98, 0.10, 0.14],
		[-0.86, 0.19, 0.08],
		[-0.65, 0.21, 0.03],
		[0.00, 0.185, 0.025],
		[0.65, 0.21, 0.03],
		[0.86, 0.19, 0.08],
		[0.98, 0.10, 0.14],
	]
	var thickness: float = 0.035

	var deck_col: Color = accent.darkened(0.12)
	var nose_col: Color = Color(0.95, 0.97, 1.0)
	var edge_col: Color = Color(0.10, 0.13, 0.18)

	for i: int in range(stations.size() - 1):
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		var za: float = float(a[0])
		var wa: float = float(a[1])
		var ya: float = float(a[2])
		var zb: float = float(b[0])
		var wb: float = float(b[1])
		var yb: float = float(b[2])

		var col_a: Color = nose_col if i <= 1 else deck_col
		var col_b: Color = nose_col if i == 0 else deck_col

		var tl0 := Vector3(-wa, ya + thickness, za)
		var tr0 := Vector3(wa, ya + thickness, za)
		var tl1 := Vector3(-wb, yb + thickness, zb)
		var tr1 := Vector3(wb, yb + thickness, zb)

		var bl0 := Vector3(-wa, ya, za)
		var br0 := Vector3(wa, ya, za)
		var bl1 := Vector3(-wb, yb, zb)
		var br1 := Vector3(wb, yb, zb)

		# Top deck (clockwise facing +Y)
		_add_quad(st, tl0, tr0, tr1, tl1, col_a, col_b)
		# Bottom base (clockwise facing -Y)
		_add_quad(st, bl0, bl1, br1, br0, edge_col, edge_col)
		# Left & right metallic sidewalls
		_add_quad(st, bl0, tl0, tl1, bl1, edge_col, edge_col)
		_add_quad(st, tr0, br0, br1, tr1, edge_col, edge_col)

	st.generate_normals()
	return st.commit()


func _add_quad(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	c0: Color,
	c1: Color
) -> void:
	st.set_color(c0)
	st.add_vertex(p0)
	st.set_color(c0)
	st.add_vertex(p1)
	st.set_color(c1)
	st.add_vertex(p2)

	st.set_color(c0)
	st.add_vertex(p0)
	st.set_color(c1)
	st.add_vertex(p2)
	st.set_color(c1)
	st.add_vertex(p3)
