extends Node2D

@onready var _train: Node2D = $Train
@onready var _new_game: Button = %NewGameButton
@onready var _quit: Button = %QuitButton


func _ready() -> void:
	GameState.new_game()
	_train.rebuild()
	_new_game.pressed.connect(_on_new_game)
	_quit.pressed.connect(func(): get_tree().quit())
	_new_game.grab_focus()


func _on_new_game() -> void:
	GameState.new_game()
	GameState.change_scene(GameState.JOURNEY_SCENE)
