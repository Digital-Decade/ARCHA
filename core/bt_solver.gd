class_name BtSolver
extends RefCounted

static func solve(
	state: SolverState,
	config: SolverConfig,
	by_id: Dictionary = {}
) -> SolverState:
	var t_start: int = Time.get_ticks_usec()
	if by_id.is_empty():
		by_id = _build_item_map(state.items)
	var active: Array[ItemBelief] = _collect_active_items(by_id, state.comparisons)
	var t_map: int = Time.get_ticks_usec()
	var comps_us: int = 0
	var pull_us: int = 0
	
	for epoch in config.epochs:
		var a: int = Time.get_ticks_usec()
		for comp in state.comparisons:
			_apply_one_comparison(by_id, comp, config)
		var b: int = Time.get_ticks_usec()
		_pull_toward_zero(active, config)
		var c: int = Time.get_ticks_usec()
		comps_us += b - a
		pull_us += c - b
	
	print("map: %.1f ms | comps(%d): %.1f ms | pull(%d): %.1f ms" % [
		(t_map - t_start) / 1000.0,
		state.comparisons.size(),
		comps_us / 1000.0,
		active.size(),
		pull_us / 1000.0,
	])
	
	return state




static func _collect_active_items(by_id: Dictionary, comparisons: Array[Comparison]) -> Array[ItemBelief]:
	var seen: Dictionary = {}
	var active: Array[ItemBelief] = []
	for comp in comparisons:
		var winner: ItemBelief = by_id.get(comp.winner_id) as ItemBelief
		var loser: ItemBelief = by_id.get(comp.loser_id) as ItemBelief
		if winner == null or loser == null:
			continue
		if not seen.has(winner.id):
			seen[winner.id] = true
			active.append(winner)
		if not seen.has(loser.id):
			seen[loser.id] = true
			active.append(loser)
	return active



static func _build_item_map(items: Array[ItemBelief]) -> Dictionary:
	var by_id: Dictionary = {}
	for item in items:
		by_id[item.id] = item
	return by_id


static func _apply_one_comparison(
	by_id: Dictionary,
	comp: Comparison,
	config: SolverConfig
) -> void:
	var winner: ItemBelief = by_id.get(comp.winner_id) as ItemBelief
	var loser: ItemBelief = by_id.get(comp.loser_id) as ItemBelief
	if winner == null or loser == null:
		return
	var prob: float = predict_win_prob(winner.score, loser.score)
	var err: float = pair_error(prob, comp.precision)
	winner.score += config.learning_rate * err
	loser.score -= config.learning_rate * err


static func _pull_toward_zero(items: Array[ItemBelief], config: SolverConfig) -> void:
	for item in items:
		item.score -= config.learning_rate * config.prior_precision * item.score


# Math primitives (pure, easy to read aloud)
static func predict_win_prob(winner_score: float, loser_score: float) -> float:
	var diff: float = winner_score - loser_score
	diff = clampf(diff, -40.0, 40.0)
	return 1.0 / (1.0 + exp(-diff))

static func pair_error(win_prob: float, precision: float) -> float:
	return precision * (1.0 - win_prob)
