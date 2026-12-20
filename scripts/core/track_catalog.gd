class_name TrackCatalog
extends RefCounted

static func get_all_tracks() -> Array[Dictionary]:
	return [
		{
			"id": "alpine_pines",
			"name": "Alpine Pines",
			"difficulty": "Einfach",
			"subtitle": "Sonnige Tiefschnee-Abfahrt durch weite Tannenwälder mit sanften Kurven.",
			"length": 1400.0,
			"base_half_width": 18.5,
			"base_slope_deg": 15.0,
			"curve_amp": 24.0,
			"curve_freq": 0.0085,
			"secondary_amp": 10.0,
			"secondary_freq": 0.019,
			"ice_zone_count": 3,
			"kicker_count": 6,
			"rail_count": 2,
			"shortcut_count": 3,
			"obstacle_count": 34,
			"seed": 1042,
			"theme": "day_alpine",
			"accent_color": Color(0.22, 0.72, 0.96),
		},
		{
			"id": "glacier_ridge",
			"name": "Glacier Ridge",
			"difficulty": "Mittel",
			"subtitle": "Steiler Gletscher-Kamm im Abendlicht mit schnellen, rutschigen Eis-Passagen.",
			"length": 1750.0,
			"base_half_width": 15.5,
			"base_slope_deg": 18.5,
			"curve_amp": 33.0,
			"curve_freq": 0.0102,
			"secondary_amp": 14.0,
			"secondary_freq": 0.024,
			"ice_zone_count": 10,
			"kicker_count": 8,
			"rail_count": 4,
			"shortcut_count": 4,
			"obstacle_count": 52,
			"seed": 2718,
			"theme": "golden_glacier",
			"accent_color": Color(0.98, 0.56, 0.24),
		},
		{
			"id": "midnight_park",
			"name": "Midnight Snowpark",
			"difficulty": "Anspruchsvoll",
			"subtitle": "Flutlicht-Nachtabfahrt mit großen Kickern für weite Sprünge & Trick-Combos.",
			"length": 1650.0,
			"base_half_width": 17.5,
			"base_slope_deg": 17.0,
			"curve_amp": 21.0,
			"curve_freq": 0.0092,
			"secondary_amp": 12.0,
			"secondary_freq": 0.021,
			"ice_zone_count": 5,
			"kicker_count": 14,
			"rail_count": 8,
			"shortcut_count": 4,
			"obstacle_count": 30,
			"seed": 3141,
			"theme": "night_floodlight",
			"accent_color": Color(0.68, 0.48, 1.0),
		},
	]


static func get_track(track_id: String) -> Dictionary:
	for track: Dictionary in get_all_tracks():
		if str(track.get("id", "")) == track_id:
			return track
	return get_all_tracks()[0]
