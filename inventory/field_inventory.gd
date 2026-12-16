extends RefCounted

const MAX_CELLS := 4
var pulse_cells := 3
var has_relay_cell := false

func spend_pulse() -> bool:
	if pulse_cells <= 0:
		return false
	pulse_cells -= 1
	return true

func reward() -> void:
	pulse_cells = MAX_CELLS
