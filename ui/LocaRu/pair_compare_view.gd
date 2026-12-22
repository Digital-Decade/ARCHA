class_name PairCompareView
extends HBoxContainer

signal pair_picked(winner_id: String, loser_id: String)

@onready var _left_btn: TextureButton = $LeftButton
@onready var _right_btn: TextureButton = $RightButton

var _left_id: String = ""
var _right_id: String = ""


func _ready() -> void:
	_left_btn.pressed.connect(_on_left_pressed)
	_right_btn.pressed.connect(_on_right_pressed)


func show_pair(left_id: String, left_tex: Texture2D, right_id: String, right_tex: Texture2D) -> void:
	_left_id = left_id
	_right_id = right_id
	_left_btn.texture_normal = left_tex
	_right_btn.texture_normal = right_tex


func _on_left_pressed() -> void:
	if _left_id != "" and _right_id != "":
		pair_picked.emit(_left_id, _right_id)


func _on_right_pressed() -> void:
	if _left_id != "" and _right_id != "":
		pair_picked.emit(_right_id, _left_id)
