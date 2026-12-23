extends Node

func _ready() -> void:
	if OS.get_name() == "Android":
		OS.request_permissions()
	var scene: PackedScene = load("res://ui/LocaRu/sort_screen.tscn")
	var node: Node = scene.instantiate()
	add_child(node)
