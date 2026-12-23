class_name BtSolver
extends RefCounted


class ResolvedPairs extends RefCounted:
	var winners: Array[ItemBelief] = []
	var losers: Array[ItemBelief] = []
	var precisions: PackedFloat64Array = PackedFloat64Array()
	var active: Array[ItemBelief] = []


static func solve(
	state: SolverState,
	config: SolverConfig,
	by_id: Dictionary = {}
) -> SolverState:
	var t_start: int = Time.get_ticks_usec()
	if by_id.is_empty():
		by_id = _build_item_map(state.items)
	var resolved: ResolvedPairs = _resolve_pairs(by_id, state.comparisons)
	var t_map: int = Time.get_ticks_usec()
	var comps_us: int = 0
	var pull_us: int = 0

	for _epoch in config.epochs:
		var a: int = Time.get_ticks_usec()
		_apply_all_comparisons(resolved, config)
		var b: int = Time.get_ticks_usec()
		_pull_toward_zero(resolved.active, config)
		var c: int = Time.get_ticks_usec()
		comps_us += b - a
		pull_us += c - b

	print("map: %.1f ms | comps(%d): %.1f ms | pull(%d): %.1f ms" % [
		(t_map - t_start) / 1000.0,
		state.comparisons.size(),
		comps_us / 1000.0,
		resolved.active.size(),
		pull_us / 1000.0,
	])

	return state


static func _resolve_pairs(
	by_id: Dictionary,
	comparisons: Array[Comparison]
) -> ResolvedPairs:
	var resolved: ResolvedPairs = ResolvedPairs.new()
	var seen: Dictionary = {}
	for comp in comparisons:
		var winner: ItemBelief = by_id.get(comp.winner_id) as ItemBelief
		var loser: ItemBelief = by_id.get(comp.loser_id) as ItemBelief
		if winner == null or loser == null:
			continue
		resolved.winners.append(winner)
		resolved.losers.append(loser)
		resolved.precisions.append(comp.precision)
		if not seen.has(winner.id):
			seen[winner.id] = true
			resolved.active.append(winner)
		if not seen.has(loser.id):
			seen[loser.id] = true
			resolved.active.append(loser)
	return resolved


static func _build_item_map(items: Array[ItemBelief]) -> Dictionary:
	var by_id: Dictionary = {}
	for item in items:
		by_id[item.id] = item
	return by_id


static func _apply_all_comparisons(resolved: ResolvedPairs, config: SolverConfig) -> void:
	for i in resolved.winners.size():
		_apply_one_comparison(
			resolved.winners[i],
			resolved.losers[i],
			resolved.precisions[i],
			config
		)


static func _apply_one_comparison(
	winner: ItemBelief,
	loser: ItemBelief,
	precision: float,
	config: SolverConfig
) -> void:
	var prob: float = predict_win_prob(winner.score, loser.score)
	var err: float = pair_error(prob, precision)
	winner.score += config.learning_rate * err
	loser.score -= config.learning_rate * err


static func _pull_toward_zero(items: Array[ItemBelief], config: SolverConfig) -> void:
	var pull_rate: float = config.learning_rate * config.prior_precision
	for item in items:
		item.score -= pull_rate * item.score


# Math primitives (pure, easy to read aloud)
static func predict_win_prob(winner_score: float, loser_score: float) -> float:
	var diff: float = winner_score - loser_score
	diff = clampf(diff, -40.0, 40.0)
	return 1.0 / (1.0 + exp(-diff))


static func pair_error(win_prob: float, precision: float) -> float:
	return precision * (1.0 - win_prob)
