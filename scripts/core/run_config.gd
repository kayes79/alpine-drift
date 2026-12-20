class_name RunConfig
extends RefCounted

enum SplitLayout {
	VERTICAL,
	HORIZONTAL,
}

enum InputScheme {
	AUTO_1P,
	GAMEPAD_0,
	GAMEPAD_1,
	WASD,
	ARROWS,
}

enum AiDifficulty {
	EASY,
	MEDIUM,
	HARD,
}

var track_id: String = "alpine_pines"
var player_count: int = 1
var split_layout: SplitLayout = SplitLayout.VERTICAL

var p1_input: InputScheme = InputScheme.AUTO_1P
var p2_input: InputScheme = InputScheme.WASD

# Modular toggles (freely combinable in Singleplayer & Split-Screen)
var enable_score_attack: bool = true
var enable_ai_opponents: bool = false
var ai_count: int = 2
var ai_difficulty: AiDifficulty = AiDifficulty.MEDIUM
var enable_ghost: bool = false
var speed_scale: float = 1.0


func duplicate_config() -> RunConfig:
	var copy := RunConfig.new()
	copy.track_id = track_id
	copy.player_count = player_count
	copy.split_layout = split_layout
	copy.p1_input = p1_input
	copy.p2_input = p2_input
	copy.enable_score_attack = enable_score_attack
	copy.enable_ai_opponents = enable_ai_opponents
	copy.ai_count = ai_count
	copy.ai_difficulty = ai_difficulty
	copy.enable_ghost = enable_ghost
	copy.speed_scale = speed_scale
	return copy


static func get_input_label(scheme: InputScheme) -> String:
	match scheme:
		InputScheme.AUTO_1P:
			return "Auto (Gamepad + WASD)"
		InputScheme.GAMEPAD_0:
			return "Gamepad 1"
		InputScheme.GAMEPAD_1:
			return "Gamepad 2"
		InputScheme.WASD:
			return "Tastatur (WASD)"
		InputScheme.ARROWS:
			return "Tastatur (Pfeiltasten)"
	return "Unbekannt"


static func get_difficulty_label(diff: AiDifficulty) -> String:
	match diff:
		AiDifficulty.EASY:
			return "Leicht"
		AiDifficulty.MEDIUM:
			return "Mittel"
		AiDifficulty.HARD:
			return "Schwer"
	return "Mittel"
