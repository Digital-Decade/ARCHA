class_name Comparison
extends RefCounted

var winner_id: String
var loser_id: String
var precision: float = 1.0

static func pair_key(a: String, b: String) -> String:
	return JSON.stringify([a, b] if a < b else [b, a])
