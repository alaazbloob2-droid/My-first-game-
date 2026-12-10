extends RefCounted
# savegame.gd - checkpoints, separate base-layout autosave, manual save.

const CHECKPOINT := "user://frontlines_checkpoint.json"
const BASESAVE := "user://frontlines_base.json"

var game: Node = null
var timer := 0.0
const INTERVAL := 180.0

func _init(g: Node) -> void:
	game = g

func tick(dt: float) -> void:
	timer += dt
	if timer >= INTERVAL:
		timer = 0.0
		checkpoint()

func checkpoint() -> void:
	_write(CHECKPOINT)
	game.hud.toast("CHECKPOINT SAVED", Color(0.6, 1.0, 0.7))
	game.audio.sfx("checkpoint", -6.0)

func save_base_only() -> void:
	var data := {"structures": game.structures.serialize()}
	var f := FileAccess.open(BASESAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func load_base_only() -> Dictionary:
	return _read(BASESAVE)

func manual_save() -> void:
	_write(CHECKPOINT)
	game.hud.toast("GAME SAVED", Color(0.6, 1.0, 0.7))
	game.audio.sfx("checkpoint")

func has_checkpoint() -> bool:
	return FileAccess.file_exists(CHECKPOINT)

func load_checkpoint() -> Dictionary:
	return _read(CHECKPOINT)

func _write(path: String) -> void:
	var data := {
		"pos": [game.player.position.x, game.player.position.y, game.player.position.z],
		"coins": game.coins,
		"res": game.resources,
		"ammo_pouch": game.ammo_pouch,
		"inventory": game.inventory,
		"hotbar": game.hotbar,
		"hot_sel": game.hot_sel,
		"owned_guns": game.owned_guns,
		"story_idx": game.story.story_idx,
		"act": game.story.act,
		"day_time": game.day_time,
		"health": game.player.health,
		"armor": game.player.armor,
		"structures": game.structures.serialize(),
		"defenses_research": game.research,
		"side_quests": game.story.side_state,
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}

func apply(data: Dictionary) -> void:
	if data.is_empty():
		return
	game.coins = int(data.get("coins", 0))
	var r: Dictionary = data.get("res", {})
	game.resources = {"materials": int(r.get("materials", 60)), "fuel": int(r.get("fuel", 20)), "ammo": int(r.get("ammo", 120))}
	game.ammo_pouch = data.get("ammo_pouch", {"pistol": 45, "rifle": 90, "rocket": 2, "grenade": 2})
	game.inventory = data.get("inventory", [])
	game.hotbar = data.get("hotbar", [0, 1, -1, -1, -1, -1, -1, -1, -1])
	game.hot_sel = int(data.get("hot_sel", 0))
	game.owned_guns = data.get("owned_guns", ["m9", "m4"])
	game.story.story_idx = int(data.get("story_idx", 0))
	game.story.act = int(data.get("act", 1))
	game.day_time = float(data.get("day_time", 0.3))
	game.player.health = float(data.get("health", 100.0))
	game.player.armor = float(data.get("armor", 0.0))
	game.research = int(data.get("defenses_research", 0))
	game.story.side_state = data.get("side_quests", {})
	if data.has("pos"):
		var p: Array = data["pos"]
		var pos := Vector3(float(p[0]), float(p[1]) + 1.0, float(p[2]))
		if pos.y > game.world.ground_height(pos) - 2.0:
			game.player.position = pos
	if data.has("structures"):
		game.structures.deserialize(data["structures"])
