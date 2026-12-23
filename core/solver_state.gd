class_name SolverState
extends RefCounted

var items: Array[ItemBelief] = []
var comparisons: Array[Comparison] = []
var free_energy: float = 0.0
var max_error: float = 0.0
var worst_comparison: Comparison = null
