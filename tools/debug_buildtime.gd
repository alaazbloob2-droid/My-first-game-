extends SceneTree
## Times each Battlefield build phase; run with:
## godot --headless --path . --script res://tools/debug_buildtime.gd

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var bf := Battlefield.new()
	root.add_child(bf)
	var t1 := Time.get_ticks_msec()
	bf._build_environment()
	var t2 := Time.get_ticks_msec()
	bf._build_ground()
	var t3 := Time.get_ticks_msec()
	bf._build_settlements()
	var t4 := Time.get_ticks_msec()
	bf._build_trees_and_rocks()
	var t5 := Time.get_ticks_msec()
	bf._build_grid()
	var t6 := Time.get_ticks_msec()
	var samples := 2000
	var ts := Time.get_ticks_msec()
	for i in samples:
		Battlefield.terrain_height(float(i % 2000) - 1000.0, float(i % 1700) - 850.0)
	var t7 := Time.get_ticks_msec()
	print("BTIME env=%d ground=%d settle=%d trees=%d grid=%d terrain_x2000=%d total=%d" % [
		t2 - t1, t3 - t2, t4 - t3, t5 - t4, t6 - t5, t7 - ts, t7 - t0])
	quit(0)
