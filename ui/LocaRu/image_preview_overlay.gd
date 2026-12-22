class_name ImagePreviewOverlay
extends Control

@onready var _image_rect: TextureRect = %ImageRect
@onready var _info_label: Label = %InfoLabel
@onready var _close_btn: Button = %CloseButton


func _ready() -> void:
	_close_btn.pressed.connect(hide_preview)
	visible = false


func show_item(file_path: String, rank: int, item: ItemBelief) -> void:
	_image_rect.texture = ImageFolderLoader.load_texture(file_path, 0)
	_info_label.text = "#%d | %s | score: %.3f" % [rank, item.id, item.score]
	visible = true


func hide_preview() -> void:
	visible = false
	_image_rect.texture = null
