class_name PairPicker
extends RefCounted

const ANCHOR_SAMPLES: int = 32
const CHALLENGER_SAMPLES: int = 32
const MAX_ANCHOR_ATTEMPTS: int = 8
const SCORE_EPS: float = 0.0001
const EXHAUSTIVE_LIMIT: int = 64


static func build_counts(comparisons: Array[Comparison]) -> Dictionary:
	var counts: Dictionary = {}
	for comp in comparisons:
		counts[comp.winner_id] = int(counts.get(comp.winner_id, 0)) + 1
		counts[comp.loser_id] = int(counts.get(comp.loser_id, 0)) + 1
	return counts


static func pick(
	items: Array[ItemBelief],
	counts: Dictionary,
	skipped: Dictionary
) -> Array[String]:
	if items.size() < 2:
		return []
	for _attempt in MAX_ANCHOR_ATTEMPTS:
		var anchor: ItemBelief = _pick_anchor(items, counts)
		var challenger: ItemBelief = _pick_challenger(anchor, items, counts, skipped)
		if challenger != null:
			if randi() % 2 == 0:
				return [anchor.id, challenger.id]
			return [challenger.id, anchor.id]
	return _fallback_pick(items, skipped)


static func _pick_anchor(items: Array[ItemBelief], counts: Dictionary) -> ItemBelief:
	var n: int = items.size()
	var scan_all: bool = n <= ANCHOR_SAMPLES
	var draws: int = n if scan_all else ANCHOR_SAMPLES
	var best_item: ItemBelief = null
	var best_count: int = 0
	var ties: int = 0
	for i in draws:
		var candidate: ItemBelief = items[i] if scan_all else items[randi() % n]
		var c: int = int(counts.get(candidate.id, 0))
		if best_item == null or c < best_count:
			best_item = candidate
			best_count = c
			ties = 1
		elif c == best_count:
			ties += 1
			if randi() % ties == 0:
				best_item = candidate
	return best_item


static func _pick_challenger(
	anchor: ItemBelief,
	items: Array[ItemBelief],
	counts: Dictionary,
	skipped: Dictionary
) -> ItemBelief:
	var n: int = items.size()
	var scan_all: bool = n <= CHALLENGER_SAMPLES
	var draws: int = n if scan_all else CHALLENGER_SAMPLES
	var best_item: ItemBelief = null
	var best_diff: float = INF
	var best_count: int = 0
	var ties: int = 0
	for i in draws:
		var candidate: ItemBelief = items[i] if scan_all else items[randi() % n]
		if candidate.id == anchor.id:
			continue
		if skipped.has(Comparison.pair_key(anchor.id, candidate.id)):
			continue
		var diff: float = absf(anchor.score - candidate.score)
		var c: int = int(counts.get(candidate.id, 0))
		var closer: bool = diff < best_diff - SCORE_EPS
		var tied_diff: bool = absf(diff - best_diff) <= SCORE_EPS
		var better_count: bool = tied_diff and c < best_count
		if best_item == null or closer or better_count:
			best_item = candidate
			best_diff = diff
			best_count = c
			ties = 1
		elif tied_diff and c == best_count:
			ties += 1
			if randi() % ties == 0:
				best_item = candidate
	return best_item


static func _fallback_pick(
	items: Array[ItemBelief],
	skipped: Dictionary
) -> Array[String]:
	var n: int = items.size()
	if n > EXHAUSTIVE_LIMIT:
		return []
	for i in n:
		for j in range(i + 1, n):
			if not skipped.has(Comparison.pair_key(items[i].id, items[j].id)):
				return [items[i].id, items[j].id]
	return []
