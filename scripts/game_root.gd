extends Control

@onready var _main: Main = $SubViewportContainer/SubViewport/Main

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_main):
		_main.handle_game_input(event)
