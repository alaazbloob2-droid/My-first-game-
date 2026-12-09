class_name TargetTank
extends Tank
## AI-driven tank. The tactical brain (AiBrain) ticks at a distance-scaled
## interval; steering inputs, gun targets and weapon state stay live between
## ticks so movement and turret traverse stay smooth.

var brain: AiBrain
var think_interval := 0.3
var _think_acc := 0.0

func configure_ai(world: Battlefield, match_dir: MatchDirector) -> void:
	brain = AiBrain.new()
	brain.setup(self, world, match_dir)
	var d := global_position.length()
	think_interval = clampf(0.22 + d / 4000.0 * 0.5, 0.22, 0.75)

func notify_hit_by(from_pos: Vector3) -> void:
	if brain != null:
		brain.on_hit(from_pos)

func think(dt: float) -> void:
	if not alive:
		throttle_in = 0.0
		steer_in = 0.0
		return
	if brain == null:
		return
	_think_acc += dt
	if _think_acc >= think_interval:
		_think_acc = 0.0
		brain.tick(think_interval)
