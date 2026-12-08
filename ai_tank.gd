class_name TargetTank
extends Tank
## Enemy tank. v0.1: idle target that sits still for gunnery practice.
## The brain hooks below are ready for the full tactical AI (flanking,
## angling, weak-point aiming) planned for the next milestone.

enum Brain { IDLE, COMBAT }

var brain: int = Brain.IDLE

func think(dt: float) -> void:
	match brain:
		Brain.IDLE:
			throttle_in = 0.0
			steer_in = 0.0
