class_name TrackData
extends RefCounted

const STEP_S: float = 4.0
const START_PAD: float = 36.0
const FINISH_RUNOUT: float = 110.0

var track_def: Dictionary = {}
var total_length: float = 1400.0
var min_s: float = -START_PAD
var max_s: float = 1510.0

var sample_s: PackedFloat32Array = PackedFloat32Array()
var center_points: PackedVector3Array = PackedVector3Array()
var forwards: PackedVector3Array = PackedVector3Array()
var rights: PackedVector3Array = PackedVector3Array()
var half_widths: PackedFloat32Array = PackedFloat32Array()
var banks: PackedFloat32Array = PackedFloat32Array()
# Natural mountainside cross-slope: >0 means mountain rises on right & drops into valley on left; <0 inverse
var mountain_side_slopes: PackedFloat32Array = PackedFloat32Array()

var ice_zones: Array[Dictionary] = []
var kickers: Array[Dictionary] = []
var rails: Array[Dictionary] = []
var boost_gates: Array[Dictionary] = []
var checkpoints: Array[Dictionary] = []
var obstacles: Array[Dictionary] = []

var _terrain_noise: FastNoiseLite = null
var _detail_noise: FastNoiseLite = null


static func generate(def: Dictionary) -> TrackData:
	var data := TrackData.new()
	data.track_def = def
	data.total_length = float(def.get("length", 1400.0))
	data.min_s = -START_PAD
	data.max_s = data.total_length + FINISH_RUNOUT
	data._init_noise()
	data._build_centerline()
	data._build_features()
	return data


func _init_noise() -> void:
	var seed_val: int = int(track_def.get("seed", 1000))

	_terrain_noise = FastNoiseLite.new()
	_terrain_noise.seed = seed_val + 17
	_terrain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_terrain_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_terrain_noise.fractal_octaves = 4
	_terrain_noise.frequency = 0.012

	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = seed_val + 91
	_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_detail_noise.fractal_octaves = 3
	_detail_noise.frequency = 0.045


func _build_centerline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(track_def.get("seed", 1000))

	var base_width: float = float(track_def.get("base_half_width", 18.0))
	var base_slope_rad: float = deg_to_rad(float(track_def.get("base_slope_deg", 16.0)))
	var curve_amp: float = float(track_def.get("curve_amp", 25.0))
	var curve_freq: float = float(track_def.get("curve_freq", 0.009))
	var sec_amp: float = float(track_def.get("secondary_amp", 10.0))
	var sec_freq: float = float(track_def.get("secondary_freq", 0.02))
	var phase_a: float = rng.randf_range(0.0, TAU)
	var phase_b: float = rng.randf_range(0.0, TAU)
	var side_phase: float = rng.randf_range(0.0, TAU)

	var count: int = int(ceil((max_s - min_s) / STEP_S)) + 1
	sample_s.resize(count)
	center_points.resize(count)
	forwards.resize(count)
	rights.resize(count)
	half_widths.resize(count)
	banks.resize(count)
	mountain_side_slopes.resize(count)

	var cur_y: float = 0.0
	for i: int in range(count):
		var s: float = min_s + float(i) * STEP_S
		sample_s[i] = s

		var curve_fade: float = clampf(s / 90.0, 0.0, 1.0)
		if s > total_length:
			curve_fade *= clampf(1.0 - (s - total_length) / FINISH_RUNOUT, 0.15, 1.0)

		var x: float = (
			sin(s * curve_freq + phase_a) * curve_amp
			+ sin(s * sec_freq + phase_b) * sec_amp
		) * curve_fade

		var slope_rad: float = base_slope_rad
		if s < 0.0:
			slope_rad = deg_to_rad(4.0)
		elif s > total_length:
			var runout_t: float = clampf((s - total_length) / FINISH_RUNOUT, 0.0, 1.0)
			slope_rad = lerpf(base_slope_rad * 0.45, deg_to_rad(-2.0), runout_t)
		else:
			var steep_mod: float = sin(s * 0.011 + phase_a) * 0.22 + cos(s * 0.023 + phase_b) * 0.11
			slope_rad = clampf(base_slope_rad * (1.0 + steep_mod), deg_to_rad(8.5), deg_to_rad(26.5))

		if i > 0:
			cur_y -= sin(slope_rad) * STEP_S

		var z: float = -s
		center_points[i] = Vector3(x, cur_y, z)

		var width_mod: float = sin(s * 0.013 + phase_b) * 3.4
		var hw: float = clampf(base_width + width_mod, 13.5, 25.0)
		if s < 30.0 or s > total_length - 25.0:
			hw = maxf(hw, 20.0)
		half_widths[i] = hw

		# Smoothly shifting natural alpine mountain cross-slope (one side rises to peak, other opens to valley)
		var valley_wave: float = sin(s * 0.0036 + side_phase)
		var side_strength: float = 0.38 if str(track_def.get("theme", "")) == "golden_glacier" else 0.30
		mountain_side_slopes[i] = valley_wave * side_strength

	for i: int in range(count):
		var i_prev: int = maxi(i - 1, 0)
		var i_next: int = mini(i + 1, count - 1)
		var fwd: Vector3 = (center_points[i_next] - center_points[i_prev]).normalized()
		var rgt: Vector3 = fwd.cross(Vector3.UP).normalized()
		forwards[i] = fwd
		rights[i] = rgt

		var i_p2: int = maxi(i - 2, 0)
		var i_n2: int = mini(i + 2, count - 1)
		var x_curv: float = center_points[i_n2].x - 2.0 * center_points[i].x + center_points[i_p2].x
		# Natural gentle banking on turns (kept subtle so piste feels like a carved alpine run, not a tube)
		banks[i] = clampf(x_curv * 0.012, -0.09, 0.09)


func _build_features() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(track_def.get("seed", 1000)) + 777

	# 1. Checkpoints every ~200m
	var cp_spacing: float = 200.0
	var cp_s: float = cp_spacing
	var cp_idx: int = 1
	while cp_s < total_length - 90.0:
		var frame: Dictionary = sample_centerline(cp_s)
		checkpoints.append({
			"index": cp_idx,
			"s": cp_s,
			"pos": frame["pos"],
			"forward": frame["forward"],
			"right": frame["right"],
			"half_width": frame["half_width"],
		})
		cp_s += cp_spacing
		cp_idx += 1

	# 2. Ice patches
	var ice_count: int = int(track_def.get("ice_zone_count", 4))
	for i: int in range(ice_count):
		var band_start: float = 95.0 + (total_length - 220.0) * (float(i) + rng.randf_range(0.15, 0.75)) / maxf(float(ice_count), 1.0)
		var zone_len: float = rng.randf_range(44.0, 90.0)
		var frame: Dictionary = sample_centerline(band_start + zone_len * 0.5)
		var hw: float = float(frame["half_width"])
		var lat_hw: float = rng.randf_range(hw * 0.42, hw * 0.78)
		var lat_center: float = rng.randf_range(-(hw - lat_hw), (hw - lat_hw))
		ice_zones.append({
			"s_start": band_start,
			"s_end": band_start + zone_len,
			"lat_center": lat_center,
			"lat_half_width": lat_hw,
		})

	# 3. Kicker jump ramps
	var kicker_count: int = int(track_def.get("kicker_count", 7))
	for i: int in range(kicker_count):
		var s_start: float = 110.0 + (total_length - 240.0) * (float(i) + 0.5) / maxf(float(kicker_count), 1.0)
		s_start += rng.randf_range(-24.0, 24.0)
		var frame: Dictionary = sample_centerline(s_start)
		var hw: float = float(frame["half_width"])
		var k_hw: float = rng.randf_range(3.8, 5.4)
		var k_lat: float = rng.randf_range(-(hw - k_hw - 2.5), (hw - k_hw - 2.5))
		var k_len: float = rng.randf_range(12.5, 17.5)
		var k_height: float = rng.randf_range(2.3, 3.8)
		kickers.append({
			"s_start": s_start,
			"length": k_len,
			"lat_center": k_lat,
			"half_width": k_hw,
			"height": k_height,
		})

	# 3b. Grind Rails & Snowpark Funboxes
	var rail_count: int = int(track_def.get("rail_count", 3))
	for i: int in range(rail_count):
		var s_start: float = 135.0 + (total_length - 270.0) * (float(i) + 0.35) / maxf(float(rail_count), 1.0)
		s_start += rng.randf_range(-18.0, 18.0)
		var r_len: float = rng.randf_range(15.0, 24.0)
		var frame: Dictionary = sample_centerline(s_start + r_len * 0.5)
		var hw: float = float(frame["half_width"])
		var r_lat: float = rng.randf_range(-(hw * 0.58), hw * 0.58)

		# Avoid overlapping kickers directly
		var blocked_rail: bool = false
		for k: Dictionary in kickers:
			if s_start + r_len > float(k["s_start"]) - 14.0 and s_start < float(k["s_start"]) + float(k["length"]) + 20.0:
				if absf(r_lat - float(k["lat_center"])) < float(k["half_width"]) + 4.5:
					blocked_rail = true
					break
		if blocked_rail:
			continue

		var is_box: bool = (str(track_def.get("id", "")) == "alpine_pines") or (i % 2 == 0)
		var r_height: float = 0.85 if is_box else 1.05
		var r_hw: float = 1.20 if is_box else 0.55
		var s_end: float = s_start + r_len
		var p0: Vector3 = get_surface_height_and_meta(s_start, r_lat)["pos"] + Vector3(0.0, r_height, 0.0)
		var p1: Vector3 = get_surface_height_and_meta(s_end, r_lat)["pos"] + Vector3(0.0, r_height, 0.0)
		var p_entry: Vector3 = get_surface_height_and_meta(s_start - 4.2, r_lat)["pos"]
		var span: float = p0.distance_to(p1)
		var dir: Vector3 = (p1 - p0).normalized()
		rails.append({
			"s_start": s_start,
			"s_end": s_end,
			"length": r_len,
			"lat_center": r_lat,
			"half_width": r_hw,
			"height": r_height,
			"kind": "box" if is_box else "rail",
			"p_entry": p_entry,
			"p0": p0,
			"p1": p1,
			"dir": dir,
			"span": span,
		})

	# 3c. Risk-Reward Shortcut Boost Gates (placed on tight inside/edge lines!)
	var shortcut_count: int = int(track_def.get("shortcut_count", 3))
	for i: int in range(shortcut_count):
		var sc_s: float = 170.0 + (total_length - 320.0) * (float(i) + 0.5) / maxf(float(shortcut_count), 1.0)
		var frame: Dictionary = sample_centerline(sc_s)
		var hw: float = float(frame["half_width"])
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var sc_lat: float = side * (hw * 0.78)
		var surf: Dictionary = sample_surface(sc_s, sc_lat)
		boost_gates.append({
			"id": i,
			"s": sc_s,
			"lateral": sc_lat,
			"pos": surf["pos"],
			"forward": frame["forward"],
			"right": frame["right"],
			"half_width": 3.4,
		})

	# 4. Keep the groomed piste 100% free of trees & boulders; place natural obstacles only off-piste
	var obs_count: int = int(track_def.get("obstacle_count", 35))
	for i: int in range(obs_count):
		var s: float = rng.randf_range(60.0, total_length - 50.0)
		var frame: Dictionary = sample_centerline(s)
		var hw: float = float(frame["half_width"])
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		# Always strictly outside the groomed piste (at least 3.8m beyond piste edge)
		var lat: float = side * rng.randf_range(hw + 3.8, hw + 18.0)

		var is_rock: bool = rng.randf() < (0.55 if str(track_def.get("theme", "")) == "golden_glacier" else 0.28)
		var radius: float = rng.randf_range(1.2, 2.0) if is_rock else rng.randf_range(1.0, 1.45)
		var height: float = rng.randf_range(1.6, 2.9) if is_rock else rng.randf_range(6.0, 9.6)
		var surf: Dictionary = sample_surface(s, lat)
		obstacles.append({
			"s": s,
			"lateral": lat,
			"pos": surf["pos"],
			"radius": radius,
			"height": height,
			"kind": "rock" if is_rock else "pine",
		})


func sample_centerline(s: float) -> Dictionary:
	var clamped_s: float = clampf(s, min_s, max_s)
	var f_idx: float = (clamped_s - min_s) / STEP_S
	var i0: int = clampi(int(floor(f_idx)), 0, center_points.size() - 2)
	var i1: int = i0 + 1
	var t: float = clampf(f_idx - float(i0), 0.0, 1.0)

	return {
		"s": clamped_s,
		"pos": center_points[i0].lerp(center_points[i1], t),
		"forward": forwards[i0].lerp(forwards[i1], t).normalized(),
		"right": rights[i0].lerp(rights[i1], t).normalized(),
		"half_width": lerpf(half_widths[i0], half_widths[i1], t),
		"bank": lerpf(banks[i0], banks[i1], t),
		"side_slope": lerpf(mountain_side_slopes[i0], mountain_side_slopes[i1], t),
	}


func get_surface_height_and_meta(s: float, lateral: float) -> Dictionary:
	var c: Dictionary = sample_centerline(s)
	var cpos: Vector3 = c["pos"]
	var rgt: Vector3 = c["right"]
	var hw: float = float(c["half_width"])
	var bank: float = float(c["bank"])
	var side_slope: float = float(c["side_slope"])

	var wx: float = cpos.x + rgt.x * lateral
	var wz: float = cpos.z + rgt.z * lateral

	# Base groomed piste height: gentle cross-fall + subtle organic terrain rollers
	var n_macro: float = _terrain_noise.get_noise_2d(wx, wz)
	var n_detail: float = _detail_noise.get_noise_2d(wx, wz)

	var abs_lat: float = absf(lateral)
	var is_off_piste: bool = abs_lat > hw
	var piste_mask: float = clampf(1.0 - maxf(abs_lat - (hw - 1.8), 0.0) / 3.0, 0.0, 1.0)

	# Keep main groomed piste smooth & rideable, while off-piste opens into a natural alpine mountainside!
	var y: float = cpos.y + lateral * (bank + side_slope * 0.16)
	y += n_macro * lerpf(1.1, 0.75, piste_mask) + n_detail * lerpf(0.55, 0.18, piste_mask)

	if is_off_piste:
		var excess: float = abs_lat - hw
		var side_sign: float = signf(lateral)
		# Asymmetric mountainside:
		# If side_sign aligns with side_slope -> uphill mountain flank (rises into rugged alpine ridge)
		# If side_sign opposes side_slope -> open valley drop-off (falls gently into panoramic valley!)
		var flank_dir: float = side_sign * side_slope
		if flank_dir >= 0.0:
			# Uphill mountain slope rising naturally with organic crags & snow drifts
			var climb_rate: float = 0.22 + absf(flank_dir) * 0.95
			y += excess * climb_rate + pow(minf(excess, 55.0), 1.32) * 0.09
			y += (n_macro * 4.8 + n_detail * 1.4) * clampf(excess / 18.0, 0.0, 1.0)
		else:
			# Open alpine valley side: gentle shoulder lip right at edge, then sweeping downhill vista!
			var shoulder: float = sin(clampf(excess / 7.5, 0.0, 1.0) * PI) * 0.65
			var drop_rate: float = 0.14 + absf(flank_dir) * 0.82
			var drop_excess: float = maxf(excess - 3.5, 0.0)
			y += shoulder - drop_excess * drop_rate - pow(minf(drop_excess, 60.0), 1.18) * 0.06
			y += (n_macro * 3.8 + n_detail * 1.1) * clampf(excess / 16.0, 0.0, 1.0)

	# Check ice zones
	var ice_amount: float = 0.0
	if not is_off_piste:
		for z: Dictionary in ice_zones:
			var s0: float = float(z["s_start"])
			var s1: float = float(z["s_end"])
			if s >= s0 - 6.0 and s <= s1 + 6.0:
				var lc: float = float(z["lat_center"])
				var lhw: float = float(z["lat_half_width"])
				var d_lat: float = absf(lateral - lc)
				if d_lat < lhw + 2.5:
					var fs: float = minf(clampf((s - (s0 - 6.0)) / 6.0, 0.0, 1.0), clampf(((s1 + 6.0) - s) / 6.0, 0.0, 1.0))
					var fl: float = clampf(1.0 - maxf(d_lat - lhw, 0.0) / 2.5, 0.0, 1.0)
					ice_amount = maxf(ice_amount, fs * fl)

	# Check kicker jump ramps
	var kicker_amount: float = 0.0
	var kicker_lip: bool = false
	for k: Dictionary in kickers:
		var ks: float = float(k["s_start"])
		var klen: float = float(k["length"])
		if s >= ks and s <= ks + klen + 2.5:
			var lc: float = float(k["lat_center"])
			var khw: float = float(k["half_width"])
			var d_lat: float = absf(lateral - lc)
			if d_lat < khw + 1.4:
				var lat_blend: float = clampf(1.0 - maxf(d_lat - khw, 0.0) / 1.4, 0.0, 1.0)
				var u: float = (s - ks) / klen
				var h_factor: float = 0.0
				if u <= 1.0:
					h_factor = pow(u, 1.45)
					if u > 0.82:
						kicker_lip = true
				else:
					var drop_u: float = clampf((s - (ks + klen)) / 2.5, 0.0, 1.0)
					h_factor = 1.0 - drop_u
				y += float(k["height"]) * h_factor * lat_blend
				kicker_amount = maxf(kicker_amount, lat_blend * (1.0 if u <= 1.0 else 0.0))

	var world_pos := Vector3(wx, y, wz)
	var surf_type: String = "SNOW"
	if kicker_amount > 0.45:
		surf_type = "KICKER"
	elif is_off_piste:
		surf_type = "OFF_PISTE"
	elif ice_amount > 0.45:
		surf_type = "ICE"

	return {
		"pos": world_pos,
		"y": y,
		"s": s,
		"lateral": lateral,
		"half_width": hw,
		"forward": c["forward"],
		"right": rgt,
		"side_slope": side_slope,
		"ice_amount": ice_amount,
		"kicker_amount": kicker_amount,
		"kicker_lip": kicker_lip,
		"piste_mask": piste_mask,
		"surface_type": surf_type,
	}


func sample_surface(s: float, lateral: float) -> Dictionary:
	var base: Dictionary = get_surface_height_and_meta(s, lateral)
	var p0: Vector3 = base["pos"]
	var p_fwd: Vector3 = get_surface_height_and_meta(s + 0.65, lateral)["pos"]
	var p_rgt: Vector3 = get_surface_height_and_meta(s, lateral + 0.65)["pos"]
	var tangent_f: Vector3 = (p_fwd - p0).normalized()
	var tangent_r: Vector3 = (p_rgt - p0).normalized()
	var normal: Vector3 = tangent_r.cross(tangent_f).normalized()
	if normal.y < 0.0:
		normal = -normal
	base["normal"] = normal
	return base


func project_world_pos(world_pos: Vector3, hint_s: float = 0.0) -> Dictionary:
	var count: int = center_points.size()
	var hint_idx: int = clampi(int((hint_s - min_s) / STEP_S), 0, count - 1)
	var search_start: int = maxi(hint_idx - 14, 0)
	var search_end: int = mini(hint_idx + 18, count - 1)

	var best_idx: int = hint_idx
	var best_dist_sq: float = INF
	for i: int in range(search_start, search_end + 1):
		var dx: float = world_pos.x - center_points[i].x
		var dz: float = world_pos.z - center_points[i].z
		var dsq: float = dx * dx + dz * dz
		if dsq < best_dist_sq:
			best_dist_sq = dsq
			best_idx = i

	var base_s: float = sample_s[best_idx]
	var cpos: Vector3 = center_points[best_idx]
	var fwd_xz := Vector3(forwards[best_idx].x, 0.0, forwards[best_idx].z).normalized()
	var delta_xz := Vector3(world_pos.x - cpos.x, 0.0, world_pos.z - cpos.z)
	var along: float = delta_xz.dot(fwd_xz)
	var refined_s: float = clampf(base_s + along, min_s, max_s)

	var c: Dictionary = sample_centerline(refined_s)
	var c_pos: Vector3 = c["pos"]
	var c_right: Vector3 = c["right"]
	var rgt_xz := Vector3(c_right.x, 0.0, c_right.z).normalized()
	var rel_xz := Vector3(world_pos.x - c_pos.x, 0.0, world_pos.z - c_pos.z)
	var lateral: float = rel_xz.dot(rgt_xz)

	var surf: Dictionary = sample_surface(refined_s, lateral)
	surf["progress"] = clampf(refined_s / total_length, 0.0, 1.0)
	return surf
