extends Node

func _ready() -> void:
	var scene: PackedScene = load("res://ui/LocaRu/sort_screen.tscn")
	var node: Node = scene.instantiate()
	add_child(node)
