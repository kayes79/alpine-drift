extends Node

const MENU_SCENE_PATH: String = "res://scenes/menu.tscn"
const RACE_SCENE_PATH: String = "res://scenes/race.tscn"

var _current_scene: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	show_menu()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: InputEventKey = event
		if k.keycode == KEY_F11 or (k.keycode == KEY_ENTER and k.alt_pressed):
			GameState.toggle_fullscreen()
			get_viewport().set_input_as_handled()


func show_menu() -> void:
	_switch_scene(MENU_SCENE_PATH)


func start_race() -> void:
	_switch_scene(RACE_SCENE_PATH)


func _switch_scene(scene_path: String) -> void:
	if _current_scene != null:
		_current_scene.queue_free()
		_current_scene = null

	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		push_error("Konnte Szene nicht laden: " + scene_path)
		return

	_current_scene = packed.instantiate()
	add_child(_current_scene)

	if _current_scene.has_signal("start_requested"):
		_current_scene.connect("start_requested", start_race)
	if _current_scene.has_signal("return_to_menu_requested"):
		_current_scene.connect("return_to_menu_requested", show_menu)
	if _current_scene.has_signal("restart_requested"):
		_current_scene.connect("restart_requested", start_race)
