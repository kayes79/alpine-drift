class_name GhostRider
extends Node3D

var _samples: Array = []
var _elapsed: float = 0.0
var _active: bool = false
var _sample_cursor: int = 0


func setup(samples: Array) -> void:
	_samples = samples
	_elapsed = 0.0
	_sample_cursor = 0
	_active = false
	_build_ghost_mesh()
	if not _samples.is_empty():
		_apply_sample(_samples[0])
	else:
		visible = false


func start() -> void:
	if _samples.size() >= 2:
		_active = true
		visible = true


func _process(delta: float) -> void:
	if not _active or _samples.size() < 2:
		return
	_elapsed += delta

	while _sample_cursor < _samples.size() - 2 and float(_samples[_sample_cursor + 1][0]) < _elapsed:
		_sample_cursor += 1

	var a: Array = _samples[_sample_cursor]
	var b: Array = _samples[_sample_cursor + 1]
	var t0: float = float(a[0])
	var t1: float = float(b[0])
	var alpha: float = clampf((_elapsed - t0) / maxf(t1 - t0, 0.001), 0.0, 1.0)

	var pos_a := Vector3(float(a[1]), float(a[2]), float(a[3]))
	var pos_b := Vector3(float(b[1]), float(b[2]), float(b[3]))
	global_position = pos_a.lerp(pos_b, alpha)

	var yaw: float = lerp_angle(float(a[4]), float(b[4]), alpha)
	var roll: float = lerpf(float(a[5]), float(b[5]), alpha)
	rotation = Vector3(0.0, yaw, roll)


func _apply_sample(s: Array) -> void:
	global_position = Vector3(float(s[1]), float(s[2]), float(s[3]))
	rotation = Vector3(0.0, float(s[4]), float(s[5]))


func _build_ghost_mesh() -> void:
	var ghost_mat := StandardMaterial3D.new()
	ghost_mat.albedo_color = Color(0.55, 0.92, 1.0, 0.34)
	ghost_mat.emission_enabled = true
	ghost_mat.emission = Color(0.45, 0.88, 1.0)
	ghost_mat.emission_energy_multiplier = 0.9
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var board := MeshInstance3D.new()
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(0.44, 0.08, 1.85)
	board.mesh = board_mesh
	board.material_override = ghost_mat
	board.position = Vector3(0.0, 0.08, 0.0)
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(board)

	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.28
	body_mesh.height = 1.45
	body.mesh = body_mesh
	body.material_override = ghost_mat
	body.position = Vector3(0.0, 0.98, 0.0)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
