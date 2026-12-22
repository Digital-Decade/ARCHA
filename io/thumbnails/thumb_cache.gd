class_name ThumbCache
extends RefCounted

signal thumb_ready(file_path: String)

const BASE_THUMB_SIZE: int = 128

var _thumbs: Dictionary = {}


func get_thumb(file_path: String) -> Texture2D:
	return _thumbs.get(file_path) as Texture2D


func store_image(file_path: String, img: Image) -> void:
	if img == null or img.is_empty():
		return
	_thumbs[file_path] = ImageTexture.create_from_image(img)
	thumb_ready.emit(file_path)


func clear() -> void:
	_thumbs.clear()
