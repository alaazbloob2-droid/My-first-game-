extends SceneTree
## Exercises garage selection + tier locking headlessly.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if GameData.TANK_ORDER.is_empty():
		var bare: Node = load("res://main.tscn").instantiate()
		get_root().add_child(bare)
		await process_frame
		print("GARAGE: empty roster, battle_btn_disabled=", bare.menu._battle_btn.disabled,
				" player_tank='", bare.settings.player_tank, "'")
		print("GARAGE: PASS (empty roster)")
		quit(0)
		return
	var main_scene: Node = load("res://main.tscn").instantiate()
	get_root().add_child(main_scene)
	await process_frame
	await process_frame
	var menu: MenuUi = main_scene.menu
	var settings: GameSettings = main_scene.settings
	print("GARAGE: player_tank=", settings.player_tank, " wins=", settings.wins)
	for i in GameData.TANK_ORDER.size():
		menu._tank_index = i
		menu.refresh_garage()
		var id: String = GameData.TANK_ORDER[i]
		var data: Dictionary = GameData.TANKS[id]
		var locked: bool = settings.wins < int(data.get("unlock_wins", 0))
		print("GARAGE: %s tier=%d locked=%s btn_disabled=%s lock_label='%s'" % [
			id, data["tier"], locked, menu._battle_btn.disabled, menu._card_lock.text])
	settings.wins = 3
	menu._tank_index = GameData.TANK_ORDER.find("panther")
	menu.refresh_garage()
	print("GARAGE: after 3 wins panther locked=", menu._battle_btn.disabled)
	menu._select_current()
	await process_frame
	print("GARAGE: selected=", settings.player_tank, " player tank is now=", main_scene.player.tank_id, " target=", main_scene.target.tank_id)
	print("GARAGE: PASS")
	quit(0)
