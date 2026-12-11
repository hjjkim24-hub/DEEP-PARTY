extends RefCounted
## 미니게임 목록 (모두 3D · 크라켄과 바다가 무대). 새 미니게임을 만들면 여기에 한 줄 추가하면 보드에서 랜덤으로 나와요.

const LIST := {
	"tentacle_dodge": preload("res://scripts/minigames/tentacle_dodge.gd"),
	"cannon_volley": preload("res://scripts/minigames/cannon_volley.gd"),
	"treasure_dive": preload("res://scripts/minigames/treasure_dive.gd"),
	"chest_shuffle": preload("res://scripts/minigames/chest_shuffle.gd"),
	"tentacle_tug": preload("res://scripts/minigames/tentacle_tug.gd"),
	"powder_keg": preload("res://scripts/minigames/powder_keg.gd"),
	"ink_paint": preload("res://scripts/minigames/ink_paint.gd"),
	"clam_snatch": preload("res://scripts/minigames/clam_snatch.gd"),
	"slippery_deck": preload("res://scripts/minigames/slippery_deck.gd"),
	"mast_climb": preload("res://scripts/minigames/mast_climb.gd"),
	"water_cannon": preload("res://scripts/minigames/water_cannon.gd"),
	# "cave_run" (동굴 탈출): 문제가 많아 2026-12-04 목록에서 뺌 (스크립트는 남겨 둠)
	"tilting_raft": preload("res://scripts/minigames/tilting_raft.gd"),
	"cargo_haul": preload("res://scripts/minigames/cargo_haul.gd"),
	"beach_dig": preload("res://scripts/minigames/beach_dig.gd"),
	"quick_draw": preload("res://scripts/minigames/quick_draw.gd"),
	"captains_orders": preload("res://scripts/minigames/captains_orders.gd"),
	"count_critters": preload("res://scripts/minigames/count_critters.gd"),
	"rum_pour": preload("res://scripts/minigames/rum_pour.gd"),
	"row_race": preload("res://scripts/minigames/row_race.gd"),
	"sea_shanty": preload("res://scripts/minigames/sea_shanty.gd"),
	"sand_castle": preload("res://scripts/minigames/sand_castle.gd"),
	"coconut_catch": preload("res://scripts/minigames/coconut_catch.gd"),
	"flag_grab": preload("res://scripts/minigames/flag_grab.gd"),
}
const NAMES := {
	"tentacle_dodge": "TentacleDodge", "cannon_volley": "CannonVolley",
	"treasure_dive": "TreasureDive", "chest_shuffle": "ChestShuffle",
	"tentacle_tug": "TentacleTug", "powder_keg": "PowderKeg", "ink_paint": "InkPaint", "clam_snatch": "ClamSnatch",
	"slippery_deck": "SlipperyDeck", "mast_climb": "MastClimb", "water_cannon": "WaterCannon", "tilting_raft": "TiltingRaft", "cargo_haul": "CargoHaul", "beach_dig": "BeachDig",
	"quick_draw": "QuickDraw", "captains_orders": "CaptainsOrders", "count_critters": "CountCritters", "rum_pour": "RumPour", "row_race": "RowRace", "sea_shanty": "SeaShanty", "sand_castle": "SandCastle", "coconut_catch": "CoconutCatch", "flag_grab": "FlagGrab",
}


static func ids() -> Array:
	return LIST.keys()


## id 가 "" 이거나 없는 이름이면 랜덤으로 하나
static func pick(id: String, rng: RandomNumberGenerator) -> String:
	if id == "" or not LIST.has(id):
		var keys := LIST.keys()
		return keys[rng.randi() % keys.size()]
	return id


static func create(id: String, rng: RandomNumberGenerator) -> Control:
	id = pick(id, rng)
	var mg: Control = (LIST[id] as GDScript).new()
	mg.name = NAMES[id]
	return mg
