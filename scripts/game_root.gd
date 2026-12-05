extends Control

@onready var _sub_container: SubViewportContainer = $SubViewportContainer
@onready var _main: Main = $SubViewportContainer/SubViewport/Main
@onready var _ui_layer: CanvasLayer = $UILayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_instance_valid(_sub_container):
		_sub_container.process_mode = Node.PROCESS_MODE_PAUSABLE
	if is_instance_valid(_ui_layer):
		_ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_main):
		_main.handle_game_input(event)
