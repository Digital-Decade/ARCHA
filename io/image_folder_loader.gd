class_name ImageFolderLoader
extends RefCounted

const SUPPORTED_EXTS: Array[String] = ["png", "jpg", "jpeg", "webp"]


static func list_image_paths(folder_path: String) -> Array[String]:
	var paths: Array[String] = []
	var dir: DirAccess = DirAccess.open(folder_path)
	if dir == null:
		push_warning("Could not open folder: " + folder_path)
		return paths
	for file_name in dir.get_files():
		if SUPPORTED_EXTS.has(file_name.get_extension().to_lower()):
			paths.append(folder_path.path_join(file_name))
	paths.sort()
	return paths


static func load_image(file_path: String, max_side: int = 1024) -> Image:
	var img: Image = Image.load_from_file(file_path)
	if img == null or img.is_empty():
		push_warning("Could not load image: " + file_path)
		return null
	_resize_if_needed(img, max_side)
	return img


static func load_texture(file_path: String, max_side: int = 1024) -> Texture2D:
	var img: Image = load_image(file_path, max_side)
	if img == null:
		return null
	return ImageTexture.create_from_image(img)



static func _resize_if_needed(img: Image, max_side: int) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var longest: int = maxi(w, h)
	if max_side <= 0 or longest <= max_side:
		return
	var scale: float = float(max_side) / float(longest)
	var new_w: int = maxi(1, int(w * scale))
	var new_h: int = maxi(1, int(h * scale))
	img.resize(new_w, new_h, Image.INTERPOLATE_BILINEAR)
