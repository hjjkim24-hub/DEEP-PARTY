extends Node3D
## 3D 튜토리얼 보드 세상 (말이 직접 들어가 걷는 바다 밑 보드).
## 전부 코드로 만들어요: 바닥, 칸, 길(돌길·계단·다리), 협곡 위 돌기둥 징검다리, 바위 아치 터널,
## 산호 언덕, 화산 분수, 다시마, 물방울, 빛줄기, 보드판 테두리.
##
## 지도 구조 (위에서 본 모습, 북쪽이 위):
##   가운데 START 광장에서 북·서·동 세 갈래 지름길
##   북→서: 산호 언덕 (계단으로 올라갔다 내려옴)
##   서→남: 바위 아치 터널
##   남→동: 협곡 위 나무다리
##   동→북: 협곡 위 돌기둥 징검다리 (칸 사이가 멀리 떨어짐)
##   골인 없음.
##
## 칸 종류 (kind):
##   plain    일반 칸 — 아무 일도 없음
##   chance   찬스 칸 — 랜덤 찬스 카드 (카드 내용은 나중에)
##   minigame 미니게임 칸 — 가장 많음
##   portal   포탈 칸 — 짝이 되는 반대편 포탈로 이동 (portal_partner())
##   shop     상점 칸 — 옆에 가게 노점 (상품은 나중에)
##   junction 갈림길, start 시작 광장
## 칸 배치는 아래 ROUTES 의 "tiles" 에서 길마다 순서대로 정해요.

const StaticBatcher := preload("res://scripts/world3d/static_batcher.gd")
var prop_boxes: Array[AABB] = []      # 합쳐진 소품들의 자리
const MeshDiet := preload("res://scripts/world3d/mesh_diet.gd")
const FloorShader := preload("res://shaders/sea_floor.gdshader")
const SandAlbedo := preload("res://textures/seabed/sand_albedo.png")
const SandNormal := preload("res://textures/seabed/sand_normal.png")
const StoneAlbedo := preload("res://textures/seabed/stone_albedo.png")
const StoneNormal := preload("res://textures/seabed/stone_normal.png")
const StructShader := preload("res://shaders/structure.gdshader")
const RockAlbedo := preload("res://textures/seabed/rock_albedo.png")
const RockNormal := preload("res://textures/seabed/rock_normal.png")
const TileShader := preload("res://shaders/tile_top.gdshader")
const KelpShader := preload("res://shaders/kelp3d.gdshader")
const RayShader := preload("res://shaders/light_ray.gdshader")
const PortalShader := preload("res://shaders/portal_top.gdshader")
const MeshKit := preload("res://scripts/world3d/mesh_kit.gd")
const ReefKit := preload("res://scripts/world3d/reef_kit.gd")
const SeagrassShader := preload("res://shaders/seagrass3d.gdshader")
const FishShader := preload("res://shaders/fish3d.gdshader")
const AnemoneShader := preload("res://shaders/anemone3d.gdshader")
const RockShader := preload("res://shaders/reef_rock.gdshader")
const BrainShader := preload("res://shaders/brain_coral.gdshader")
const SkyShader := preload("res://shaders/underwater_sky.gdshader")
const FAN_TEX := preload("res://textures/decor/sea_fan.png")
const KrakenArmShader := preload("res://shaders/kraken_arm.gdshader")
const KRAKEN_SKIN := preload("res://textures/kraken/skin.png")   ## 런웨이로 만든 문어 살갗 (2026-12-08)
const KrakenBodyShader := preload("res://shaders/kraken_body.gdshader")
const KrakenEyeShader := preload("res://shaders/kraken_eye.gdshader")
const KrakenAuraShader := preload("res://shaders/kraken_aura.gdshader")
const KRAKEN_BODY := preload("res://models/kraken_body.obj")
const DangerShader := preload("res://shaders/danger_mark.gdshader")
const ICONS := {
	"plain": preload("res://textures/tiles/icon_plain.png"),
	"chance": preload("res://textures/tiles/icon_chance.png"),
	"minigame": preload("res://textures/tiles/icon_minigame.png"),
	"portal": preload("res://textures/tiles/icon_portal.png"),
	"shop": preload("res://textures/tiles/icon_shop.png"),
	"junction": preload("res://textures/tiles/icon_arrows.png"),
	"start": preload("res://textures/tiles/icon_start.png"),
	"coin_plus": preload("res://textures/tiles/icon_coin_plus.png"),
	"coin_minus": preload("res://textures/tiles/icon_coin_minus.png"),
	"treasure": preload("res://textures/tiles/icon_treasure.png"),
	"supply": preload("res://textures/tiles/icon_supply.png"),
	"urchin": preload("res://textures/tiles/icon_urchin.png"),
	"whirlpool": preload("res://textures/tiles/icon_whirlpool.png"),
	"heal": preload("res://textures/tiles/icon_heal.png"),
	"boss": preload("res://textures/tiles/icon_boss.png"),
	"kraken_chest": preload("res://textures/tiles/icon_kraken_chest.png"),
	"cannon": preload("res://textures/tiles/icon_cannon.png"),
	"harpoon": preload("res://textures/tiles/icon_harpoon.png"),
	"eel": preload("res://textures/tiles/icon_eel.png"),
	"pearl": preload("res://textures/tiles/icon_pearl_clam.png"),
	"auction": preload("res://textures/tiles/icon_auction.png"),
	"cargo": preload("res://textures/tiles/icon_cargo.png"),
	"helm": preload("res://textures/tiles/icon_helm.png"),
	"powder": preload("res://textures/tiles/icon_powder.png"),
	"surgeon": preload("res://textures/tiles/icon_surgeon.png"),
	"wave": preload("res://textures/tiles/icon_wave.png"),         ## 해변 레이스: 큰 파도 (상대를 뒤로)
	"rope": preload("res://textures/tiles/icon_rope.png"),         ## 해변 레이스: 밧줄 (상대 한 번 쉬기)
	"current": preload("res://textures/tiles/icon_current.png"),   ## 해변 레이스: 해류 (앞으로)
	"goal": preload("res://textures/tiles/icon_goal.png"),         ## 해변 레이스: 도착
	"gate_tide": preload("res://textures/tiles/icon_gate_tide.png"),       ## 관문: 썰물 바위다리 (4 이상)
	"gate_cliff": preload("res://textures/tiles/icon_gate_cliff.png"),
	"statue_blue": preload("res://textures/tiles/icon_statue_blue.png"),   ## 파란 석상: 6 칸 앞으로
	"statue_red": preload("res://textures/tiles/icon_statue_red.png"),     ## 빨간 석상: 6 칸 뒤로     ## 관문: 갈매기 절벽 (짝수)
	"gate_stairs": preload("res://textures/tiles/icon_gate_stairs.png"),   ## 관문: 등대 계단 (6 이상)
	"duel": preload("res://textures/tiles/icon_duel.png"),                 ## 모래성 대결
	"gull": preload("res://textures/tiles/icon_gull.png"),                 ## 갈매기 택시 (꼴찌를 1등 뒤로)
	"storm": preload("res://textures/tiles/icon_storm.png"),               ## 태풍 (모두 자리 섞기)
	"undertow": preload("res://textures/tiles/icon_undertow.png"),         ## 이안류 (나 3칸 뒤로)
	"coconut": preload("res://textures/tiles/icon_coconut.png"),           ## 코코넛 나무: 주사위 수만큼 동전
	"tailwind": preload("res://textures/tiles/icon_tailwind.png"),         ## 순풍 깃발: 3칸 앞으로
	"gull_thief": preload("res://textures/tiles/icon_gull.png"),           ## 갈매기 도둑: 내 동전 5 → 꼴찌
	"banana": preload("res://textures/tiles/icon_banana.png"),             ## 바나나 껍질: 앞뒤 6칸에 몰래 숨김
	"bluff": preload("res://textures/tiles/icon_bluff.png"),               ## 눈치 게임: 모두 몰래 1~5
	"rps": preload("res://textures/tiles/icon_rps.png"),                   ## 해적 가위바위보: 밟은 사람 대 나머지
	"pact": preload("res://textures/tiles/icon_pact.png"),                 ## 해적의 맹세: 나누기 · 독차지
	"trap": preload("res://textures/tiles/icon_trap.png"),       ## 카드 그림 (칸 아님)
	"jelly": preload("res://textures/tiles/icon_jelly.png"),     ## 카드 그림 (칸 아님)
}
const BORDER_TEX := preload("res://textures/tiles/icon_border.png")
const CHANCE_CARD_TEX := preload("res://textures/ui/cards/chance_back.png")   ## 칸 위에 떠 있는 찬스 표지판 (남색 · 금박 나침반 카드 뒷면)
const TILE_COLORS := {
	"plain": Color(0.6, 0.6, 0.54), "chance": Color(0.98, 0.72, 0.2), "minigame": Color(0.26, 0.58, 0.9),
	"portal": Color(0.58, 0.38, 0.92), "shop": Color(0.1, 0.6, 0.52),   ## 상점: 바다 유리 청록
	"junction": Color(0.8, 0.82, 0.77), "start": Color(0.5, 0.64, 0.62),
	"coin_plus": Color(0.16, 0.38, 0.86), "coin_minus": Color(0.86, 0.3, 0.32),
	"treasure": Color(0.96, 0.74, 0.22), "supply": Color(0.62, 0.44, 0.26), "urchin": Color(0.48, 0.2, 0.52),
	"whirlpool": Color(0.16, 0.48, 0.78), "heal": Color(0.36, 0.8, 0.74), "boss": Color(0.3, 0.06, 0.12),
	"kraken_chest": Color(0.07, 0.32, 0.26),   ## 깊은 바다 초록 + 금빛 그림
	"cannon": Color(0.3, 0.33, 0.4),
	"harpoon": Color(0.6, 0.17, 0.15),
	"eel": Color(0.16, 0.2, 0.42),   ## 짙은 남색 + 노란 번개
	"pearl": Color(0.93, 0.6, 0.76),  ## 진주 조개: 분홍 진주빛
	"auction": Color(0.5, 0.09, 0.17), ## 경매: 짙은 자줏빛 붉은색 + 금빛 망치
	"cargo": Color(0.46, 0.28, 0.12),  ## 화물칸: 참나무 갈색 + 크림색 상자
	"helm": Color(0.1, 0.29, 0.44),    ## 조타륜: 짙은 바다 파랑 + 금빛 바퀴
	"powder": Color(0.36, 0.11, 0.07), ## 화약고: 그을린 검붉은색 + 불꽃빛 화약통
	"surgeon": Color(0.1, 0.36, 0.3),  ## 선의실: 약병 유리 초록 + 크림색 약병 · 붕대
	"wave": Color(0.12, 0.34, 0.6),    ## 큰 파도: 짙은 바다 파랑 + 흰 물보라
	"rope": Color(0.5, 0.36, 0.2),     ## 밧줄: 마른 삼베 갈색 + 크림색 밧줄
	"current": Color(0.08, 0.5, 0.52), ## 해류: 얕은 바다 청록 + 흰 물결
	"goal": Color(0.12, 0.12, 0.12),   ## 도착: 먹색 + 흰 체크 깃발
	"gate_tide": Color(0.34, 0.36, 0.38), "gate_cliff": Color(0.44, 0.36, 0.28), "gate_stairs": Color(0.56, 0.14, 0.12),   ## 관문: 돌 · 절벽 · 등대 빨강
	"duel": Color(0.78, 0.6, 0.32),    ## 모래성: 모래색
	"statue_blue": Color(0.12, 0.3, 0.62), "statue_red": Color(0.6, 0.14, 0.1),   ## 석상: 청금석 파랑 · 붉은 사암
	"gull": Color(0.36, 0.56, 0.74),   ## 갈매기: 하늘색
	"storm": Color(0.22, 0.2, 0.34),   ## 태풍: 먹구름 보라
	"undertow": Color(0.06, 0.26, 0.4),## 이안류: 깊은 바다
	"coconut": Color(0.36, 0.42, 0.16),    ## 코코넛 나무: 야자잎 올리브 초록
	"tailwind": Color(0.18, 0.46, 0.62),   ## 순풍 깃발: 맑은 하늘 파랑
	"gull_thief": Color(0.42, 0.44, 0.5),  ## 갈매기 도둑: 회색 깃털
	"banana": Color(0.72, 0.5, 0.06),      ## 바나나 껍질: 잘 익은 바나나 노랑
	"bluff": Color(0.42, 0.2, 0.46),       ## 눈치 게임: 자주
	"rps": Color(0.13, 0.26, 0.34),        ## 해적 가위바위보: 밤바다 남색
	"pact": Color(0.44, 0.13, 0.09),       ## 해적의 맹세: 핏빛 밀랍
}
const INK_COLORS := {
	"plain": Color(0.7, 0.7, 0.63), "chance": Color(1.0, 0.98, 0.9), "minigame": Color(0.95, 0.98, 1.0),
	"portal": Color(1, 1, 1), "shop": Color(0.96, 1.0, 0.97),
	"junction": Color(0.84, 0.63, 0.2), "start": Color(0.84, 0.63, 0.2),
	"coin_plus": Color(1.0, 0.86, 0.4), "coin_minus": Color(1, 1, 1),
	"treasure": Color(1.0, 0.98, 0.9), "supply": Color(1.0, 0.93, 0.8), "urchin": Color(1.0, 0.9, 1.0),
	"whirlpool": Color(0.9, 0.98, 1.0), "heal": Color(1, 1, 1), "boss": Color(1.0, 0.82, 0.3),
	"kraken_chest": Color(1.0, 0.8, 0.32),
	"cannon": Color(1.0, 0.76, 0.42),
	"harpoon": Color(1.0, 0.93, 0.86),
	"eel": Color(1.0, 0.88, 0.25),
	"pearl": Color(1.0, 0.99, 0.97),
	"auction": Color(1.0, 0.8, 0.36),
	"cargo": Color(1.0, 0.9, 0.7),
	"helm": Color(1.0, 0.8, 0.36),
	"powder": Color(1.0, 0.7, 0.32),
	"surgeon": Color(1.0, 0.95, 0.84),
	"wave": Color(0.95, 0.98, 1.0),
	"rope": Color(1.0, 0.92, 0.76),
	"current": Color(0.92, 1.0, 0.98),
	"goal": Color(1.0, 1.0, 1.0),
	"gate_tide": Color(0.96, 0.96, 0.92), "gate_cliff": Color(1.0, 0.95, 0.86), "gate_stairs": Color(1.0, 0.95, 0.9),
	"duel": Color(1.0, 0.98, 0.92), "gull": Color(1.0, 1.0, 1.0), "storm": Color(0.9, 0.88, 1.0), "undertow": Color(0.88, 0.97, 1.0),
	"statue_blue": Color(0.9, 0.96, 1.0), "statue_red": Color(1.0, 0.92, 0.88),
	"coconut": Color(1.0, 0.96, 0.84), "tailwind": Color(0.96, 1.0, 1.0), "gull_thief": Color(1.0, 1.0, 1.0),
	"banana": Color(1.0, 0.98, 0.88), "bluff": Color(1.0, 0.95, 1.0),
	"rps": Color(1.0, 0.96, 0.88), "pact": Color(1.0, 0.86, 0.5),
}
## 범례 순서 + 화면에 보일 이름 (번역 키)
const KIND_ORDER := ["plain", "chance", "minigame", "portal", "shop"]
const KIND_NAMES := {
	"plain": "Plain", "chance": "Chance", "minigame": "Minigame", "portal": "Portal", "shop": "Shop",
	"coin_plus": "Lucky +5", "coin_minus": "Trap -5",
	"treasure": "Treasure", "supply": "Supply Crate", "urchin": "Sea Urchin", "whirlpool": "Whirlpool",
	"heal": "Air Bubble", "boss": "Kraken's Lair", "kraken_chest": "Kraken's Chest", "cannon": "Cannon",
	"harpoon": "Harpoon", "eel": "Electric Eel", "pearl": "Pearl Clam", "auction": "Auction",
	"cargo": "Cargo Hold", "helm": "Ship's Wheel", "powder": "Powder Magazine",
	"surgeon": "Ship's Surgeon",
	"wave": "Big Wave", "rope": "Rope Snare", "current": "Sea Current", "goal": "Finish",
	"gate_tide": "Tide Bridge", "gate_cliff": "Gull Cliff", "gate_stairs": "Lighthouse Steps", "duel": "Sandcastle Duel",
	"gull": "Gull Taxi", "storm": "Typhoon", "undertow": "Undertow",
	"statue_blue": "Blue Statue", "statue_red": "Red Statue",
	"coconut": "Coconut Tree", "tailwind": "Tailwind Flag", "gull_thief": "Gull Thief",
	"banana": "Banana Peel", "bluff": "Mind Game",
	"rps": "Pirate Rock Paper Scissors", "pact": "Pirate's Oath",
}
## 협동 원정 범례 순서
const COOP_KIND_ORDER := ["plain", "treasure", "supply", "heal", "shop", "urchin", "whirlpool", "boss"]

const BoardMaps := preload("res://scripts/world3d/board_maps.gd")
const PalmKit := preload("res://scripts/world3d/palm_kit.gd")
const IslandShader := preload("res://shaders/island_ground.gdshader")
const OceanShader := preload("res://shaders/ocean.gdshader")
const WATER_Y := -0.45          ## 물 위 섬: 바다 수면 높이
var bridges: Array = []          ## 흔들다리들: {a, b, sway(Node3D), axis, pivot}
const SkyShip := preload("res://scripts/world3d/sky_ship.gd")
const STEP := 0.5             ## 바닥 격자 간격
const TILE := 2.2
const TILE_H := 0.45
const PLAZA := 6.0

## 어떤 맵을 만들지 (add_child 전에 정함): "tutorial" / "sunken_island"
var map_id := "tutorial"
var cfg: Dictionary = {}
var surface := false          ## 물 위 섬 (하늘 · 바다) — 아니면 물속 판
var island := Vector2.ZERO    ## 물 위 섬: 땅 반 크기
var kraken_scale := 10.0
## 깔끔한 판의 산호 색: 바랜 산호 · 주황 · 청록 · 모래 네 가지로만 (원색이 섞이면 어지러움)
const CORAL_TIDY := [Color(0.88, 0.5, 0.44), Color(0.9, 0.64, 0.42), Color(0.45, 0.7, 0.66), Color(0.84, 0.77, 0.62)]
var tile_size := TILE           ## 칸 한 변 길이 (맵마다 다를 수 있음)
var tidy := false               ## 깔끔한 판: 잔소품 · 받침 장식 줄임
var link_w := 1.0               ## 칸 사이 길(돌길 · 계단 · 다리) 폭 배율
var kraken_awake_y := 15.0     ## 깨어났을 때 몸 높이 (맵마다 크기에 맞춤)
var half_w := 28.0            ## 판 가로 반
var half_d := 24.0            ## 판 세로 반
var spacing := 3.4
var start_pos := Vector3.ZERO
var plateaus: Array = []
var chasms: Array = []
var blobs: Array = []            ## 물 위 섬 모양: 겹친 타원 덩어리들 {c, r, rot} (없으면 둥근 네모)
var rivers: Array = []           ## 개울: {pts (Vector2 배열), w, mouth (바다 쪽 끝에서 넓어지는 정도)}
var bays: Array = []
var statues := {}                ## 석상 칸 번호 → {node, eyes (눈 MeshInstance 둘), eye_mat, lights, color}
const STATUE_GAP := 4.7          ## 칸 가운데에서 석상까지
const STATUE_H := 4.8            ## 석상 키 (받침 빼고)
const STATUE_W := 1.7            ## 석상 굵기 배율 (어깨 너비 ≈ 2.3 m)             ## 물 위 섬 해안을 파고든 만 (타원) {c, r, rot}
var volcanoes: Array = []
var arches: Array = []
var zoom_max := 4.5           ## 카메라가 가장 멀리 (보드 전체)
var overview := Vector3(0, 0, 1.5)
var overview_zoom := 3.4

var ship = null               ## 크라켄의 배 (SUNKEN ISLAND 에만). on_ship = 지금 배 위에서 노는 중
var on_ship := false
var view_center := Vector3.ZERO   ## 카메라를 끌 수 있는 범위의 가운데 (배 위에선 배 가운데)
var _island_nodes: Array = []
var _island_view := {}
var _we: WorldEnvironment
var spaces: Array = []        ## {pos: Vector3 (칸 윗면 가운데), kind, links: Array[int], yaw}
var start_index := 0
var _rng := RandomNumberGenerator.new()
var _mats := {}
var _blocked: Array = []      ## 장식을 놓지 않을 자리 [Vector2 중심, 반지름]
var _blocked_grid := {}
var _spinners: Array = []     ## 빙글빙글 도는 찬스 카드 {node, base_y, phase}
var occluders: Array = []       ## [노드, 자리] 야자수 · 덤불 (돌아가는 카메라 앞을 가리면 잠깐 숨김)
var coin_badges := {}          ## 칸 → 칸 위에 떠서 도는 동전 (행운 · 함정 칸 표시)
var _portal_fx: Array = []    ## 포탈 고리 {node, mat, light, phase}
var _critters: Array = []     ## 큰 원을 그리며 헤엄치는 바다거북 · 가오리
var _rotors: Array = []       ## 빙글빙글 도는 것 [Node3D, 속도] (등대 불빛 …)
## 등대 (결승 연출에서 불을 켬)
var lh_lamp: OmniLight3D = null
var lh_glass: StandardMaterial3D = null
var lh_beam: ShaderMaterial = null
var lh_rotor: Array = []
var lh_top := Vector3.INF
var _glows: Array = []        ## 깜빡이며 빛나는 재질 [재질, 기본 세기, 위상]
var _jellies: Array = []      ## 해파리 {node, base, phase}
var _meshes := {}
var _time := 0.0
var _grid := {}               ## 칸 빨리 찾기: 칸 좌표 → 칸 번호들
var _link_grid := {}          ## 길 빨리 찾기: 칸 좌표 → [a, b] 목록
const GRID := 8.0


const BoardPrep := preload("res://scripts/world3d/board_prep.gd")
var _prep = null


## 맵 설정값 읽기 (땅 모양 · 크기 …)
func load_cfg() -> void:
	cfg = BoardMaps.get_map(map_id)
	surface = bool(cfg.get("surface", false))
	island = cfg.get("island", Vector2.ZERO)
	kraken_scale = float(cfg.get("kraken_scale", KRAKEN_SCALE))
	kraken_awake_y = float(cfg.get("kraken_awake_y", KRAKEN_AWAKE_Y))
	tidy = bool(cfg.get("tidy", false))
	tile_size = float(cfg.get("tile", TILE))
	link_w = float(cfg.get("link_w", 1.0))
	half_w = cfg["half"].x
	half_d = cfg["half"].y
	spacing = cfg["spacing"]
	start_pos = cfg["start"]
	plateaus = cfg["plateaus"]
	chasms = cfg["chasms"]
	blobs = cfg.get("blobs", [])
	rivers = cfg.get("rivers", [])
	bays = cfg.get("bays", [])
	volcanoes = cfg["volcanoes"]
	arches = cfg["arches"]
	zoom_max = cfg["zoom_max"]
	overview = cfg["overview"]
	overview_zoom = cfg["overview_zoom"]


func _ready() -> void:
	_rng.seed = 7
	load_cfg()
	_prep = BoardPrep.take(map_id)      # 땅 · 풀 · 석상 · 바깥 바닥 (불러오는 화면에서 미리 계산해 둔 것)
	_build_spaces()
	_build_grids()
	if surface:
		_environment_surface()
	else:
		_environment()
	_floor()
	if not surface:
		_board_rim()
	_tiles()
	_connectors()
	if surface and not rivers.is_empty():
		_rivers()
	_statues()
	_landmarks()
	_tile_props()
	_decor()
	if surface:
		_palms()
		_outer_sea()
	else:
		_effects()
		_outer_seabed()
		_sea_life()
	if surface:
		_strip_caustics(self)   # 물 위라 물속 빛 무늬 없음 (배는 따로)
	if map_id == "sunken_island":
		_build_ship()
	# 움직이지 않는 장식은 합쳐서 그리기 호출 줄이기 (렉 원인 1순위)
	_light_budget(self)
	if kraken_root and OS.get_environment("NO_DIET") == "":
		kraken_show(false)
	if OS.get_environment("NO_DIET") == "":
		MeshDiet.apply(self)
	if OS.get_environment("NO_BATCH") != "":
		return
	var t0 := Time.get_ticks_msec()
	var r := StaticBatcher.batch(self, [self, ship] if ship else [self])
	prop_boxes = r["boxes"]
	r["boxes"] = prop_boxes.size()
	print("BATCH island ", r, " ", Time.get_ticks_msec() - t0, "ms")
	if ship:
		t0 = Time.get_ticks_msec()
		r = StaticBatcher.batch(ship, [self, ship])
		r.erase("boxes")
		print("BATCH ship ", r, " ", Time.get_ticks_msec() - t0, "ms")


# ── 칸 배치 ──────────────────────────────────────────────────
func _catmull(pts: Array, per: int) -> Array:
	var out := []
	var p := [pts[0]] + pts + [pts[pts.size() - 1]]
	for i in range(1, p.size() - 2):
		var p0: Vector3 = p[i - 1]
		var p1: Vector3 = p[i]
		var p2: Vector3 = p[i + 1]
		var p3: Vector3 = p[i + 2]
		for s in per:
			var t := float(s) / per
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[pts.size() - 1])
	return out


func _node_at(p: Vector3, kind: String, yaw: float) -> int:
	for i in spaces.size():
		var q: Vector3 = spaces[i]["base"]
		if Vector2(q.x - p.x, q.z - p.z).length() < 0.5:
			return i
	spaces.append({"base": p, "kind": kind, "links": [], "next": [], "yaw": yaw, "bridge": false})
	return spaces.size() - 1


func _build_spaces() -> void:
	_node_at(start_pos, "start", 0.0)
	var fill: Array = cfg["fill"]
	var routes: Array = cfg["routes"]
	for ri in routes.size():
		var r: Dictionary = routes[ri]
		var style: String = r.get("style", "")
		var rough := style == "rough"
		var wig: float = r.get("wiggle", 0.0)
		var kinds: Array = r.get("tiles", [])
		var k := 0
		var curve := _catmull(r["pts"], 24)
		var cum := [0.0]
		for i in range(1, curve.size()):
			var a: Vector3 = curve[i - 1]
			var b: Vector3 = curve[i]
			cum.append(cum[i - 1] + Vector2(b.x - a.x, b.z - a.z).length())
		var total: float = cum[cum.size() - 1]
		var sp: float = r.get("spacing", spacing)
		var n := maxi(1, int(round(total / sp)))
		var ids := []
		for j in n + 1:
			var d := total * j / n
			if rough and j != 0 and j != n:
				d += (_hash(ri, j, 1) - 0.5) * 0.9      # 험한 길은 간격도 들쭉날쭉
			var idx := 0
			while idx < cum.size() - 2 and cum[idx + 1] < d:
				idx += 1
			var seg_len: float = maxf(cum[idx + 1] - cum[idx], 0.0001)
			var f: float = (d - cum[idx]) / seg_len
			var p: Vector3 = (curve[idx] as Vector3).lerp(curve[idx + 1], f)
			var dir: Vector3 = (curve[mini(idx + 1, curve.size() - 1)] as Vector3) - (curve[idx] as Vector3)
			var yaw := atan2(dir.x, dir.z)
			if j == 0:
				p = r["pts"][0]
			elif j == n:
				p = r["pts"][r["pts"].size() - 1]
			elif Vector2(p.x - start_pos.x, p.z - start_pos.z).length() < PLAZA * 0.5 + 1.9:
				continue
			else:
				# 길 모양 흔들기 (구불구불 · 험한 길)
				var side := Vector3(dir.z, 0, -dir.x).normalized()
				var off := 0.0
				var dy := 0.0
				if wig > 0.0:
					off = wig * sin(j * 1.9 + ri)
				if rough:
					off = (_hash(ri, j, 2) - 0.5) * 1.4
					dy = _hash(ri, j, 3) * 1.1 - 0.2
					yaw += (_hash(ri, j, 4) - 0.5) * 0.7
				p += side * off + Vector3(0, dy, 0)
			# 배 갑판 위 칸은 갑판 높이에 딱 맞춤 (곡선이 살짝 출렁여도)
			if r.get("deck", false) and j != 0 and j != n:
				var dh := 0.0
				for q in r["pts"]:
					dh = maxf(dh, (q as Vector3).y)
				if p.y > dh - 0.8:
					p.y = dh
			var kind := "space"
			if j != 0 and j != n:
				if k < kinds.size():
					kind = kinds[k]
				elif r.has("fill"):
					var rf: Array = r["fill"]
					kind = rf[k % rf.size()]
				else:
					kind = fill[(k + ri * 3) % fill.size()]
				k += 1
			elif j == n and r.has("end"):
				kind = r["end"]
			var id := _node_at(p, kind, yaw)
			if r.get("bridge", false):
				spaces[id]["bridge"] = true
			if r.get("pier", false) and j != 0 and j != n:
				spaces[id]["pier"] = true      # 바다 위 나무 잔교 (널판 받침 · 말뚝)
			if r.get("deck", false) and p.y > 1.0:
				spaces[id]["deck"] = true
			if rough and j != 0 and j != n:
				spaces[id]["rough"] = true
			ids.append(id)
		for j in ids.size() - 1:
			var a: int = ids[j]
			var b: int = ids[j + 1]
			if not spaces[a]["links"].has(b):
				spaces[a]["links"].append(b)
				spaces[b]["links"].append(a)
			if not spaces[a]["next"].has(b):
				spaces[a]["next"].append(b)      # 한 방향 길 (협동 원정: route 순서대로만 앞으로)
	for sp in spaces:
		if sp["kind"] == "space":
			sp["kind"] = "junction" if sp["links"].size() > 2 else "plain"
		if sp["kind"] != "start" and sp["kind"] != "boss" and sp["links"].size() > 2:
			sp["kind"] = "junction"
			sp["yaw"] = 0.0
		var top_h: float = PLAZA * 0.0 + (0.5 if sp["kind"] == "start" else TILE_H)
		sp["pos"] = (sp["base"] as Vector3) + Vector3(0, top_h, 0)
	# 맵이 정해 둔 특별 칸 (가장 가까운 평범한 칸을 바꿈)
	var pairs := {}
	for sp_def in cfg["specials"]:
		var at: Vector2 = sp_def["at"]
		var best := -1
		var bd := INF
		for i in spaces.size():
			var kd: String = spaces[i]["kind"]
			if kd == "start" or kd == "junction" or kd == "goal" or spaces[i].has("special"):
				continue
			var b: Vector3 = spaces[i]["base"]
			var d := Vector2(b.x - at.x, b.z - at.y).length()
			if d < bd:
				bd = d
				best = i
		if best >= 0:
			spaces[best]["kind"] = sp_def["kind"]
			spaces[best]["special"] = true
			if sp_def.has("pair"):
				if not pairs.has(sp_def["pair"]):
					pairs[sp_def["pair"]] = []
				pairs[sp_def["pair"]].append(best)
	_extra_shops(int(cfg.get("extra_shops", 0)))
	_fix_eels()
	for k in pairs:
		var pr: Array = pairs[k]
		if pr.size() == 2:
			spaces[pr[0]]["partner"] = pr[1]
			spaces[pr[1]]["partner"] = pr[0]
	# 짝이 안 정해진 포탈은 나온 순서대로 둘씩 짝
	var loose := []
	for i in spaces_of_kind("portal"):
		if not spaces[i].has("partner"):
			loose.append(i)
	for i in range(0, loose.size() - 1, 2):
		spaces[loose[i]]["partner"] = loose[i + 1]
		spaces[loose[i + 1]]["partner"] = loose[i]


## 늘 같은 값이 나오는 0~1 난수 (맵 모양이 매번 같도록)
func _hash(a: int, b: int, k: int) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233 + k * 37.719) * 43758.5453, 1.0)


# ── 높이 ─────────────────────────────────────────────────────
func _noise2(x: float, z: float) -> float:
	return sin(x * 0.31 + sin(z * 0.17) * 1.3) * 0.5 + sin(z * 0.27 + sin(x * 0.21) * 1.7) * 0.5


func natural_height(x: float, z: float) -> float:
	if surface:
		return _island_height(x, z)
	if absf(x) > half_w + 1.4 or absf(z) > half_d + 1.4:
		return outer_height(x, z)    # 판 테두리 바깥 해저 (바깥 볼거리가 뜨지 않게)
	var h := _noise2(x, z) * 0.35 + sin(x * 0.9 + z * 0.4) * 0.05
	# 언덕 · 섬
	for pl in plateaus:
		var c: Vector2 = pl["c"]
		var r: Vector2 = pl["r"]
		var pd := Vector2((x - c.x) / r.x, (z - c.y) / r.y).length()
		pd += _noise2(x * 2.0, z * 2.0) * 0.06
		h += float(pl["h"]) * smoothstep(1.08, 0.92, pd)
	# 협곡
	for ch in chasms:
		var cc: Vector2 = ch["c"]
		var rr: Vector2 = ch["r"]
		var cd := Vector2((x - cc.x) / rr.x, (z - cc.y) / rr.y).length() + (_noise2(x * 0.8, z * 0.8) if surface else _noise2(x * 2.3, z * 2.3)) * 0.07
		h -= float(ch["depth"]) * smoothstep(1.05, 0.8, cd)
	# 화산
	for v in volcanoes:
		var at: Vector2 = v["at"]
		var vr: float = v["r"]
		var vd := Vector2(x - at.x, z - at.y).length()
		h += pow(clampf(1.0 - vd / vr, 0.0, 1.0), 1.3) * float(v["h"]) - exp(-pow(vd / (vr * 0.21), 2.0)) * float(v["h"]) * 0.64
	return h


## 물 위 섬 땅: 둥근 네모 섬 (해안선은 들쭉날쭉). 안은 거의 평평한 풀밭, 해안 4m 는 모래사장으로 내려가 물에 잠김
func coast_dist(x: float, z: float) -> float:
	if not blobs.is_empty():
		return _blob_coast(x, z)
	var cr := 6.0
	var q := Vector2(absf(x), absf(z)) - (island - Vector2(cr, cr))
	var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - cr
	return d + (_noise2(x * 0.35, z * 0.35) - 0.5) * 2.2 + sin(x * 0.31 + z * 0.17) * 0.5


## 자연스러운 섬: 기울어진 타원 덩어리들을 부드럽게 이어 붙이고, 큰 굽이 · 잔 굽이로 해안선을 들쭉날쭉하게
func _blob_coast(x: float, z: float) -> float:
	var d := 1e9
	for b in blobs:
		var r: Vector2 = b["r"]
		var sd := (_ell_pd(x, z, b) - 1.0) * minf(r.x, r.y)
		if d > 1e8:
			d = sd
		else:
			var hh := maxf(6.0 - absf(d - sd), 0.0) / 6.0
			d = minf(d, sd) - hh * hh * 6.0 * 0.25
	d += (_noise2(x * 0.12, z * 0.12) - 0.5) * 3.0 + (_noise2(x * 0.4 + 7.0, z * 0.4) - 0.5) * 1.2
	for b in bays:
		var br: Vector2 = b["r"]
		d = maxf(d, -(_ell_pd(x, z, b) - 1.0) * minf(br.x, br.y) + (_noise2(x * 0.3, z * 0.3) - 0.5) * 1.5)
	return d


## 기울어진 타원 안에서의 거리 비율 (1 이 가장자리). rot = 타원 긴 축이 x 축에서 돈 각도
func _ell_pd(x: float, z: float, e: Dictionary) -> float:
	var c: Vector2 = e["c"]
	var r: Vector2 = e["r"]
	var dx := x - c.x
	var dz := z - c.y
	var rot := float(e.get("rot", 0.0))
	if rot != 0.0:
		var cs := cos(-rot)
		var sn := sin(-rot)
		var lx := dx * cs - dz * sn
		dz = dx * sn + dz * cs
		dx = lx
	return Vector2(dx / r.x, dz / r.y).length()


## 개울이 땅을 파낸 깊이 (가운데 줄기에서 가까울수록 깊게)
func river_cut(x: float, z: float) -> float:
	var cut := 0.0
	for rv in rivers:
		var nd := _river_near(rv["pts"], Vector2(x, z))
		var w := river_width(rv, nd.y)
		var shore := smoothstep(-1.0, -7.0, coast_dist(x, z))      # 바닷가에 가까울수록 얕게
		cut = maxf(cut, lerpf(0.12, 0.75, shore) * smoothstep(w * 0.5 + 1.8, w * 0.5 - 0.4, nd.x))
	return cut


## 개울 폭: 바다 쪽 끝(마지막 3 할)에서 하구처럼 넓어짐
func river_width(rv: Dictionary, frac: float) -> float:
	var w := float(rv.get("w", 2.4))
	return w * (1.0 + float(rv.get("mouth", 0.0)) * smoothstep(0.7, 1.0, frac))


## 개울 가운데 줄기까지 거리(x)와 줄기를 따라 간 비율(y, 0 = 샘 · 1 = 바다)
func _river_near(pts: Array, p: Vector2) -> Vector2:
	var total := 0.0
	for i in pts.size() - 1:
		total += (pts[i] as Vector2).distance_to(pts[i + 1])
	var best := INF
	var best_s := 0.0
	var acc := 0.0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var dd := p.distance_to(a + ab * t)
		if dd < best:
			best = dd
			best_s = acc + ab.length() * t
		acc += ab.length()
	return Vector2(best, best_s / maxf(total, 0.001))


func _river_dist(pts: Array, p: Vector2) -> float:
	var best := INF
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


func over_river(x: float, z: float) -> bool:
	for rv in rivers:
		var nd := _river_near(rv["pts"], Vector2(x, z))
		if nd.x < river_width(rv, nd.y) * 0.5 + 0.6:
			return true
	return false


func _island_height(x: float, z: float) -> float:
	var d := coast_dist(x, z)
	var land := 0.05 + (_noise2(x * 0.7, z * 0.7) - 0.5) * 0.14
	var h := land
	if d > -4.5:
		h = lerpf(land, WATER_Y - 0.35, smoothstep(-4.5, 0.4, d))     # 모래사장 → 물가
	if d > 0.4:
		h = WATER_Y - 0.35 - (d - 0.4) * 0.55                            # 물속으로 완만히
	for pl in plateaus:
		# 계단식 단은 굴곡을 크게 (바닥 격자 0.5m 보다 잔 굴곡이면 절벽이 뾰족한 톱니로 깨짐)
		var pd := _ell_pd(x, z, pl) + (_noise2(x * 0.55, z * 0.55) * 0.05 if pl.has("edge") else _noise2(x * 2.0, z * 2.0) * 0.06)
		if pl.has("rot"):
			pd += (_noise2(x * 0.17 + 3.0, z * 0.17) - 0.5) * 0.07      # 절벽 줄이 자로 잰 듯하지 않게 크게 굽이침
		if pl.has("edge"):
			# 계단식 단: 가장자리가 짧고 가파른 바위 절벽 (edge = 반지름에 대한 절벽 폭 비율)
			var e := float(pl["edge"])
			h += float(pl["h"]) * smoothstep(1.0 + e, 1.0 - e, pd)
		else:
			h += float(pl["h"]) * smoothstep(1.15, 0.75, pd)
	h -= chasm_cut(x, z)
	if not rivers.is_empty():
		h -= river_cut(x, z)
	return h


## 협곡이 땅을 파낸 깊이 (단 위 협곡도 그 단 높이 기준으로)
func chasm_cut(x: float, z: float) -> float:
	var cut := 0.0
	for ch in chasms:
		var cc: Vector2 = ch["c"]
		var rr: Vector2 = ch["r"]
		var cd := Vector2((x - cc.x) / rr.x, (z - cc.y) / rr.y).length() + (_noise2(x * 0.8, z * 0.8) if surface else _noise2(x * 2.3, z * 2.3)) * 0.07
		cut += float(ch["depth"]) * smoothstep(1.05, 0.8, cd)
	return cut


## 물 위 섬에서 풀밭이 될 정도 (해안에서 떨어질수록)
func grass_weight(x: float, z: float) -> float:
	return smoothstep(-4.0, -7.0, coast_dist(x, z))


func _in_chasm(x: float, z: float) -> bool:
	if surface:
		return chasm_cut(x, z) > 1.5
	return natural_height(x, z) < -1.5


func ground_height(x: float, z: float) -> float:
	var h := natural_height(x, z)
	if (h < -1.5 and not surface) or (surface and chasm_cut(x, z) > 1.5):
		return h
	# 칸 근처는 칸 높이에 맞춰 평평하게, 칸 사이 길은 두 칸 높이를 잇는 경사로로 땅을 깎거나 돋움
	# (그래서 계단이 언덕에 박혀 있는 것처럼 자연스럽게 놓임). 배 갑판 위 칸은 제외
	var best_w := 0.0
	var target := 0.0
	for i in _near(x, z):
		var sp: Dictionary = spaces[i]
		if sp.get("deck", false) or sp.get("pier", false):
			continue      # 배 갑판 · 바다 위 잔교 칸은 땅을 안 돋움
		var b: Vector3 = sp["base"]
		var r := PLAZA * 0.75 if sp["kind"] == "start" else 2.4
		var d := Vector2(x - b.x, z - b.z).length()
		if d < r * 1.6:
			var w := smoothstep(r * 1.6, r * 0.7, d)
			if w > best_w:
				best_w = w
				target = b.y - 0.05
	for pair in _near_links(x, z):
		var sa: Dictionary = spaces[pair[0]]
		var sb: Dictionary = spaces[pair[1]]
		if sa.get("deck", false) or sb.get("deck", false):
			continue
		var a: Vector3 = sa["base"]
		var b: Vector3 = sb["base"]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := clampf(Vector2(x - a.x, z - a.z).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var d := Vector2(x - a.x, z - a.z).distance_to(ab * t)
		var ty := lerpf(a.y, b.y, t) - 0.08
		# 깎아 내는 곳은 넓게 (계단이 언덕 속으로 파고듦), 메우는 곳은 좁게 (둑이 툭 튀어나오지 않게)
		var reach := 2.6 if ty < h else 1.7
		if d < reach:
			var w := smoothstep(reach, 0.85, d)
			if w > best_w:
				best_w = w
				target = ty
	return lerpf(h, target, best_w)


## 칸 · 길을 칸 좌표로 나눠 둠 (넓은 맵에서도 빠르게)
func _build_grids() -> void:
	_grid.clear()
	_link_grid.clear()
	for i in spaces.size():
		var b: Vector3 = spaces[i]["base"]
		var key := Vector2i(floori(b.x / GRID), floori(b.z / GRID))
		if not _grid.has(key):
			_grid[key] = []
		_grid[key].append(i)
		for j in spaces[i]["links"]:
			if j < i:
				continue
			var a2 := Vector2(b.x, b.z)
			var bb: Vector3 = spaces[j]["base"]
			var b2 := Vector2(bb.x, bb.z)
			var lo := Vector2i(floori(minf(a2.x, b2.x) / GRID), floori(minf(a2.y, b2.y) / GRID))
			var hi := Vector2i(floori(maxf(a2.x, b2.x) / GRID), floori(maxf(a2.y, b2.y) / GRID))
			for gx in range(lo.x, hi.x + 1):
				for gz in range(lo.y, hi.y + 1):
					var k2 := Vector2i(gx, gz)
					if not _link_grid.has(k2):
						_link_grid[k2] = []
					_link_grid[k2].append([i, j])


## (x, z) 근처(이웃 칸 좌표 포함) 칸 번호들
func _near(x: float, z: float) -> Array:
	var out := []
	var cx := floori(x / GRID)
	var cz := floori(z / GRID)
	for gx in range(cx - 1, cx + 2):
		for gz in range(cz - 1, cz + 2):
			var k := Vector2i(gx, gz)
			if _grid.has(k):
				out.append_array(_grid[k])
	return out


func _near_links(x: float, z: float) -> Array:
	var out := []
	var cx := floori(x / GRID)
	var cz := floori(z / GRID)
	for gx in range(cx - 1, cx + 2):
		for gz in range(cz - 1, cz + 2):
			var k := Vector2i(gx, gz)
			if _link_grid.has(k):
				out.append_array(_link_grid[k])
	return out


## (x, z) 에서 가장 가까운 길 위의 점과 그 길 방향 [Vector2 점, Vector2 방향]
func _path_point(x: float, z: float) -> Array:
	var best := Vector2(x, z)
	var bdir := Vector2(0, 1)
	var bd := INF
	for pair in _near_links(x, z):
		var a: Vector3 = spaces[pair[0]]["base"]
		var b: Vector3 = spaces[pair[1]]["base"]
		var a2 := Vector2(a.x, a.z)
		var ab := Vector2(b.x, b.z) - a2
		var t := clampf((Vector2(x, z) - a2).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var q := a2 + ab * t
		var d := q.distance_to(Vector2(x, z))
		if d < bd:
			bd = d
			best = q
			bdir = ab.normalized()
	return [best, bdir]


# ── 재질 ─────────────────────────────────────────────────────
func _mat(c: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f" % [c.to_html(), rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	# 매끈하지 않은 재질(돌 · 회벽 · 나무)은 풍화된 표면 결을 입힘 (세 방향에서 — UV 없는 도형에도 고르게)
	if rough >= 0.6 and metal < 0.5 and c.a >= 1.0:
		m.albedo_texture = StoneAlbedo
		m.normal_enabled = true
		m.normal_texture = StoneNormal
		m.normal_scale = 0.9
		m.uv1_triplanar = true
		m.uv1_triplanar_sharpness = 4.0
		m.uv1_scale = Vector3.ONE * 0.4
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m


## 구조물 · 장식품 재질 (shaders/structure.gdshader): 돌 결 + 종류별 무늬 + 이끼 · 물때
const SKIND := {"stone": 0, "masonry": 1, "wood": 2, "roof": 3, "column": 4, "bone": 5, "paint": 6, "coral": 7, "clay": 8, "iron": 9}
func _smat(c: Color, kind: String, radial: float = 0.0, moss_amt: float = 0.6) -> ShaderMaterial:
	var key := "s_%s_%s_%.2f_%.2f" % [c.to_html(), kind, radial, moss_amt]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = StructShader
	m.set_shader_parameter("base", c)
	m.set_shader_parameter("kind", int(SKIND[kind]))
	m.set_shader_parameter("radial", radial)
	m.set_shader_parameter("moss", moss_amt)
	m.set_shader_parameter("det_tex", StoneAlbedo)
	m.set_shader_parameter("det_nrm", StoneNormal)
	_mats[key] = m
	return m


## 통나무 · 통널 한 장 (틈 없이, 결이 axis 방향으로 흐름)
func _wood(c: Color, axis: Vector3, moss_amt: float = 0.3) -> ShaderMaterial:
	var key := "w_%s_%s_%.2f" % [c.to_html(), axis, moss_amt]
	if _mats.has(key):
		return _mats[key]
	var m := _smat(c, "wood", 0.0, moss_amt).duplicate() as ShaderMaterial
	m.set_shader_parameter("grain", axis)
	m.set_shader_parameter("plank_w", 0.0)
	_mats[key] = m
	return m


## 두 점을 잇는 막대 (밧줄 · 쇠막대)
func _rod(a: Vector3, b: Vector3, r: float, mat: Material, parent: Node = null, segs: int = 6, r2: float = -1.0) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var x := y.cross(Vector3(0, 0, 1) if absf(y.z) < 0.9 else Vector3(1, 0, 0)).normalized()
	var z := x.cross(y)
	_mi(_cyl(r if r2 < 0.0 else r2, r, l, segs), mat, (a + b) * 0.5, Basis(x, y, z), parent)


## 세모 기둥 (박공벽): 길이 ln (x), 밑변 w (z), 높이 h (y)
func _prism(w: float, h: float, ln: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := ln * 0.5
	var a0 := Vector3(-hx, 0, -w * 0.5)
	var b0 := Vector3(-hx, 0, w * 0.5)
	var c0 := Vector3(-hx, h, 0)
	var a1 := Vector3(hx, 0, -w * 0.5)
	var b1 := Vector3(hx, 0, w * 0.5)
	var c1 := Vector3(hx, h, 0)
	ReefKit._tri(st, a0, b0, c0, Vector3(-1, 0, 0))
	ReefKit._tri(st, a1, b1, c1, Vector3(1, 0, 0))
	ReefKit._tri(st, a0, c0, c1, Vector3(0, 0.5, -1))
	ReefKit._tri(st, a0, c1, a1, Vector3(0, 0.5, -1))
	ReefKit._tri(st, b0, c0, c1, Vector3(0, 0.5, 1))
	ReefKit._tri(st, b0, c1, b1, Vector3(0, 0.5, 1))
	st.generate_normals()
	return st.commit()


## 작은 등불들이 물속 안개(볼류메트릭)까지 비추면 매 프레임 계산이 크게 늘어서, 해 · 달 말고는 안개를 안 비추게
static func _light_budget(root: Node) -> void:
	var stack: Array = [root]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		for c in nd.get_children():
			stack.append(c)
		if nd is OmniLight3D or nd is SpotLight3D:
			(nd as Light3D).light_volumetric_fog_energy = 0.0


func _mi(mesh: Mesh, mat: Material, pos: Vector3, basis_: Basis = Basis(), parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(basis_, pos)
	(parent if parent else self).add_child(mi)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(r_top: float, r_bot: float, h: float, segs: int = 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	# 둥근 것은 각져 보이지 않게 (4 · 6 · 7 각처럼 일부러 각진 것은 그대로)
	c.radial_segments = maxi(segs, 32) if segs >= 10 else segs
	c.rings = 2
	return c


# ── 환경 ─────────────────────────────────────────────────────
func _environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = SkyShader
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.26, 0.52, 0.56)
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.82
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.22, 0.27)
	env.fog_density = float(cfg.get("fog", 0.012))
	env.fog_sky_affect = 0.3
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_bloom = 0.02
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.6
	env.ssao_power = 1.6
	env.ssao_detail = 0.8
	# 물속 뿌연 빛 (Forward+ 에서만 보임): 햇빛이 물 속에서 기둥처럼 비침
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0055
	env.volumetric_fog_albedo = Color(0.22, 0.5, 0.55)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_ambient_inject = 0.15
	env.glow_hdr_threshold = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.94   # 장난감 같은 원색을 누르고 물속다운 색으로
	env.adjustment_contrast = 1.1
	we.environment = env
	add_child(we)
	_we = we
	world_env = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -32, 0)
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.96, 0.86)
	sun.light_angular_distance = 0.0   # (PCSS 부드러운 그림자는 무거움 → shadow_blur 로)
	sun.shadow_enabled = true
	sun.light_volumetric_fog_energy = 0.8
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 70.0 if half_w < 30.0 else 110.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS      # 네 번 나눠 그리던 것을 두 번으로 (그림자 그리기 절반)
	sun.directional_shadow_split_1 = 0.22
	add_child(sun)
	# 그림자 쪽을 살짝 밝혀 주는 물빛 반사광
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 150, 0)
	fill.light_energy = 0.28
	fill.light_color = Color(0.45, 0.85, 0.85)
	add_child(fill)


# ── 바닥 ─────────────────────────────────────────────────────
func _floor() -> void:
	var m := ShaderMaterial.new()
	m.shader = IslandShader if surface else FloorShader
	m.set_shader_parameter("path_mask", ImageTexture.create_from_image(_prep.path_img))
	m.set_shader_parameter("board_rect", Vector4(-half_w, -half_d, half_w * 2.0, half_d * 2.0))
	if tidy and not surface:
		m.set_shader_parameter("road", 1.0)
	_set_sand(m)
	if surface:
		m.set_shader_parameter("water_y", WATER_Y)
	_mi(_mesh_of(_prep.ground), m, Vector3.ZERO)


func _set_sand(m: ShaderMaterial) -> void:
	m.set_shader_parameter("sand_albedo", SandAlbedo)
	m.set_shader_parameter("sand_normal", SandNormal)
	if m.shader == IslandShader:
		m.set_shader_parameter("rock_albedo", preload("res://textures/seabed/rock_albedo.png"))
		m.set_shader_parameter("rock_normal", preload("res://textures/seabed/rock_normal.png"))


## 바닥에 칠할 길 자국(R)과 칸 둘레 그늘(G) 그림. 1m 에 6 픽셀
func path_image() -> Image:
	const PX := 6.0
	var w := int(half_w * 2.0 * PX)
	var hgt := int(half_d * 2.0 * PX)
	var data := PackedByteArray()
	data.resize(w * hgt * 2)
	data.fill(0)
	var done := {}
	var rf := tile_size / TILE     # 칸이 크면 길도 그만큼 넓게
	for i in spaces.size():
		var a: Vector3 = spaces[i]["base"]
		# 칸 둘레 그늘 (칸 방향으로 돌린 네모)
		var half := (PLAZA * 0.5 + 0.3) if spaces[i]["kind"] == "start" else (tile_size * 0.5 + 0.18)
		var yaw: float = spaces[i]["yaw"]
		var cs := cos(yaw)
		var sn := sin(yaw)
		var reach := half * 1.42 + 0.8
		for py in range(maxi(0, int((a.z - reach + half_d) * PX)), mini(hgt, int((a.z + reach + half_d) * PX) + 1)):
			for px in range(maxi(0, int((a.x - reach + half_w) * PX)), mini(w, int((a.x + reach + half_w) * PX) + 1)):
				var dx := (px + 0.5) / PX - half_w - a.x
				var dz := (py + 0.5) / PX - half_d - a.z
				var lx := absf(dx * cs - dz * sn)
				var lz := absf(dx * sn + dz * cs)
				var db := maxf(lx, lz) - half
				var v := int(255.0 * smoothstep(0.8, -0.05, db))
				var k := (py * w + px) * 2 + 1
				if v > data[k]:
					data[k] = v
		for j in spaces[i]["links"]:
			var key := "%d_%d" % [mini(i, j), maxi(i, j)]
			if done.has(key):
				continue
			done[key] = true
			var b: Vector3 = spaces[j]["base"]
			if spaces[i].get("deck", false) and spaces[j].get("deck", false):
				continue
			var a2 := Vector2(a.x, a.z)
			var ab := Vector2(b.x, b.z) - a2
			var lo := Vector2(minf(a.x, b.x), minf(a.z, b.z)) - Vector2(1.8, 1.8) * rf
			var hi := Vector2(maxf(a.x, b.x), maxf(a.z, b.z)) + Vector2(1.8, 1.8) * rf
			for py in range(maxi(0, int((lo.y + half_d) * PX)), mini(hgt, int((hi.y + half_d) * PX) + 1)):
				for px in range(maxi(0, int((lo.x + half_w) * PX)), mini(w, int((hi.x + half_w) * PX) + 1)):
					var q := Vector2((px + 0.5) / PX - half_w, (py + 0.5) / PX - half_d)
					var t := clampf((q - a2).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
					var d := (q - a2).distance_to(ab * t)
					var v := int(255.0 * smoothstep(1.6 * rf * link_w, 0.7 * rf * link_w, d))
					var k := (py * w + px) * 2
					if v > data[k]:
						data[k] = v
	return Image.create_from_data(w, hgt, false, Image.FORMAT_RG8, data)


## 계산해 둔 자료 → 메시. 자료도 붙여 둬서 나중에 합칠 때 그래픽카드에서 되읽지 않게 함
func _mesh_of(arr: Array) -> ArrayMesh:
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


func _board_rim() -> void:
	var lacquer: Material = _mat(Color(0.04, 0.2, 0.26), 0.22)
	var gold := _mat(Color(0.95, 0.76, 0.34), 0.25, 0.85)
	if tidy:
		# 가라앉은 유적 판: 물에 젖은 낡은 나무 테 + 빛바랜 놋쇠 (반짝이는 칠기 · 금 대신)
		lacquer = _smat(Color(0.3, 0.22, 0.16), "wood", 0.0, 0.2)
		gold = _mat(Color(0.6, 0.5, 0.32), 0.45, 0.6)
	var t := 1.2
	for side in [[Vector3(0, 0.2, -half_d - t / 2), Vector3(half_w * 2 + t * 2, 1.6, t)],
			[Vector3(0, 0.2, half_d + t / 2), Vector3(half_w * 2 + t * 2, 1.6, t)],
			[Vector3(-half_w - t / 2, 0.2, 0), Vector3(t, 1.6, half_d * 2)],
			[Vector3(half_w + t / 2, 0.2, 0), Vector3(t, 1.6, half_d * 2)]]:
		_mi(_rbox(side[1], 0.18), lacquer, side[0])
		var inlay: Vector3 = side[1]
		inlay = Vector3(maxf(inlay.x - 0.6, 0.15) if inlay.x > 2 else 0.15, 0.05, maxf(inlay.z - 0.6, 0.15) if inlay.z > 2 else 0.15)
		_mi(_box(inlay), gold, (side[0] as Vector3) + Vector3(0, 0.81, 0))
	# 모서리 장식 구슬
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var sp := SphereMesh.new()
			sp.radius = 0.55
			sp.height = 1.1
			_mi(sp, gold, Vector3(cx * (half_w + t / 2), 1.3, cz * (half_d + t / 2)))
	# 판 아래 받침
	_mi(_box(Vector3(half_w * 2 + t * 2, 2.0, half_d * 2 + t * 2)), lacquer, Vector3(0, -8.0, 0))


# ── 칸 ───────────────────────────────────────────────────────
func _tile_top_mat(kind: String, on_ship_: bool = false) -> ShaderMaterial:
	var key := ("tile_ship_" if on_ship_ else "tile_") + kind
	if _mats.has(key):
		return _mats[key]
	if on_ship_:
		# 하늘 위 배: 물속 빛 무늬 없는 복사본
		var sm := (_tile_top_mat(kind) as ShaderMaterial).duplicate() as ShaderMaterial
		if kind != "portal":
			sm.set_shader_parameter("caustics", 0.0)
			sm.set_shader_parameter("weather", 0.35)
		_mats[key] = sm
		return sm
	var m := ShaderMaterial.new()
	if kind == "portal":
		m.shader = PortalShader
		m.set_shader_parameter("border_tex", BORDER_TEX)
		_mats[key] = m
		return m
	m.shader = TileShader
	var tc: Color = TILE_COLORS[kind]
	var sat := float(cfg.get("tile_saturation", 1.0))      # 맵마다 칸 색을 차분하게 (1 = 그대로)
	if sat < 1.0:
		var gray := tc.get_luminance()
		tc = Color(gray, gray, gray).lerp(tc, sat)
	m.set_shader_parameter("tile_color", tc)
	m.set_shader_parameter("ink_color", INK_COLORS[kind])
	m.set_shader_parameter("icon_tex", ICONS[kind])
	m.set_shader_parameter("border_tex", BORDER_TEX)
	m.set_shader_parameter("icon_scale", 0.8 if kind == "start" else 0.72)
	if kind in ["plain", "junction", "start"]:
		m.set_shader_parameter("paint_amt", 0.0)    # 일반 · 갈림길: 칠 안 된 돌판 (색 칸이 도드라지게)
	m.set_shader_parameter("det_tex", StoneAlbedo)
	m.set_shader_parameter("det_nrm", StoneNormal)
	_mats[key] = m
	return m


## 둥근 상자 (같은 크기는 한 번만 만들어 씀)
func _rbox(size: Vector3, r: float) -> ArrayMesh:
	var key := "rb_%s_%.2f" % [size, r]
	if not _meshes.has(key):
		_meshes[key] = MeshKit.rounded_box(size, r, false, 3)
	return _meshes[key]


func _tiles() -> void:
	# 옛 신전 돌판: 받침돌 두 단 · 녹청 슨 청동 띠와 징 (반짝이는 금 대신)
	var foot_m := _smat(Color(0.52, 0.51, 0.47), "stone", 0.0, 0.8)
	var foot2_m := _smat(Color(0.6, 0.58, 0.52), "stone", 0.0, 0.6)
	var gold := _mat(Color(0.26, 0.34, 0.29), 0.62, 0.45)
	var stud := SphereMesh.new()
	stud.radius = 0.08
	stud.height = 0.12
	stud.radial_segments = 10
	stud.rings = 5
	var stud_x := []
	for sp in spaces:
		var base: Vector3 = sp["base"]
		var kind: String = sp["kind"]
		var b := Basis(Vector3.UP, sp["yaw"])
		if kind == "start":
			_mi(_rbox(Vector3(PLAZA, 0.5, PLAZA), 0.22), _smat(Color(0.56, 0.6, 0.57), "stone", 0.0, 0.5), base + Vector3(0, 0.25, 0), b)
			_mi(_rbox(Vector3(PLAZA + 0.6, 0.2, PLAZA + 0.6), 0.08), foot_m, base + Vector3(0, 0.1, 0), b)
			var top := PlaneMesh.new()
			top.size = Vector2(PLAZA - 0.5, PLAZA - 0.5)
			_mi(top, _tile_top_mat("start"), base + Vector3(0, 0.505, 0), b)
			for cx in [-1.0, 1.0]:
				for cz in [-1.0, 1.0]:
					stud_x.append(Transform3D(Basis(), base + b * Vector3(cx * (PLAZA * 0.5 + 0.15), 0.21, cz * (PLAZA * 0.5 + 0.15))))
			continue
		var size := tile_size + (0.2 if kind == "junction" else 0.0)
		if sp.get("pier", false):
			_pier_platform(base, b, size)
		# 칸 몸통: 다듬은 돌덩이 (옆면에 칸 색 안료가 살짝 번져 있음 · 아래쪽엔 이끼)
		var stone_c := Color(0.6, 0.58, 0.53)
		var body_c: Color = stone_c if kind == "junction" else stone_c.lerp((TILE_COLORS[kind] as Color).darkened(0.15), 0.22)
		sp["body_mi"] = _mi(_rbox(Vector3(size, TILE_H, size), 0.1), _smat(body_c, "stone", 0.0, 0.3), base + Vector3(0, TILE_H * 0.5, 0), b)
		# 받침돌 2 단 (넓고 낮은 단 + 칸 바로 아래 단) + 몸통 아래를 두른 금 띠
		if not tidy:
			_mi(_rbox(Vector3(size + 0.5, 0.12, size + 0.5), 0.05), foot_m, base + Vector3(0, 0.04, 0), b)
		_mi(_rbox(Vector3(size + 0.26, 0.14, size + 0.26), 0.06), foot2_m, base + Vector3(0, 0.13, 0), b)
		_mi(_rbox(Vector3(size + 0.05, 0.07, size + 0.05), 0.03), gold, base + Vector3(0, 0.225, 0), b)
		for cx in ([] if tidy else [-1.0, 1.0]):
			for cz in [-1.0, 1.0]:
				stud_x.append(Transform3D(Basis(), base + b * Vector3(cx * (size * 0.5 + 0.17), 0.11, cz * (size * 0.5 + 0.17))))
		var plane := PlaneMesh.new()
		plane.size = Vector2(size - 0.3, size - 0.3)
		# 윗면은 칸과 같은 방향 (그림은 셰이더가 늘 똑바로 세워 줌)
		sp["top_mi"] = _mi(plane, _tile_top_mat(kind), base + Vector3(0, TILE_H + 0.004, 0), b)
		# 협곡 위 칸은 돌기둥이 받침
		if _in_chasm(base.x, base.z):
			var depth := base.y - natural_height(base.x, base.z) + 0.5
			_mi(_cyl(0.85, 1.05, depth, 16), _rock_mat(0), base - Vector3(0, depth * 0.5, 0))
			_mi(_cyl(1.25, 0.9, 0.35, 16), _rock_mat(1), base + Vector3(0, -0.15, 0))
	_multi(stud, gold, stud_x)


# ── 길 (돌길 / 계단 / 다리 / 징검다리) ────────────────────────
func _connectors() -> void:
	var step_ms := [_mat(Color(0.62, 0.6, 0.53), 0.75), _mat(Color(0.57, 0.56, 0.5), 0.8), _mat(Color(0.66, 0.62, 0.54), 0.7)]
	var curb_m := _mat(Color(0.5, 0.5, 0.45), 0.85)
	var moss := _mat(Color(0.3, 0.47, 0.33), 0.95)
	var wood := _mat(Color(0.48, 0.33, 0.2), 0.8)
	var rope := _mat(Color(0.78, 0.68, 0.48), 0.9)
	var lantern_glow := _glow_mat(Color(0.4, 1.0, 0.8), 1.6)
	var flag := CylinderMesh.new()       # 길에 반쯤 묻힌 납작한 판석
	flag.top_radius = 0.36
	flag.bottom_radius = 0.33
	flag.height = 0.14
	flag.radial_segments = 7
	flag.rings = 1
	var flag_cols := [Color(0.47, 0.46, 0.41), Color(0.53, 0.5, 0.43), Color(0.42, 0.45, 0.41), Color(0.5, 0.48, 0.45)]
	var fl_x := []
	var fl_c := []
	var done := {}
	for i in spaces.size():
		for j in spaces[i]["links"]:
			var key := "%d_%d" % [mini(i, j), maxi(i, j)]
			if done.has(key):
				continue
			done[key] = true
			var a: Vector3 = spaces[i]["base"]
			var b: Vector3 = spaces[j]["base"]
			var ra := PLAZA * 0.5 if spaces[i]["kind"] == "start" else tile_size * 0.5 + 0.18
			var rb := PLAZA * 0.5 if spaces[j]["kind"] == "start" else tile_size * 0.5 + 0.18
			var flat := Vector3(b.x - a.x, 0, b.z - a.z)
			var dist := flat.length()
			var dir := flat / dist
			var p0 := a + dir * ra
			var p1 := b - dir * rb
			var gap := (p1 - p0)
			var glen := Vector2(gap.x, gap.z).length()
			if glen < 0.05:
				continue
			var yaw := atan2(dir.x, dir.z)
			var bas := Basis(Vector3.UP, yaw)
			var mid := (p0 + p1) * 0.5
			var over_chasm := _in_chasm(mid.x, mid.z)
			var dy := b.y - a.y
			if surface and not rivers.is_empty() and absf(dy) < 0.3 and over_river(mid.x, mid.z):
				_bridge(p0, p1, bas, glen, wood, rope)      # 개울을 건너는 나무다리
				continue
			if over_chasm:
				if spaces[i]["bridge"] and spaces[j]["bridge"]:
					_bridge(p0, p1, bas, glen, wood, rope)
				# 아니면 징검다리 — 아무것도 없이 뚝 떨어져 있음
				continue
			if spaces[i].get("pier", false) or spaces[j].get("pier", false):
				_pier_walk(p0, p1, a.y, b.y, bas, glen)
				continue
			if surface and absf(dy) > 2.0:
				_grand_stairs(p0, p1, a.y, b.y, bas, glen)
			var deck_link: bool = spaces[i].get("deck", false) or spaces[j].get("deck", false)
			if deck_link:
				if absf(dy) > 0.2:
					_gangway(p0, p1, a.y + 0.05, b.y + 0.05, bas, glen, wood, rope)
				continue    # 갑판 위 칸끼리는 갑판 널빤지가 길
			var rough_link: bool = spaces[i].get("rough", false) or spaces[j].get("rough", false)
			if rough_link:
				_rough_link(p0, p1, a.y + TILE_H, b.y + TILE_H, bas, glen)
				continue
			if absf(dy) > 0.3:
				# 경사로에 박힌 돌계단 (땅도 같은 경사로 깎여 있음) + 양옆 낮은 돌턱
				var n := maxi(2, int(ceil(absf(dy) / 0.26)))
				for s in n:
					var f := (float(s) + 0.5) / n
					var pos := p0.lerp(p1, f)
					var top := lerpf(a.y + TILE_H * 0.6, b.y + TILE_H * 0.6, (float(s) + 1.0) / n) if dy > 0 else lerpf(a.y + TILE_H * 0.6, b.y + TILE_H * 0.6, float(s) / n)
					var ramp := lerpf(a.y, b.y, f)
					var low := minf(ramp, top) - 0.45
					var hgt := top - low
					var w := 1.55 * link_w + _rng.randf_range(-0.06, 0.06)
					var sb := bas.rotated(Vector3.UP, _rng.randf_range(-0.03, 0.03))
					_mi(_rbox(Vector3(w, hgt, glen / n + 0.04), 0.05), step_ms[s % step_ms.size()], Vector3(pos.x, low + hgt * 0.5, pos.z), sb)
					if _rng.randf() < 0.25:
						_mi(_rbox(Vector3(0.4, 0.03, glen / n * 0.7), 0.01), moss, Vector3(pos.x, top + 0.01, pos.z) + bas.x * _rng.randf_range(-0.5, 0.5), sb)
				# 높은 계단만 양옆 돌턱 (낮은 턱은 계단 몇 개로 충분)
				if absf(dy) > 1.2:
					var slope_len := Vector3(gap.x, dy, gap.z).length()
					var pitch := -atan2(dy, glen)
					for sd: float in [-1.0, 1.0]:
						var cpos := mid + bas.x * sd * 0.9 * link_w + Vector3(0, (a.y + b.y) * 0.5 - mid.y + TILE_H * 0.3, 0)
						_mi(_rbox(Vector3(0.28, 0.42, slope_len - 0.1), 0.08), curb_m, cpos, bas * Basis(Vector3(1, 0, 0), pitch))
				# 높은 계단 아래위에는 작은 돌 등불
				if absf(dy) > 1.2:
					for e: float in [0.12, 0.88]:
						var lp: Vector3 = p0.lerp(p1, e) + bas.x * 1.3 * link_w
						var gy := ground_height(lp.x, lp.z)
						# 돌 등불: 받침 · 기둥 · 불 놓는 단 · 네 기둥 사이 불빛 · 지붕
						var lst := _smat(Color(0.56, 0.55, 0.5), "stone", 0.0, 0.5)
						_mi(_rbox(Vector3(0.42, 0.12, 0.42), 0.03), lst, Vector3(lp.x, gy + 0.06, lp.z), bas)
						_mi(_cyl(0.08, 0.12, 0.62, 10), lst, Vector3(lp.x, gy + 0.43, lp.z))
						_mi(_rbox(Vector3(0.4, 0.07, 0.4), 0.02), lst, Vector3(lp.x, gy + 0.77, lp.z), bas)
						for cx: float in [-1.0, 1.0]:
							for cz: float in [-1.0, 1.0]:
								_mi(_box(Vector3(0.05, 0.26, 0.05)), lst, Vector3(lp.x, gy + 0.93, lp.z) + bas * Vector3(cx * 0.15, 0, cz * 0.15), bas)
						var orb := SphereMesh.new()
						orb.radius = 0.1
						orb.height = 0.2
						_mi(orb, lantern_glow, Vector3(lp.x, gy + 0.92, lp.z))
						_mi(_cyl(0.0, 0.36, 0.2, 4), lst, Vector3(lp.x, gy + 1.16, lp.z), bas * Basis(Vector3.UP, PI / 4))
						_block(Vector2(lp.x, lp.z), 0.4)
				continue
			# 평평한 길: 다져진 길 자국은 바닥 셰이더가 그림. 여기엔 땅에 반쯤 묻힌 판석만 몇 개
			var cnt := maxi(1, int(glen / 0.9))
			if tidy:
				cnt = 0
			for s in cnt:
				if _rng.randf() < 0.6:
					continue
				var f := (float(s) + _rng.randf_range(0.25, 0.75)) / cnt
				var pp := p0.lerp(p1, f) + bas.x * _rng.randf_range(-0.35, 0.35)
				var gy := ground_height(pp.x, pp.z)
				var sc := _rng.randf_range(0.55, 0.95)
				var tb := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc * _rng.randf_range(0.8, 1.2), 1.0, sc))
				fl_x.append(Transform3D(tb, Vector3(pp.x, gy - 0.05, pp.z)))
				fl_c.append(flag_cols[_rng.randi() % flag_cols.size()])
	if fl_x.size() > 0:
		var vm := StandardMaterial3D.new()
		vm.vertex_color_use_as_albedo = true
		vm.roughness = 0.8
		_multi(flag, vm, fl_x, fl_c)


## 배로 오르내리는 나무 발판 (널빤지 + 밧줄 난간)
func _gangway(p0: Vector3, p1: Vector3, y0: float, y1: float, bas: Basis, glen: float, wood: Material, rope: Material) -> void:
	var n := maxi(3, int(glen / 0.45))
	var pitch := -atan2(y1 - y0, glen)
	var pb := bas * Basis(Vector3(1, 0, 0), pitch)
	for s in n:
		var f := (float(s) + 0.5) / n
		var pos := p0.lerp(p1, f)
		_mi(_box(Vector3(1.3, 0.08, glen / n * 0.85)), _wood(Color(0.46, 0.32, 0.2), Vector3(1, 0, 0)), Vector3(pos.x, lerpf(y0, y1, f), pos.z), pb)
	for sd: float in [-1.0, 1.0]:
		var c := (p0 + p1) * 0.5 + bas.x * sd * 0.62
		_mi(_box(Vector3(0.1, 0.12, Vector3(glen, y1 - y0, 0).length())), wood, Vector3(c.x, (y0 + y1) * 0.5 - 0.06, c.z), pb)
		for e: float in [0.0, 1.0]:
			var q := p0.lerp(p1, e) + bas.x * sd * 0.62
			var y := lerpf(y0, y1, e)
			var gy := ground_height(q.x, q.z)
			_mi(_cyl(0.06, 0.07, y - gy + 0.8, 8), wood, Vector3(q.x, (y + 0.8 + gy) * 0.5, q.z))
		_mi(_cyl(0.025, 0.025, Vector3(glen, y1 - y0, 0).length(), 6), rope, Vector3(c.x, (y0 + y1) * 0.5 + 0.72, c.z), pb * Basis(Vector3(1, 0, 0), PI / 2))


## 험한 길: 울퉁불퉁한 바위 디딤돌이 칸 사이를 이어 줌 (높이 차가 크면 바위 계단)
func _rough_link(p0: Vector3, p1: Vector3, y0: float, y1: float, bas: Basis, glen: float) -> void:
	# 칸 받침과 겹치지 않게 양 끝을 조금 띄우고, 칸 윗면보다 살짝 낮게
	var inset := minf(0.3, glen * 0.2)
	var dirv := (p1 - p0).normalized()
	p0 += dirv * inset
	p1 -= dirv * inset
	glen = maxf(glen - inset * 2.0, 0.3)
	var n := maxi(1, int(ceil(glen / 0.8)))
	for s2 in n:
		var f := (float(s2) + 0.5) / n
		var pos := p0.lerp(p1, f)
		var top := lerpf(y0, y1, f) - 0.16
		var low := minf(natural_height(pos.x, pos.z), top - 0.3) - 0.2
		var hgt := top - low
		var w := _rng.randf_range(1.0, 1.45)
		var dd := glen / n * _rng.randf_range(0.82, 0.96)
		var jitter := bas.x * _rng.randf_range(-0.18, 0.18)
		var b := bas.rotated(Vector3.UP, _rng.randf_range(-0.12, 0.12))
		_mi(_rbox(Vector3(w, hgt, dd), 0.12), _rock_mat(s2 % 3), Vector3(pos.x, low + hgt * 0.5, pos.z) + jitter, b)


func _bridge(p0: Vector3, p1: Vector3, bas: Basis, glen: float, _wood: Material, _rope: Material) -> void:
	# 협곡을 건너는 나무다리: 굵은 들보 두 줄 위에 널을 깔고, 네 귀퉁이 말뚝 사이로 밧줄 난간이 늘어짐
	var wd := _wood(Color(0.5, 0.35, 0.22), Vector3(1, 0, 0), 0.2)      # 널: 다리를 가로질러 길게
	var wd2 := _wood(Color(0.4, 0.27, 0.17), Vector3(1, 0, 0), 0.2)
	var beam := _wood(Color(0.27, 0.18, 0.11), Vector3(0, 0, 1), 0.25)   # 들보: 다리 방향
	var dk := _wood(Color(0.27, 0.18, 0.11), Vector3(0, 1, 0), 0.25)     # 말뚝: 세로
	var rp := _mat(Color(0.7, 0.6, 0.4), 0.9)
	var top0 := p0 + Vector3(0, TILE_H - 0.14, 0)
	var top1 := p1 + Vector3(0, TILE_H - 0.14, 0)
	var pitch := -atan2(p1.y - p0.y, glen)
	var pb := bas * Basis(Vector3(1, 0, 0), pitch)
	var span := (top1 - top0).length()
	var mid := (top0 + top1) * 0.5
	# 흔들 수 있게: 밧줄 높이 한가운데를 축으로 도는 sway 노드 (안쪽 노드가 되돌려 놓아 자식은 월드 좌표 그대로)
	var pivot := mid + Vector3(0, 0.75, 0)
	var sway := Node3D.new()
	sway.position = pivot
	add_child(sway)
	var inner := Node3D.new()
	inner.position = -pivot
	sway.add_child(inner)
	bridges.append({"a": p0, "b": p1, "sway": sway, "axis": (top1 - top0).normalized(), "pivot": pivot})
	for sd: float in [-0.5, 0.5]:
		_mi(_rbox(Vector3(0.16, 0.18, span + 0.3), 0.03), beam, mid + bas.x * sd * link_w + Vector3(0, -0.12, 0), pb, inner)
	# 널: 가로로 긴 두툼한 널빤지를 틈을 조금씩 두고 촘촘히 (길이 · 두께 · 각도가 조금씩 다름)
	var n := maxi(3, int(round(span / 0.34)))
	for k in n:
		var f := (float(k) + 0.5) / n
		var pos := top0.lerp(top1, f) + bas.x * _rng.randf_range(-0.03, 0.03)
		var pw := 1.62 * link_w + _rng.randf_range(-0.09, 0.09)
		_mi(_rbox(Vector3(pw, 0.09, span / n * 0.9), 0.025), wd if k % 3 != 1 else wd2, pos + Vector3(0, _rng.randf_range(0.0, 0.012), 0),
			pb * Basis(Vector3.UP, _rng.randf_range(-0.035, 0.035)), inner)
	for sd: float in [-0.84 * link_w, 0.84 * link_w]:
		var tops := []
		for e: float in [0.0, 1.0]:
			var q := top0.lerp(top1, e) + bas.x * sd + bas.z * (0.1 if e < 0.5 else -0.1)
			_mi(_cyl(0.075, 0.09, 1.15, 10), dk, q + Vector3(0, 0.32, 0), Basis(Vector3(0, 0, 1), sd * -0.04))
			var cap := SphereMesh.new()
			cap.radius = 0.1
			cap.height = 0.16
			_mi(cap, dk, q + Vector3(0, 0.91, 0))
			_mi(_torus_mesh(0.09, 0.022), rp, q + Vector3(0, 0.74, 0))
			_mi(_torus_mesh(0.09, 0.022), rp, q + Vector3(0, 0.36, 0))
			tops.append(q)
		# 밧줄 두 줄 (위 · 아래) — 가운데가 살짝 처짐
		for rail: Array in [[0.74, 0.14], [0.36, 0.08]]:
			var seg := 6
			var prev: Vector3 = tops[0] + Vector3(0, float(rail[0]), 0)
			for k in seg:
				var t := float(k + 1) / seg
				var nx: Vector3 = (tops[0] as Vector3).lerp(tops[1], t) + Vector3(0, float(rail[0]) - sin(t * PI) * float(rail[1]), 0)
				_rod(prev, nx, 0.022, rp, inner)
				prev = nx


# ── 볼거리 ───────────────────────────────────────────────────
func _landmarks() -> void:
	var stone := _mat(Color(0.76, 0.74, 0.67), 0.6)
	var moss := _mat(Color(0.36, 0.6, 0.38), 0.9)
	var sp0 := start_pos
	# START 광장 둘레 부서진 기둥
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
	for k in corners.size():
		var c: Vector2 = corners[k] * (PLAZA * 0.5 + 1.0)
		var hgt: float = ([0.9, 0.6, 0.45, 0.75] if tidy else [3.2, 2.1, 1.4, 2.7])[k]
		var p := sp0 + Vector3(c.x, 0, c.y)
		_mi(_box(Vector3(1.3, 0.35, 1.3)), stone, p + Vector3(0, 0.17, 0))
		_mi(_cyl(0.45, 0.5, hgt, 16), stone, p + Vector3(0, 0.35 + hgt * 0.5, 0))
		if not tidy:
			_mi(_cyl(0.47, 0.47, 0.08, 16), moss, p + Vector3(0, 0.35 + hgt, 0), Basis(Vector3(1, 0, 0), 0.15))
		_block(Vector2(p.x, p.z), 1.0)
	# 쓰러진 기둥
	var fallen := sp0 + Vector3(-PLAZA * 0.5 - 2.6, 0.4, PLAZA * 0.5 - 0.6)
	if not tidy and _free_spot(fallen.x, fallen.z, 1.2):
		_mi(_cyl(0.45, 0.45, 3.2, 16), stone, fallen, Basis(Vector3(0, 0, 1), PI / 2).rotated(Vector3.UP, 0.4))
		_block(Vector2(fallen.x, fallen.z), 1.8)

	# 바위 아치 터널 (길 위)
	var rock := _rock_mat(2)
	for ar in arches:
		var snap := _path_point(ar["at"].x, ar["at"].y)
		var at: Vector2 = snap[0]
		var dir: Vector2 = snap[1]
		ar["at"] = at
		var yaw := atan2(dir.x, dir.y)
		for k in 3:
			var off := (k - 1) * 1.3
			var p := Vector3(at.x + dir.x * off, ground_height(at.x, at.y) - 0.3, at.y + dir.y * off)
			var t := TorusMesh.new()
			t.inner_radius = 2.3
			t.outer_radius = 3.5 - k * 0.15
			t.rings = 24
			t.ring_segments = 10
			# 고리를 세워서 길과 수직으로
			var b := Basis(Vector3.UP, yaw) * Basis(Vector3(1, 0, 0), PI / 2)
			_mi(t, rock, p, b)
		_coral(Vector3(at.x, ground_height(at.x, at.y) + 3.0, at.y), Color(1.0, 0.45, 0.55), 0.7)

	# 화산 분수 안쪽 불빛
	for v in volcanoes:
		var at: Vector2 = v["at"]
		var vr: float = v["r"]
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.55, 0.25)
		glow.light_energy = 3.0
		glow.omni_range = vr
		glow.position = Vector3(at.x, natural_height(at.x, at.y) + 1.0, at.y)
		add_child(glow)
		var lava := StandardMaterial3D.new()
		lava.albedo_color = Color(1.0, 0.45, 0.15)
		lava.emission_enabled = true
		lava.emission = Color(1.0, 0.45, 0.15)
		lava.emission_energy_multiplier = 2.5
		_mi(_cyl(vr * 0.13, vr * 0.13, 0.1, 16), lava, Vector3(at.x, natural_height(at.x, at.y) + 0.2, at.y))

	# 맵마다 특별한 볼거리
	for lm in cfg.get("landmarks", []):
		match String(lm["type"]):
			"temple":
				_temple(lm["at"], float(lm["r"]))
			"gate":
				_gate(lm["at"])
			"shipwreck":
				_shipwreck(lm["at"], float(lm["len"]), float(lm["deck"]))
			"whale":
				_whale(lm["at"], lm["dir"])
			"clam":
				_giant_clam(lm["at"])
			"kraken_lair":
				_kraken_lair(lm["at"])
			"village":
				_village(lm["at"])
			"lighthouse":
				_lighthouse(lm["at"])
			"coral_spire":
				_coral_spire(lm["at"])
			"colossus":
				_colossus(lm["at"])
			"hand":
				_giant_hand(lm["at"])
			"crystals":
				_crystals(lm["at"])
			"vents":
				_vents(lm["at"])
			"trident":
				_trident(lm["at"])
			"anchor":
				_anchor(lm["at"])
			"cargo":
				_cargo(lm["at"], float(lm.get("spread", 3.0)))
			"obelisk":
				_obelisk(lm["at"])


# ── 맵 볼거리: 신전 · 문 · 난파선 · 고래 뼈 · 거대 조개 ─────────
func _temple(at: Vector2, r: float) -> void:
	var stone := _smat(Color(0.76, 0.74, 0.66), "stone")
	var col_m := _smat(Color(0.78, 0.76, 0.68), "column")
	var dark := _smat(Color(0.7, 0.68, 0.6), "masonry")
	var moss := _mat(Color(0.34, 0.58, 0.4), 0.9)
	for q in 4:
		var tops := []
		for k in 3:
			var a := deg_to_rad(45.0 + 90.0 * q + (k - 1) * 22.0)
			var x := at.x + cos(a) * r
			var z := at.y + sin(a) * r
			if not _free_spot(x, z, 0.6):
				tops.append(null)
				continue
			var y := ground_height(x, z)
			var hgt: float = [4.6, 4.6, 2.2, 3.4, 1.3][(q * 3 + k) % 5]
			_mi(_rbox(Vector3(1.5, 0.4, 1.5), 0.06), dark, Vector3(x, y + 0.2, z))
			# 홈 파인 기둥
			_mi(_cyl(0.5, 0.56, hgt, 12), col_m, Vector3(x, y + 0.4 + hgt * 0.5, z))
			if hgt > 4.0:
				_mi(_rbox(Vector3(1.4, 0.35, 1.4), 0.05), stone, Vector3(x, y + 0.4 + hgt + 0.17, z))
				tops.append(Vector3(x, y + 0.4 + hgt + 0.35, z))
			else:
				tops.append(null)
				# 무너진 조각
				var fx := x + cos(a + 1.2) * 1.4
				var fz := z + sin(a + 1.2) * 1.4
				if _free_spot(fx, fz, 0.5):
					_mi(_cyl(0.48, 0.48, 1.1, 12), col_m, Vector3(fx, ground_height(fx, fz) + 0.45, fz), Basis(Vector3(0, 0, 1), PI / 2).rotated(Vector3.UP, a))
					_block(Vector2(fx, fz), 0.8)
			_block(Vector2(x, z), 1.0)
		# 이웃한 두 기둥 위 들보
		for k in 2:
			if tops[k] != null and tops[k + 1] != null:
				var a3: Vector3 = tops[k]
				var b3: Vector3 = tops[k + 1]
				var mid := (a3 + b3) * 0.5 + Vector3(0, 0.3, 0)
				var d := b3 - a3
				_mi(_rbox(Vector3(0.9, 0.6, Vector2(d.x, d.z).length() + 1.2), 0.08), stone, mid, Basis(Vector3.UP, atan2(d.x, d.z)))
		# 에메랄드 화로
		var ba := deg_to_rad(45.0 + 90.0 * q)
		var bx := at.x + cos(ba) * r * 0.55
		var bz := at.y + sin(ba) * r * 0.55
		if _free_spot(bx, bz, 0.6):
			var by := ground_height(bx, bz)
			_mi(_cyl(0.25, 0.35, 1.0, 10), dark, Vector3(bx, by + 0.5, bz))
			_mi(_cyl(0.55, 0.3, 0.35, 14), stone, Vector3(bx, by + 1.15, bz))
			var fl := SphereMesh.new()
			fl.radius = 0.32
			fl.height = 0.7
			_mi(fl, _unshaded(Color(0.35, 1.0, 0.75), 2.5), Vector3(bx, by + 1.5, bz))
			var l := OmniLight3D.new()
			l.light_color = Color(0.4, 1.0, 0.8)
			l.light_energy = 1.6
			l.omni_range = 5.0
			l.position = Vector3(bx, by + 1.8, bz)
			add_child(l)
			_block(Vector2(bx, bz), 0.9)


func _gate(at0: Vector2) -> void:
	var snap := _path_point(at0.x, at0.y)
	var at: Vector2 = snap[0]
	var gdir: Vector2 = snap[1]
	var gside := Vector3(gdir.y, 0, -gdir.x)
	var gb := Basis(Vector3.UP, atan2(gdir.x, gdir.y))
	var stone := _smat(Color(0.74, 0.72, 0.64), "masonry")
	var gold := _mat(Color(0.95, 0.76, 0.34), 0.25, 0.85)
	var top := 0.0
	for side: float in [-1.0, 1.0]:
		var x: float = at.x + gside.x * side * 2.5
		var z: float = at.y + gside.z * side * 2.5
		var y := ground_height(x, z)
		_mi(_rbox(Vector3(1.4, 0.5, 1.4), 0.06), stone, Vector3(x, y + 0.25, z), gb)
		_mi(_rbox(Vector3(1.0, 4.6, 1.0), 0.1), stone, Vector3(x, y + 2.8, z), gb)
		top = maxf(top, y + 5.1)
		_block(Vector2(x, z), 1.0)
	var c := Vector3(at.x, 0, at.y)
	_mi(_rbox(Vector3(7.2, 0.7, 1.4), 0.12), stone, c + Vector3(0, top + 0.35, 0), gb)
	_mi(_rbox(Vector3(6.0, 0.4, 1.1), 0.08), stone, c + Vector3(0, top + 0.95, 0), gb)
	_mi(_box(Vector3(6.4, 0.08, 1.46)), gold, c + Vector3(0, top + 0.1, 0), gb)
	var gem := SphereMesh.new()
	gem.radius = 0.38
	gem.height = 0.76
	_mi(gem, _unshaded(Color(0.3, 1.0, 0.72), 2.0), c + Vector3(0, top + 0.35, 0) + Vector3(gdir.x, 0, gdir.y) * 0.72)


func _shipwreck(at: Vector2, length: float, deck: float) -> void:
	# 갑판 위 칸들에 맞춰 배 방향을 정함
	var on := []
	for sp in spaces:
		if sp.get("deck", false) and (sp["base"] as Vector3).y > deck - 0.2:
			on.append(sp["base"])
	var axis := Vector3(0, 0, 1)
	var center := Vector3(at.x, 0, at.y)
	if on.size() >= 2:
		var a: Vector3 = on[0]
		var b: Vector3 = on[0]
		for p in on:
			if (p as Vector3).z < a.z:
				a = p
			if (p as Vector3).z > b.z:
				b = p
		axis = Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		center = Vector3((a.x + b.x) * 0.5, 0, (a.z + b.z) * 0.5)
		length = Vector2(b.x - a.x, b.z - a.z).length() + 2.8
	var bas := Basis(Vector3.UP, atan2(axis.x, axis.z))
	var side := bas.x
	var wood := _smat(Color(0.36, 0.24, 0.15), "wood")
	var dark := _smat(Color(0.2, 0.13, 0.09), "wood")
	var plank := _smat(Color(0.5, 0.36, 0.23), "wood")
	var moss := _mat(Color(0.3, 0.52, 0.36), 0.9)
	var w := 5.8
	var hull_h := deck + 0.9
	# 두 동강 난 배: 가운데 몸통 (길이 양 끝으로 드나듦) + 떨어져 나간 뱃머리
	_mi(_rbox(Vector3(w, hull_h, length), 0.6), wood, center + Vector3(0, deck - hull_h * 0.5, 0), bas)
	_mi(_rbox(Vector3(w * 0.6, 1.0, length * 0.9), 0.3), dark, center + Vector3(0, -0.4, 0), bas)
	# 부러진 끝 — 길 양옆에만 삐죽삐죽한 판자
	for e: float in [-1.0, 1.0]:
		for sd: float in [-1.0, 1.0]:
			for k in 4:
				var hgt := _rng.randf_range(0.5, 1.6)
				var pp := center + axis * (e * (length * 0.5 - 0.1)) + side * sd * (w * 0.5 - 0.25 - k * 0.32) + Vector3(0, deck + hgt * 0.5 - 0.2, 0)
				_mi(_box(Vector3(0.28, hgt, 0.14)), dark if k % 2 == 0 else wood, pp, bas.rotated(axis, _rng.randf_range(-0.25, 0.25)))
	var away := 1.0 if side.dot(center) > 0.0 else -1.0
	var bow := center + side * away * (w + 2.6) + axis * (length * 0.2)
	if _free_spot(bow.x, bow.z, 2.6):
		var bb := bas.rotated(Vector3.UP, 0.5 * away)
		var tilt_b := Basis(bb * Vector3(0, 0, 1), 0.35 * away) * bb
		var bh := deck + 0.4
		_mi(_rbox(Vector3(w * 0.9, bh, 4.0), 0.2), wood, bow + Vector3(0, bh * 0.5 - 0.6, 0), tilt_b)
		var s2 := w * 0.9 / sqrt(2.0)
		_mi(_rbox(Vector3(s2, bh, s2), 0.18), wood, bow + tilt_b * Vector3(0, 0, 2.0) + Vector3(0, bh * 0.5 - 0.6, 0), tilt_b * Basis(Vector3.UP, PI / 4))
		# 뱃머리 판자 줄 · 갑판 · 부러진 단면
		for sd2: float in [-1.0, 1.0]:
			for k2 in 3:
				_mi(_box(Vector3(0.05, 0.1, 3.8)), dark, bow + tilt_b * Vector3(sd2 * (w * 0.45 + 0.01), bh - 1.1 - k2 * 0.6, 0) + Vector3(0, -0.6, 0), tilt_b)
		_mi(_box(Vector3(w * 0.8, 0.06, 3.8)), plank, bow + tilt_b * Vector3(0, bh - 0.58, 0) + Vector3(0, -0.6, 0) + Vector3(0, 0.01, 0), tilt_b)
		for k2 in 6:
			var hh2 := _rng.randf_range(0.4, 1.2)
			_mi(_box(Vector3(w * 0.13, hh2, 0.14)), dark if k2 % 2 == 0 else wood, bow + tilt_b * Vector3(-w * 0.38 + k2 * w * 0.15, bh - 0.6 + hh2 * 0.5 - 0.1, -2.0) + Vector3(0, -0.6, 0), tilt_b)
		# 뱃머리 장식 (뿔처럼 뻗은 기둥)
		_mi(_cyl(0.08, 0.2, 3.0, 8), wood, bow + tilt_b * Vector3(0, bh * 0.6, 4.2), tilt_b * Basis(Vector3(1, 0, 0), PI / 2 - 0.5))
		_block(Vector2(bow.x, bow.z), 3.4)
	# 선체 옆 판자 줄 · 구멍
	for sd: float in [-1.0, 1.0]:
		for k in 3:
			_mi(_box(Vector3(0.06, 0.12, length * 0.96)), dark, center + side * sd * (w * 0.5 + 0.01) + Vector3(0, deck - 0.5 - k * 0.75, 0), bas)
		var hole := center + side * sd * (w * 0.5 + 0.02) + axis * (length * 0.15 * sd) + Vector3(0, deck - 1.3, 0)
		_mi(_rbox(Vector3(0.05, 0.9, 1.6), 0.04), _mat(Color(0.03, 0.05, 0.06), 1.0), hole, bas)
	# 갑판 널빤지
	var n := int(length / 0.55)
	for k in n:
		var f := (float(k) + 0.5) / n - 0.5
		_mi(_box(Vector3(w - 0.5, 0.06, 0.5)), _wood(Color(0.5, 0.36, 0.23), Vector3(1, 0, 0)) if k % 3 != 0 else _wood(Color(0.36, 0.24, 0.15), Vector3(1, 0, 0)), center + axis * (f * length) + Vector3(0, deck + 0.01, 0), bas)
	# 난간 (군데군데 부서짐)
	for sd: float in [-1.0, 1.0]:
		var seg := 0.0
		while seg < length - 1.0:
			var ln := _rng.randf_range(1.5, 3.2)
			if _rng.randf() < 0.75:
				var c := center + axis * (seg - length * 0.5 + ln * 0.5) + side * sd * (w * 0.5 - 0.15) + Vector3(0, deck + 0.7, 0)
				_mi(_box(Vector3(0.12, 0.1, ln)), wood, c, bas)
				for e: float in [-0.5, 0.5]:
					_mi(_box(Vector3(0.12, 0.7, 0.12)), wood, c + axis * (e * ln) - Vector3(0, 0.35, 0), bas)
			seg += ln + _rng.randf_range(0.2, 0.9)
	# 부러진 돛대 + 찢어진 돛
	var mbase := center + side * (w * 0.5 - 0.6) + axis * (-length * 0.12) + Vector3(0, deck, 0)
	var tilt := Basis(axis, -0.28)
	_mi(_cyl(0.2, 0.28, 6.5, 12), wood, mbase + tilt * Vector3(0, 3.25, 0), tilt)
	_mi(_box(Vector3(4.2, 0.18, 0.18)), wood, mbase + tilt * Vector3(0, 5.2, 0), tilt * bas)
	var sail := QuadMesh.new()
	sail.size = Vector2(3.6, 2.6)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.86, 0.8, 0.66, 0.85)
	cloth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.roughness = 0.9
	_mi(sail, cloth, mbase + tilt * Vector3(0, 3.8, 0.12), tilt * bas)
	# 떨어져 나간 돛대 윗부분
	var fall := center + side * (w * 0.5 + 3.0) + axis * (length * 0.1)
	if _free_spot(fall.x, fall.z, 1.0):
		_mi(_cyl(0.18, 0.2, 4.2, 10), wood, Vector3(fall.x, ground_height(fall.x, fall.z) + 0.15, fall.z), Basis(axis, PI / 2.2) * bas)
		_block(Vector2(fall.x, fall.z), 2.0)
	# 이끼 · 산호가 붙은 선체
	for k in 6:
		var f := _rng.randf_range(-0.45, 0.45)
		var sd := -1.0 if k % 2 == 0 else 1.0
		var p := center + axis * (f * length) + side * sd * (w * 0.5 + 0.4)
		var mp := SphereMesh.new()
		mp.radius = _rng.randf_range(0.5, 0.9)
		mp.height = mp.radius
		_mi(mp, moss, Vector3(p.x, ground_height(p.x, p.z) + 0.1, p.z))
		if k < 3:
			_coral(Vector3(p.x, ground_height(p.x, p.z), p.z), Color(1.0, 0.5, 0.45).lerp(Color(0.8, 0.45, 1.0), k / 3.0), 0.9)
	# 갑판 아래 경사길 칸 받침 (나무 기둥)
	for sp in spaces:
		var b3: Vector3 = sp["base"]
		if sp.get("deck", false) and b3.y < deck - 0.2:
			for o: Vector3 in [Vector3(-0.8, 0, -0.8), Vector3(0.8, 0, 0.8), Vector3(-0.8, 0, 0.8), Vector3(0.8, 0, -0.8)]:
				var q := b3 + o
				var gy := natural_height(q.x, q.z)
				if b3.y - gy > 0.2:
					_mi(_cyl(0.13, 0.15, b3.y - gy + 0.2, 8), wood, Vector3(q.x, (b3.y + gy) * 0.5, q.z))
	for k in 7:
		var f := (float(k) / 6.0 - 0.5) * length
		var c := center + axis * f
		_block(Vector2(c.x, c.z), w * 0.5 + 0.6)


func _whale(at: Vector2, dir: Vector2) -> void:
	var bone := _smat(Color(0.84, 0.81, 0.73), "bone")
	var axis := Vector3(dir.x, 0, dir.y).normalized()
	var side := Vector3(-axis.z, 0, axis.x)
	var yaw := atan2(axis.x, axis.z)
	var ribs := 8
	var spine := []
	for k in ribs:
		var f := float(k) / (ribs - 1) - 0.5
		var want := Vector3(at.x, 0, at.y) + axis * (f * 15.0)
		var snap := _path_point(want.x, want.z)
		var p2: Vector2 = snap[0]
		var d2: Vector2 = snap[1]
		var p := Vector3(p2.x, 0, p2.y)
		var rside := Vector3(-d2.y, 0, d2.x)
		var r_in := 2.6 + 0.5 * sin((1.0 - (f + 0.5)) * PI * 0.9)
		var y := ground_height(p.x, p.z) - 0.7
		var t := TorusMesh.new()
		t.inner_radius = r_in
		t.outer_radius = r_in + 0.32
		t.rings = 28
		t.ring_segments = 8
		_mi(t, bone, Vector3(p.x, y, p.z), Basis(Vector3.UP, atan2(d2.x, d2.y)) * Basis(Vector3(1, 0, 0), PI / 2))
		spine.append(Vector3(p.x, y + r_in + 0.4, p.z))
		for sd: float in [-1.0, 1.0]:
			var foot := p + rside * sd * (r_in + 0.16)
			_block(Vector2(foot.x, foot.z), 0.6)
	# 등뼈 (마디마디)
	for k in spine.size() - 1:
		var a: Vector3 = spine[k]
		var b: Vector3 = spine[k + 1]
		var mid := (a + b) * 0.5
		var d := b - a
		_mi(_cyl(0.26, 0.26, d.length() * 0.62, 10), bone, mid, Basis(Quaternion(Vector3.UP, d.normalized())))
		var v := SphereMesh.new()
		v.radius = 0.42
		v.height = 0.7
		_mi(v, bone, a)
	# 꼬리 쪽 작은 뼈 · 머리뼈 (길 옆에)
	var tail: Vector3 = spine[spine.size() - 1]
	for k in 4:
		var q := tail + axis * (1.0 + k * 0.9)
		var gy := ground_height(q.x, q.z)
		var v := SphereMesh.new()
		v.radius = 0.32 - k * 0.05
		v.height = v.radius * 1.6
		_mi(v, bone, Vector3(q.x, maxf(gy + 0.2, tail.y - (k + 1) * 0.9), q.z))
	var head := Vector3(at.x, 0, at.y) - axis * 10.5 + side * 3.6
	var hp := _find_free(head.x, head.z, 1.6, 1.0)
	if hp.x != INF:
		var sk := SphereMesh.new()
		sk.radius = 1.0
		sk.height = 2.0
		var skull := _mi(sk, bone, hp + Vector3(0, 0.25, 0), Basis(Vector3.UP, yaw))
		skull.scale = Vector3(1.4, 0.7, 2.6)
		for sd: float in [-1.0, 1.0]:
			var jaw := _mi(_cyl(0.16, 0.24, 4.4, 8), bone, hp + side * sd * 1.1 - axis * 2.4 + Vector3(0, 0.2, 0),
				Basis(Vector3.UP, yaw) * Basis(Vector3(1, 0, 0), PI / 2 - 0.08))
			jaw.rotation.y += sd * 0.12
		_block(Vector2(hp.x, hp.z), 3.0)


func _giant_clam(at: Vector2) -> void:
	var p := _find_free(at.x, at.y, 2.2, 1.5)
	if p.x == INF:
		return
	var shell_m := _mat(Color(0.98, 0.78, 0.82), 0.35)
	var inner := _mat(Color(0.75, 0.55, 0.95), 0.3)
	if tidy:
		shell_m = _mat(Color(0.84, 0.76, 0.68), 0.5)      # 바랜 크림색 껍데기
		inner = _mat(Color(0.7, 0.56, 0.58), 0.4)
	var yaw := _rng.randf() * TAU
	var b := Basis(Vector3.UP, yaw)
	shell_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	inner.cull_mode = BaseMaterial3D.CULL_DISABLED
	var flip := b * Basis(Vector3(0, 0, 1), PI)
	var low := _mi(ReefKit.shell_mesh(), shell_m, p + b * Vector3(0, 0.45, -1.2), flip)
	low.scale = Vector3(2.2, 1.6, 2.4)
	var lip := _mi(ReefKit.shell_mesh(), inner, p + b * Vector3(0, 0.5, -1.1), flip)
	lip.scale = Vector3(2.0, 0.9, 2.2)
	var up := _mi(ReefKit.shell_mesh(), shell_m, p + b * Vector3(0, 0.55, -1.2), b * Basis(Vector3(1, 0, 0), -0.9))
	up.scale = Vector3(2.2, 1.6, 2.4)
	var pearl := SphereMesh.new()
	pearl.radius = 0.55
	pearl.height = 1.1
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.98, 0.96, 1.0)
	pm.roughness = 0.08
	pm.metallic = 0.3
	pm.emission_enabled = true
	pm.emission = Color(0.85, 0.95, 1.0)
	pm.emission_energy_multiplier = 0.9
	_mi(pearl, pm, p + b * Vector3(0, 0.55, -0.1))
	var l := OmniLight3D.new()
	l.light_color = Color(0.85, 0.95, 1.0)
	l.light_energy = 1.4
	l.omni_range = 4.0
	l.position = p + Vector3(0, 1.2, 0)
	add_child(l)
	bubbles_at(p + Vector3(0, 0.8, 0), 10, 0.4)
	_block(Vector2(p.x, p.z), 3.0)


# ── 크라켄 굴: 판 북쪽 끝 깊은 골짜기 속 빛나는 눈 + 잠든 촉수 ─────
signal tentacle_slammed           ## 촉수가 칸을 내려친 순간
const KRAKEN_SCALE := 10.0
const KRAKEN_TILT := 0.35          ## 앞으로 숙인 각도 (판을 내려다보게)
const KRAKEN_SLEEP_Y := -75.0      ## 잠들어 있을 때 (깊이 잠김)
const KRAKEN_AWAKE_Y := 15.0        ## 깨어나면: 판 북쪽 끝 위로 몸을 숙여 판을 내려다봄
var kraken_coils: Array = []      ## {tn, ph, y(뿌리 깊이), g(움켜쥔 정도), dir}
var kraken_body_mat: ShaderMaterial
var world_env: Environment
var last_strike: Node3D        ## 개발용: 마지막으로 내려친 촉수
var strike_slow := 1.0         ## 개발용: 내려치기 동작을 느리게 (장면 확인용)
var kraken_eyes: Array = []       ## 깨어날 때 연출용 (MeshInstance3D)
var kraken_arms: Array = []       ## [Node3D 뿌리, 기본 회전]
var kraken_root: Node3D


func _kraken_lair(at: Vector2) -> void:
	# 골짜기 속에 몸을 숨긴 크라켄: 머리(외투막) 꼭대기만 바위처럼 보이다가, 깨어나면 솟아올라 눈을 뜸
	# 판 북쪽 바깥 심연에 몸을 숨긴 거대 크라켄 (판만 한 크기). 처음엔 깊이 잠겨 있다가 솟아오름
	kraken_root = Node3D.new()
	kraken_root.position = Vector3(at.x, KRAKEN_SLEEP_Y, at.y - float(cfg.get("kraken_back", 30.0 * kraken_scale / KRAKEN_SCALE)))
	kraken_root.basis = Basis(Vector3.RIGHT, KRAKEN_TILT).scaled(Vector3.ONE * kraken_scale)
	add_child(kraken_root)
	# 몸통: 외투막 · 머리 · 눈두덩 · 팔 뿌리가 하나로 이어진 조각 (tools/make_kraken.py)
	var bm := ShaderMaterial.new()
	bm.shader = KrakenBodyShader
	bm.set_shader_parameter("pattern_scale", 1.2)
	bm.set_shader_parameter("skin_tex", KRAKEN_SKIN)
	bm.set_shader_parameter("skin_tex_amt", 0.75)
	bm.set_shader_parameter("skin_tex_scale", 0.45)
	bm.set_shader_parameter("rim_red", 1.1)
	var body := MeshInstance3D.new()
	body.mesh = KRAKEN_BODY
	body.material_override = bm
	kraken_root.add_child(body)
	kraken_body_mat = bm
	# 공격 카드처럼 몸을 감싼 초록 오라: 가장자리 빛 + 몸 둘레로 부푼 빛 껍질 두 겹 (안쪽 진하게, 바깥 넓고 은은하게)
	bm.set_shader_parameter("aura", 0.3)
	var inner := ShaderMaterial.new()
	inner.shader = KrakenAuraShader
	inner.set_shader_parameter("grow", 0.05)
	inner.set_shader_parameter("strength", 0.7)
	inner.set_shader_parameter("power", 0.6)
	var outer := ShaderMaterial.new()
	outer.shader = KrakenAuraShader
	outer.set_shader_parameter("grow", 0.42)
	outer.set_shader_parameter("strength", 0.32)
	outer.set_shader_parameter("power", 0.9)
	outer.set_shader_parameter("speed", 1.2)
	inner.set_shader_parameter("eye_mask", 1.0)
	outer.set_shader_parameter("eye_mask", 1.0)
	inner.next_pass = outer
	bm.next_pass = inner
	# 몸 뒤로 넓게 번지는 초록 빛무리 (카드 오라처럼 실루엣 둘레가 은은하게 빛남)
	var halo := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(9.0, 9.5)
	halo.mesh = hq
	var hm := ShaderMaterial.new()
	hm.shader = _halo_shader()
	halo.material_override = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position = Vector3(0, 0.9, -1.4)
	kraken_root.add_child(halo)
	# 눈: 눈두덩 구멍 속에 반쯤 묻힌 실제 문어 눈 (빛나지 않음)
	var em := ShaderMaterial.new()
	em.shader = KrakenEyeShader
	for sd: float in [-1.0, 1.0]:
		var eye := SphereMesh.new()
		eye.radius = 0.36
		eye.height = 0.72
		eye.radial_segments = 48
		eye.rings = 24
		var e := _mi(eye, em, Vector3(sd * 1.57, 0.74, 1.3), Basis(Vector3.UP, sd * 0.72), kraken_root)
		kraken_eyes.append(e)
		# 눈꺼풀: 몸과 같은 살갗의 반구가 눈 위쪽 절반을 덮고 코 쪽으로 기울어 → 노려보는 눈매
		var lid := SphereMesh.new()
		lid.radius = 0.41
		lid.height = 0.41
		lid.is_hemisphere = true
		lid.radial_segments = 40
		lid.rings = 12
		var lb := Basis(Vector3.UP, sd * 0.72) * Basis(Vector3.BACK, -sd * 0.42) * Basis(Vector3.RIGHT, -0.38)
		_mi(lid, bm, Vector3(sd * 1.57, 0.76, 1.3), lb, kraken_root)
	var gl := OmniLight3D.new()
	gl.light_color = Color(1.0, 0.62, 0.3)
	gl.light_energy = 0.0
	gl.omni_range = 40.0
	gl.position = Vector3(0, 1.5, 4.0)
	kraken_root.add_child(gl)
	kraken_eyes.append(gl)
	# 독 안개: 머리 둘레로 피어오르는 초록 독기
	_poison_mist(kraken_root, Vector3(0, 2.0, 0), 4.0, 70)
	# 판을 둘러싼 거대한 촉수 고리들 (바깥 바닷속에서 솟아 아치를 그리며 다시 들어감)
	_kraken_coils()
	# 골짜기 둘레 부서진 바위 · 뼈
	for k in 12:
		var x := at.x + _rng.randf_range(-11, 11)
		var z := at.y + _rng.randf_range(2.5, 4.5)
		if _free_spot(x, z, 0.8):
			_rock(Vector3(x, ground_height(x, z) - 0.3, z), _rng.randf_range(0.6, 1.3))
			_block(Vector2(x, z), 1.0)


## 크라켄 뒤 빛무리: 가운데가 진하고 가장자리로 부드럽게 사라지는 초록 빛 (항상 카메라를 봄, 맥동)
func _halo_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(0.2, 0.46, 0.48);   // 크라켄 뒤 물이 은은히 밝아 몸이 그림자처럼 떠 보이게
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p * vec2(1.0, 0.92));
	float g = exp(-r * r * 3.2) * (1.0 - smoothstep(0.8, 1.0, r));
	float pulse = 0.65 + 0.35 * sin(TIME * 1.2);
	float wob = 0.85 + 0.15 * sin(TIME * 2.0 + atan(p.y, p.x) * 3.0);
	ALBEDO = col * g * 0.55 * pulse * wob;
}
"""
	return sh


## 촉수 하나: 길이 1 짜리 곧은 관을 셰이더가 휘게 만듦 (마디 없이 매끈). 뿌리에서 +Y 로 뻗고 dir 쪽(+Z)으로 휨
## 돌려줌: {"root": MeshInstance3D, "mat": ShaderMaterial}
var _tube: ArrayMesh


func _tube_mesh() -> ArrayMesh:
	if _tube:
		return _tube
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 90
	var rad := 32
	for j in rings + 1:
		var y := float(j) / rings * 0.985
		for k in rad + 1:
			var a := float(k) / rad * TAU
			st.set_normal(Vector3(sin(a), 0, cos(a)))
			st.set_uv(Vector2(float(k) / rad, y))
			st.add_vertex(Vector3(sin(a), y, cos(a)))
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(0.5, 1.0))
	st.add_vertex(Vector3(0, 1.0, 0))
	var apex := (rings + 1) * (rad + 1)
	var w := rad + 1
	for j in rings:
		for k in rad:
			var i0 := j * w + k
			var i1 := i0 + 1
			var i3 := i0 + w
			var i2 := i3 + 1
			st.add_index(i0); st.add_index(i2); st.add_index(i1)
			st.add_index(i0); st.add_index(i3); st.add_index(i2)
	for k in rad:
		var i0 := rings * w + k
		st.add_index(i0); st.add_index(apex); st.add_index(i0 + 1)
	_tube = st.commit()
	return _tube


## 빨판 하나 (컵 모양, 반지름 1): 바깥으로 말린 두툼한 테 + 깊게 파인 안쪽. UV.x = 안쪽(0)~테두리(1), UV2.x = 1 (빨판 표시)
var _sucker: ArrayMesh


func _sucker_mesh() -> ArrayMesh:
	if _sucker:
		return _sucker
	# 컵 안쪽을 깊게 파고(가운데 -0.44) 테는 둥글게 부풀림 → 평평한 도넛이 아니라 빨아들이는 컵처럼
	var prof := [Vector2(0.0, -0.44), Vector2(0.14, -0.42), Vector2(0.3, -0.32), Vector2(0.46, -0.1), Vector2(0.58, 0.1),
		Vector2(0.68, 0.23), Vector2(0.8, 0.27), Vector2(0.92, 0.21), Vector2(1.0, 0.07), Vector2(1.06, -0.12), Vector2(1.1, -0.42)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 20
	var w := seg + 1
	for k in prof.size():
		var pr: Vector2 = prof[k]
		for j in w:
			var a := TAU * j / seg
			st.set_uv(Vector2(clampf(pr.x / 0.8, 0.0, 1.0), 0.0))
			st.set_uv2(Vector2(1.0, 0.0))
			st.add_vertex(Vector3(cos(a) * pr.x, pr.y, sin(a) * pr.x))
	for k in prof.size() - 1:
		for j in seg:
			var i0 := k * w + j
			var i1 := i0 + 1
			var i2 := i0 + w
			var i3 := i2 + 1
			st.add_index(i0); st.add_index(i1); st.add_index(i3)
			st.add_index(i0); st.add_index(i3); st.add_index(i2)
	st.generate_normals()
	_sucker = st.commit()
	return _sucker


func make_tentacle(n: int, r0: float, seg_len: float, dir: Vector3 = Vector3(0, 0, 1)) -> Dictionary:
	var length := n * seg_len
	var mat := ShaderMaterial.new()
	mat.shader = KrakenArmShader
	mat.set_shader_parameter("arm_steps", Settings.arm_steps())
	mat.set_shader_parameter("arm_len", length)
	mat.set_shader_parameter("radius", r0)
	mat.set_shader_parameter("tip", 0.1)
	mat.set_shader_parameter("segs", float(n))
	mat.set_shader_parameter("pattern_scale", 1.6 / maxf(r0, 0.3))
	mat.set_shader_parameter("skin_tex", KRAKEN_SKIN)
	mat.set_shader_parameter("skin_tex_amt", 0.75)
	mat.set_shader_parameter("skin_tex_scale", 0.55)
	mat.set_shader_parameter("rim_red", 0.8)
	var mi := MeshInstance3D.new()
	mi.mesh = _tube_mesh()
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-length, -length, -length) * 1.1, Vector3(length, length, length) * 2.2)
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() < 0.01:
		d = Vector3(0, 0, 1)
	mi.basis = Basis.looking_at(-d.normalized(), Vector3.UP)
	# 빨판 두 줄 (배 쪽, 엇갈려서). 끝으로 갈수록 작고 촘촘. 칸 옆에서 삐죽 나온 작은 촉수는 빨판 없이 (수십 개가 한꺼번에 나와서)
	var cups := []
	if r0 < 0.6:
		return {"root": mi, "mat": mat}
	var u := 0.05
	var row := 0
	while u < 0.96:
		var r := r0 * lerpf(1.0, 0.1, pow(u, 0.85))
		# 줄이 살짝 구불구불하고, 크기도 조금씩 달라서 찍어낸 느낌이 안 나게
		var ang := (0.4 if row % 2 == 0 else -0.4) + sin(u * 23.0) * 0.03 + _rng.randf_range(-0.025, 0.025)
		cups.append(Vector3(u, ang, 0.3 * _rng.randf_range(0.92, 1.06)))
		u += r * 0.46 / length
		row += 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _sucker_mesh()
	mm.instance_count = cups.size()
	for k in cups.size():
		var c: Vector3 = cups[k]
		mm.set_instance_transform(k, Transform3D.IDENTITY)
		mm.set_instance_custom_data(k, Color(c.x, c.y, c.z, 0.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.custom_aabb = mi.custom_aabb
	mi.add_child(mmi)
	return {"root": mi, "mat": mat}


## 촉수 자세: 뿌리를 pitch 만큼 기울이고(dir 쪽 +), 끝으로 갈수록 curl 만큼 더 말기 (+ 출렁임)
func _pose_tentacle(tn: Dictionary, _axis: Vector3, pitch: float, curl: float, wave: float, t: float) -> void:
	var m: ShaderMaterial = tn["mat"]
	m.set_shader_parameter("pitch", pitch)
	m.set_shader_parameter("curl", curl)
	m.set_shader_parameter("wave", wave)
	m.set_shader_parameter("wtime", t)


# ── 크라켄이 노린 칸 표시: 바닥에 번지는 붉은 빛 + 칸 옆 땅에서 꿈틀대는 촉수 끝 ──────────
var _dangers := {}      ## 칸 → {"mark": MeshInstance3D, "tn": 촉수, "dir": 칸 쪽 방향, "root": 뿌리 위치, "t0": 시작 시간}


func mark_danger(i: int, light: bool = true) -> void:
	if _dangers.has(i):
		return
	var top: Vector3 = spaces[i]["pos"]
	var q := QuadMesh.new()
	q.size = Vector2(tile_size * 2.4, tile_size * 2.4)
	q.orientation = PlaneMesh.FACE_Y
	var m := ShaderMaterial.new()
	m.shader = DangerShader
	var mark := _mi(q, m, top + Vector3(0, 0.3, 0))
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 칸 윗면에도 붉은 빛 (받침이 높아 바닥 빛만으로는 멀리서 안 보임)
	var q2 := QuadMesh.new()
	q2.size = Vector2(tile_size * 1.08, tile_size * 1.08)
	q2.orientation = PlaneMesh.FACE_Y
	var m2 := ShaderMaterial.new()
	m2.shader = DangerShader
	m2.set_shader_parameter("fill_k", 1.25)   # 불빛 없이도 칸이 붉게 보이게
	var on_top := _mi(q2, m2, Vector3(0, TILE_H - 0.3 + 0.02, 0), Basis(Vector3.UP, float(spaces[i]["yaw"])), mark)
	on_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.18, 0.1)
	lt.light_energy = 0.0
	lt.omni_range = 3.4
	lt.position = Vector3(0, 0.9, 0)
	lt.omni_range = 4.0
	lt.visible = light      # 수십 칸을 한꺼번에 노릴 때는 몇 칸만 실제 불빛 (나머지는 붉은 빛 무늬만)
	mark.add_child(lt)
	var lp := create_tween().set_loops()
	lp.tween_property(lt, "light_energy", 2.6, 0.45).set_trans(Tween.TRANS_SINE)
	lp.tween_property(lt, "light_energy", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	mark.tree_exiting.connect(lp.kill)
	m.set_shader_parameter("strength", 0.0)
	create_tween().tween_method(func(v: float) -> void:
		m.set_shader_parameter("strength", v)
		m2.set_shader_parameter("strength", v), 0.0, 1.0, 0.5)
	# 칸 옆 땅 (길 바깥쪽)에서 촉수 끝이 삐죽
	var side := Basis(Vector3.UP, float(spaces[i]["yaw"])).x
	var best := top + side * 3.0
	for sd: float in [1.0, -1.0]:
		var c := top + side * sd * 3.0
		if _free_spot(c.x, c.z, 0.3):
			best = c
			break
	best.y = ground_height(best.x, best.z) - 0.25
	var dir := Vector3(top.x - best.x, 0, top.z - best.z).normalized()
	var tn := make_tentacle(7, 0.5, 0.55, dir)
	var root: Node3D = tn["root"]
	root.position = best + Vector3(0, -4.5, 0)
	add_child(root)
	var axis := Vector3.UP.cross(dir).normalized()
	_dangers[i] = {"mark": mark, "tn": tn, "dir": dir, "axis": axis, "root": best, "t0": _time}
	_pose_tentacle(tn, axis, -0.15, -0.35, 0.3, _time)
	create_tween().tween_property(root, "position:y", best.y, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bubbles_at(best, 14, 0.4, true)
	_dust(best, 0.6)


## 붉은 칸 전부 거두기 (크라켄이 배를 띄울 때)
func clear_all_dangers() -> void:
	for i in _dangers.keys():
		var d: Dictionary = _dangers[i]
		var root: Node3D = d["tn"]["root"]
		_clear_danger(i)
		if is_instance_valid(root):
			var t := create_tween()
			t.tween_property(root, "position:y", root.position.y - 5.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			t.tween_callback(root.queue_free)


func danger_tiles() -> Array:
	return _dangers.keys()


func _clear_danger(i: int) -> void:
	if not _dangers.has(i):
		return
	var d: Dictionary = _dangers[i]
	_dangers.erase(i)
	var mark: MeshInstance3D = d["mark"]
	var m := mark.material_override as ShaderMaterial
	var t := create_tween()
	t.tween_method(func(v: float) -> void: m.set_shader_parameter("strength", v), 1.0, 0.0, 0.4)
	t.tween_callback(mark.queue_free)


## 노린 칸을 내려침: 촉수가 땅에서 솟구쳐 뒤로 젖혔다가 칸 위로 쾅. await 가능, 끝나면 들어감
func tentacle_strike(i: int, delay: float = 0.0) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	var top: Vector3 = spaces[i]["pos"]
	var d: Dictionary
	if _dangers.has(i):
		d = _dangers[i]
		(d["tn"]["root"] as Node3D).queue_free()
	else:
		var side := Basis(Vector3.UP, float(spaces[i]["yaw"])).x
		var b := top + side * 3.0
		b.y = ground_height(b.x, b.z) - 0.25
		var dir0 := Vector3(top.x - b.x, 0, top.z - b.z).normalized()
		d = {"root": b, "dir": dir0, "axis": Vector3.UP.cross(dir0).normalized()}
	_clear_danger(i)
	# 칸 옆 땅에서 굵은 촉수가 솟구쳐 뒤로 젖혔다가, 칸 위로 휘어지며 쾅 덮침 (끝은 살짝 말려 올라감).
	# 자세값은 tools 로 맞춤: 길이 7.5, 굵기 1.0, 뿌리는 칸 바닥보다 0.9 아래 · 옆으로 3 m
	var base: Vector3 = d["root"]
	base.y = top.y - 0.9
	var tn := make_tentacle(1, 1.0, 7.5, d["dir"])
	var root: Node3D = tn["root"]
	var mat: ShaderMaterial = tn["mat"]
	mat.set_shader_parameter("tip", 0.22)
	mat.set_shader_parameter("hook_at", 0.2)
	root.position = base + Vector3(0, -9.0, 0)
	add_child(root)
	last_strike = root
	# 자세: [pitch, curl(=굽힘 총량), hook, tipback, wave]
	var straight := [0.0, 0.0, 0.0, 0.0, 0.15]      # 땅을 뚫고 나올 때는 곧게 (한 구멍에서 나오게)
	var raised := [-0.25, 0.9, 0.0, -0.5, 0.25]
	var wound := [-0.6, 1.5, 0.0, -0.9, 0.1]
	var slammed := [0.5, 0.0, 1.2, 1.0, 0.0]
	var pose := func(a: Array, b: Array, f: float, extra_wave: float = 0.0) -> void:
		mat.set_shader_parameter("pitch", lerpf(a[0], b[0], f))
		mat.set_shader_parameter("curl", lerpf(a[1], b[1], f))
		mat.set_shader_parameter("hook", lerpf(a[2], b[2], f))
		mat.set_shader_parameter("tipback", lerpf(a[3], b[3], f))
		mat.set_shader_parameter("wave", lerpf(a[4], b[4], f) + extra_wave)
		mat.set_shader_parameter("wtime", _time)
	pose.call(straight, straight, 0.0)
	# 1) 땅이 터지며 곧게 솟구치고, 다 나올 즈음 끝이 갈고리처럼 말림
	_dust(base, 1.2)
	bubbles_at(base, 30, 0.8, true)
	var rise := create_tween().set_parallel(true)
	rise.tween_property(root, "position:y", base.y, 0.5 * strike_slow).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	rise.tween_method(func(f: float) -> void:
		pose.call(straight, raised, smoothstep(0.35, 1.0, f))
		mat.set_shader_parameter("glow", f * 0.6), 0.0, 1.0, 0.55)
	await rise.finished
	# 2) 뒤로 크게 젖히며 힘을 모음
	var wind := create_tween()
	wind.tween_method(func(f: float) -> void: pose.call(raised, wound, f), 0.0, 1.0, 0.35 * strike_slow).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await wind.finished
	# 3) 채찍처럼 휘어지며 칸 위로 쾅
	var slam := create_tween()
	slam.tween_method(func(f: float) -> void: pose.call(wound, slammed, f * f), 0.0, 1.0, 0.22 * strike_slow)
	await slam.finished
	_dust(top, 1.6)
	bubbles_at(top, 40, 1.0, true)
	_impact_ring(top)
	tentacle_slammed.emit()
	# 4) 칸을 누른 채 꿈틀 (끝이 말렸다 펴졌다)
	var squirm := create_tween()
	squirm.tween_method(func(f: float) -> void:
		pose.call(slammed, slammed, 0.0)
		mat.set_shader_parameter("tipback", 1.0 + sin(f * 10.0) * 0.25 * (1.0 - f))
		mat.set_shader_parameter("hook", 1.2 + sin(f * 7.0 + 1.0) * 0.06 * (1.0 - f))
		mat.set_shader_parameter("glow", 0.6 * (1.0 - f)), 0.0, 1.0, 0.75)
	await squirm.finished
	# 5) 들어 올리며 땅속으로 스르륵
	var back := create_tween().set_parallel(true)
	back.tween_method(func(f: float) -> void:
		if f < 0.5:
			pose.call(slammed, raised, f * 2.0)
		else:
			pose.call(raised, straight, (f - 0.5) * 2.0), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	back.tween_property(root, "position:y", base.y - 9.0, 0.8 * strike_slow).set_delay(0.25 * strike_slow).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	back.finished.connect(root.queue_free)
	_dust(base, 0.7)


## 하트를 다 잃은 말: 촉수가 휘감아 땅속으로 끌고 감
func tentacle_drag(node: Node3D) -> void:
	var p := node.position
	var side := Vector3(1, 0, 0.3).normalized()
	var base := p + side * 1.7
	base.y = ground_height(base.x, base.z) - 0.2
	var dir := Vector3(p.x - base.x, 0, p.z - base.z).normalized()
	var axis := Vector3.UP.cross(dir).normalized()
	var tn := make_tentacle(9, 0.6, 0.7, dir)
	var root: Node3D = tn["root"]
	root.position = base + Vector3(0, -7.0, 0)
	add_child(root)
	_dust(base, 1.0)
	bubbles_at(base, 24, 0.7, true)
	var rise := create_tween().set_parallel(true)
	rise.tween_property(root, "position:y", base.y, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_method(func(f: float) -> void: _pose_tentacle(tn, axis, lerpf(0.0, 0.25, f), lerpf(0.0, 0.55, f), 0.15, _time), 0.0, 1.0, 0.5)
	await rise.finished
	# 휘감기 (말 쪽으로 감겨 들어감) + 말이 버둥
	var wrap := create_tween().set_parallel(true)
	wrap.tween_method(func(f: float) -> void: _pose_tentacle(tn, axis, 0.25 + f * 0.25, 0.55 + f * 0.55, 0.1, _time), 0.0, 1.0, 0.45)
	wrap.tween_property(node, "rotation:z", 0.35, 0.12)
	await wrap.finished
	var wig := create_tween().set_loops(3)
	wig.tween_property(node, "rotation:z", -0.3, 0.08)
	wig.tween_property(node, "rotation:z", 0.3, 0.08)
	await get_tree().create_timer(0.5, false).timeout
	# 끌고 내려감
	bubbles_at(p, 40, 1.0, true)
	_dust(p, 1.4)
	var down := create_tween().set_parallel(true)
	down.tween_property(root, "position:y", base.y - 9.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	down.tween_property(node, "position", base + Vector3(0, -4.0, 0), 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	down.tween_property(node, "rotation:y", node.rotation.y + TAU * 1.5, 0.75)
	await down.finished
	node.visible = false
	root.queue_free()


## 모래 먼지가 확 퍼짐
func _dust(p: Vector3, amount: float) -> void:
	var cp := CPUParticles3D.new()
	cp.one_shot = true
	cp.amount = int(40 * amount)
	cp.lifetime = 1.6
	cp.explosiveness = 0.9
	cp.direction = Vector3.UP
	cp.spread = 80.0
	cp.initial_velocity_min = 1.0 * amount
	cp.initial_velocity_max = 3.2 * amount
	cp.gravity = Vector3(0, -0.6, 0)
	cp.damping_min = 1.5
	cp.damping_max = 2.5
	cp.scale_amount_min = 0.6
	cp.scale_amount_max = 1.8
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.7)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.68, 0.56, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	q.material = m
	cp.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.75))
	g.set_color(1, Color(1, 1, 1, 0.0))
	cp.color_ramp = g
	cp.position = p + Vector3(0, 0.2, 0)
	add_child(cp)
	cp.emitting = true
	cp.finished.connect(cp.queue_free)


## 내려친 자리에서 퍼지는 충격파 고리
func _impact_ring(p: Vector3) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 1.1
	t.rings = 32
	t.ring_segments = 6
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.95, 1.0, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := _mi(t, m, p + Vector3(0, 0.1, 0))
	mi.scale = Vector3(0.5, 0.3, 0.5)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(4.5, 0.15, 4.5), 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.6)
	tw.finished.connect(mi.queue_free)


## 판을 움켜쥔 촉수들: 판 바깥 깊은 곳에서 솟아 테두리를 넘어와 판 가장자리를 꽉 누름.
## 모양(크기 1 기준): 길이 44, 굵기 4.4, 뿌리는 테두리 10.3 바깥 · 6.9 아래, 끝은 판 안쪽 10 까지 착 붙음
const GRIP_LEN := 44.0
const GRIP_R := 6.0      ## 굵게 (2026-12-08: 4.4 → 6.0)
const GRIP_OUT := 10.3
const GRIP_DEPTH := 6.9
const GRIP_POSE := {"pitch": -0.15, "curl": 0.0, "hook": 2.6, "tipback": 0.9}


## 판 테두리를 움켜쥐는 촉수 고리들의 자리 [테두리 위 지점, 판 안쪽 방향, 크기]
func _coil_defs() -> Array:
	# 예전 큰 판(56 x 48) 기준으로 정한 자리를 지금 판(또는 물 위 섬) 크기에 맞춰 줄임. 큰 판이면 그대로
	var ref := (island + Vector2(1.5, 1.5)) if surface else Vector2(half_w, half_d)
	if not surface and half_w >= 50.0:
		return _coil_defs_base()
	var fx := ref.x / 56.0
	var fz := ref.y / 48.0
	var fs := clampf(ref.x / 56.0 * 1.35, 0.4, 1.0)
	var out := []
	if tidy:
		# 깔끔한 판: 네 모서리에서만 판을 움켜쥠 (가장자리 열 군데에서 파고들면 시선이 테두리로 쏠림)
		for c in [[-1.0, -1.0, 1.45], [1.0, -1.0, 1.45], [-1.0, 1.0, 1.25], [1.0, 1.0, 1.25]]:
			out.append([Vector2(c[0] * (ref.x - 1.0), c[1] * (ref.y - 1.0)), Vector2(-c[0], -c[1] * 0.8), float(c[2]) * fs])
		return out
	for d in _coil_defs_base():
		var e: Vector2 = d[0]
		var ex := e.x * fx if absf(absf(e.x) - 56.0) > 3.0 else signf(e.x) * ref.x
		var ez := e.y * fz if absf(absf(e.y) - 48.0) > 3.0 else signf(e.y) * ref.y
		if absf(absf(e.x) - 54.0) < 0.1:
			ex = signf(e.x) * (ref.x - 2.0)
		if absf(absf(e.y) - 46.0) < 0.1:
			ez = signf(e.y) * (ref.y - 2.0)
		out.append([Vector2(ex, ez), d[1], float(d[2]) * fs])
	return out


func _coil_defs_base() -> Array:
	var half_w := 56.0 if (surface or self.half_w < 50.0) else self.half_w
	var half_d := 48.0 if (surface or self.half_w < 50.0) else self.half_d
	return [
		[Vector2(-26.0, -half_d), Vector2(0.2, 1.0), 1.5], [Vector2(26.0, -half_d), Vector2(-0.2, 1.0), 1.5],
		[Vector2(-half_w, -30.0), Vector2(1.0, 0.15), 1.25], [Vector2(-half_w, 4.0), Vector2(1.0, -0.1), 1.1],
		[Vector2(half_w, -22.0), Vector2(-1.0, 0.1), 1.2], [Vector2(half_w, 10.0), Vector2(-1.0, -0.05), 1.3],
		[Vector2(-30.0, half_d), Vector2(0.15, -1.0), 1.0], [Vector2(22.0, half_d), Vector2(-0.1, -1.0), 1.15],
		[Vector2(-half_w + 2.0, half_d - 2.0), Vector2(1.0, -1.0), 1.0], [Vector2(half_w - 2.0, half_d - 2.0), Vector2(-1.0, -1.0), 0.95],
	]


## 칸 자리(xz)가 촉수가 걸쳐 눕는 자리 근처인지 (상점 천막 같은 키 큰 것이 촉수를 뚫고 나오지 않게)
func _under_coil(p: Vector2, margin: float = 4.5) -> bool:
	for d in _coil_defs():
		var edge: Vector2 = d[0]
		var dir2: Vector2 = (d[1] as Vector2).normalized()
		var sz: float = d[2]
		var a := edge - dir2 * GRIP_OUT * sz
		var b := edge + dir2 * 7.5 * sz
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < margin * sz:
			return true
	return false


func _kraken_coils() -> void:
	var defs := _coil_defs()
	for k in defs.size():
		var edge: Vector2 = defs[k][0]
		var dir2: Vector2 = (defs[k][1] as Vector2).normalized()
		var sz: float = defs[k][2]
		var dir := Vector3(dir2.x, 0, dir2.y)
		# 작은 판에선 촉수를 더 가늘게 (굵으면 위에서 볼 때 소시지처럼 뭉툭해 보임)
		var thin := 1.0 if (surface or half_w >= 50.0) else 0.92
		var tn := make_tentacle(1, GRIP_R * sz * thin, GRIP_LEN * sz, dir)
		var m: ShaderMaterial = tn["mat"]
		m.set_shader_parameter("pattern_scale", 0.4 / (sz * thin))
		m.set_shader_parameter("aura", 0.6)
		m.set_shader_parameter("tip", 0.09)
		m.set_shader_parameter("hook_at", 0.32)
		var root: Node3D = tn["root"]
		var at := edge - dir2 * GRIP_OUT * sz
		root.position = Vector3(at.x, KRAKEN_SLEEP_Y, at.y)
		add_child(root)
		_poison_mist(root, Vector3(0, GRIP_DEPTH * sz, 0), 3.0 * sz, 14)
		var hit := edge + dir2 * 7.0 * sz
		kraken_coils.append({"tn": tn, "ph": k * 1.7, "y": -GRIP_DEPTH * sz, "g": 0.0, "dir": dir,
			"hit": Vector3(hit.x, 0.3, hit.y)})
		_pose_coil(kraken_coils[k], 0.0)


## 크라켄 두 눈 사이 (깨어난 자세 기준) — 카메라 연출용
func kraken_eye_pos() -> Vector3:
	var p := Vector3(kraken_root.position.x, kraken_awake_y, kraken_root.position.z)
	return p + Basis(Vector3.RIGHT, KRAKEN_TILT).scaled(Vector3.ONE * kraken_scale) * Vector3(0, 0.74, 1.3)


## g = 0: 곧게 선 촉수, 1: 판을 움켜쥔 자세. 움켜쥔 채로 천천히 조였다 풀었다
func _pose_coil(c: Dictionary, t: float) -> void:
	var g: float = c["g"]
	var ph: float = c["ph"]
	var m: ShaderMaterial = c["tn"]["mat"]
	var squeeze := sin(t * 0.45 + ph) * 0.5 + 0.5
	m.set_shader_parameter("pitch", lerpf(sin(t * 0.6 + ph) * 0.12, GRIP_POSE["pitch"], g))
	m.set_shader_parameter("curl", lerpf(0.15, GRIP_POSE["curl"], g))
	m.set_shader_parameter("hook", GRIP_POSE["hook"] * g + squeeze * 0.07 * g)
	m.set_shader_parameter("tipback", GRIP_POSE["tipback"] * g - squeeze * 0.06 * g)
	m.set_shader_parameter("wave", 0.25 * (1.0 - g))
	m.set_shader_parameter("wtime", t * 0.25 + ph)
	# 솟아오르는 동안: 곧게 뻗지 않고 둥글게 말렸다 풀렸다 하며 흐물흐물 꿈틀
	var w: float = c.get("w", 0.0)
	# 깨어난 뒤에도 움켜쥔 채로 계속 흐물흐물 (끝은 판에 붙인 채 몸통만 물결)
	var idle: float = c.get("idle", 0.0)
	m.set_shader_parameter("wiggle", 0.5 * w + 0.2 * idle)
	m.set_shader_parameter("wig_t", t * (4.2 * w + 1.9 * (1.0 - w)) + ph * 2.0)
	m.set_shader_parameter("sway", 1.4 * w + 0.6 * idle)
	if idle > 0.0:
		m.set_shader_parameter("pitch", lerpf(sin(t * 0.6 + ph) * 0.12, GRIP_POSE["pitch"], g) + idle * sin(t * 0.85 + ph * 1.3) * 0.05)
	if w > 0.0:
		m.set_shader_parameter("curl", lerpf(0.15, GRIP_POSE["curl"], g) + w * (1.1 + 0.35 * sin(t * 1.6 + ph)))
		m.set_shader_parameter("pitch", lerpf(sin(t * 0.6 + ph) * 0.12, GRIP_POSE["pitch"], g) + w * sin(t * 1.9 + ph) * 0.3)


## 가장자리가 부드럽게 사라지는 둥근 점 (입자가 네모로 보이지 않게)
var _soft: GradientTexture2D
func _soft_dot() -> GradientTexture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.add_point(0.5, Color(1, 1, 1, 0.35))
		g.set_color(1, Color(1, 1, 1, 0))
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 64
		_soft.height = 64
	return _soft


## 초록 독 안개 (위로 피어오르며 흩어짐)
func _poison_mist(parent: Node3D, at: Vector3, spread: float, amount: int) -> void:
	var cp := CPUParticles3D.new()
	cp.amount = amount
	cp.lifetime = 5.0
	cp.preprocess = 4.0
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cp.emission_sphere_radius = spread
	cp.direction = Vector3.UP
	cp.spread = 35.0
	cp.initial_velocity_min = 0.3
	cp.initial_velocity_max = 0.9
	cp.gravity = Vector3(0, 0.15, 0)
	cp.scale_amount_min = 1.5
	cp.scale_amount_max = 3.5
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 1.2)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.5, 0.2, 0.2)
	m.albedo_texture = _soft_dot()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.emission_enabled = true
	m.emission = Color(0.06, 0.16, 0.04)
	q.material = m
	cp.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.add_point(0.25, Color(1, 1, 1, 0.8))
	g.set_color(1, Color(1, 1, 1, 0.0))
	cp.color_ramp = g
	cp.position = at
	parent.add_child(cp)


## 잠든 크라켄은 바닥 밑 깊은 곳에 있어 안 보이는데도 매 프레임 그리고 있었음 (삼각형 50 만 개쯤) → 깨어날 때까지 꺼 둠
func kraken_show(on: bool) -> void:
	if kraken_root:
		kraken_root.visible = on
	for c: Dictionary in kraken_coils:
		(c["tn"]["root"] as Node3D).visible = on


## 크라켄이 깨어남: 눈이 번쩍, 촉수가 솟아오름 (await 가능)
func kraken_awaken() -> void:
	if kraken_root == null:
		return
	kraken_show(true)
	for e in kraken_eyes:
		if e is OmniLight3D:
			create_tween().tween_property(e, "light_energy", 2.2, 2.0)
	if kraken_body_mat:
		var g := create_tween()
		g.tween_method(func(v: float) -> void: kraken_body_mat.set_shader_parameter("glow", v), 0.0, 0.8, 1.2)
		g.tween_method(func(v: float) -> void: kraken_body_mat.set_shader_parameter("glow", v), 0.8, 0.0, 1.6)
	var up := create_tween().set_parallel(true)
	up.tween_property(kraken_root, "position:y", kraken_awake_y, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# 촉수들이 판 바깥에서 꿈틀거리며 (반쯤만) 솟아올랐다가 → 테두리를 넘어 판을 콱 움켜쥠
	for k in kraken_coils.size():
		var c: Dictionary = kraken_coils[k]
		var root: Node3D = c["tn"]["root"]
		c["w"] = 1.0
		var half_y: float = float(c["y"]) - GRIP_LEN * 0.4 * (float(c["y"]) / -GRIP_DEPTH)
		up.tween_property(root, "position:y", half_y, 1.3).set_delay(0.15 + k * 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var grab := create_tween()
		grab.tween_interval(1.95 + k * 0.08)
		# 움켜쥐기: 휘감듯 넘어와 (가속) 판을 콱 → 꿈틀거림은 한 번에 멈추지 않고 서서히 잦아들며 평소 흐물거림으로
		grab.tween_method(func(v: float) -> void: c["g"] = v, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		grab.parallel().tween_method(func(v: float) -> void: c["w"] = v, 1.0, 0.25, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		grab.parallel().tween_property(root, "position:y", float(c["y"]), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		grab.tween_callback(func() -> void:
			_dust(c["hit"], 1.6)
			_impact_ring(c["hit"]))
		grab.tween_method(func(v: float) -> void:
			c["w"] = 0.25 * (1.0 - v)
			c["idle"] = v, 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await up.finished


# ── 더 많은 볼거리 (가라앉은 섬) ─────────────────────────────
func _glow_mat(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.roughness = 0.2
	_glows.append([m, energy, _rng.randf() * TAU])
	return m


func _light(p: Vector3, c: Color, energy: float, rng_: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng_
	l.position = p
	add_child(l)


## 무너진 바닷속 마을: 돌집 몇 채 + 우물 + 낮은 돌담
func _village(at: Vector2) -> void:
	var stone := _smat(Color(0.72, 0.68, 0.6), "masonry")
	var stone_r := _smat(Color(0.72, 0.68, 0.6), "masonry", 1.5)
	var wood := _smat(Color(0.42, 0.28, 0.17), "wood")
	var stone2 := _smat(Color(0.6, 0.58, 0.52), "stone")
	# 깔끔한 판: 물에 오래 잠겨 바랜 기와 (쨍한 주황 대신)
	var roof_c := Color(0.56, 0.38, 0.31) if tidy else Color(0.74, 0.36, 0.25)
	var roof := _smat(roof_c, "roof", 0.0, 0.5)
	var roof_r := _smat(roof_c, "roof", 1.2, 0.5)
	var dark := _mat(Color(0.05, 0.07, 0.08), 1.0)
	var moss := _mat(Color(0.32, 0.56, 0.38), 0.9)
	# 우물 (깔끔한 판은 집들 앞 · 판 쪽)
	var wp := _find_free(at.x, at.y + (2.8 if tidy else 0.0), 1.4, 1.0)
	if wp.x != INF:
		var ring := _cyl(1.0, 1.05, 0.9, 20)
		ring.cap_top = false
		var rm := _mat(Color(0.72, 0.68, 0.6), 0.8).duplicate() as StandardMaterial3D
		rm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mi(ring, rm, wp + Vector3(0, 0.45, 0))
		_mi(_cyl(0.9, 0.9, 0.05, 20), _glow_mat(Color(0.25, 0.85, 0.8), 1.2), wp + Vector3(0, 0.6, 0))
		for sd: float in [-1.0, 1.0]:
			_mi(_box(Vector3(0.16, 2.0, 0.16)), wood, wp + Vector3(sd * 0.95, 1.0, 0))
		_mi(_box(Vector3(2.4, 0.12, 1.2)), roof, wp + Vector3(0, 2.05, 0), Basis(Vector3(1, 0, 0), 0.15))
		_block(Vector2(wp.x, wp.z), 1.6)
	# 돌집
	var house_at := []
	if tidy:
		for o: Vector2 in [Vector2(-3.4, 0.5), Vector2(0.2, -0.7), Vector2(3.6, 0.4)]:
			house_at.append(Vector2(at.x + o.x, at.y + o.y))
	else:
		for k in 6:
			var a := TAU * k / 6.0 + 0.4
			house_at.append(Vector2(at.x + cos(a) * 5.5, at.y + sin(a) * 5.5))
	for k in house_at.size():
		var hp := _find_free(house_at[k].x, house_at[k].y, 1.9, 1.5)
		if hp.x == INF:
			continue
		var face := atan2(at.x - hp.x, at.y - hp.z)   # 문이 마을 가운데를 보게
		if tidy:
			face = _rng.randf_range(-0.25, 0.25)        # 문이 남쪽(판 · 카메라 쪽)을 보게
		var b := Basis(Vector3.UP, face)
		var round_ := k % 2 == 0
		var wall_h := _rng.randf_range(1.8, 2.6)
		var broken := k % 3 == 1
		if round_:
			var wall := _cyl(1.45, 1.55, wall_h, 18)
			_mi(wall, stone_r, hp + Vector3(0, wall_h * 0.5, 0), b)
		else:
			_mi(_rbox(Vector3(2.8, wall_h, 2.6), 0.12), stone, hp + Vector3(0, wall_h * 0.5, 0), b)
		# 바닥 돌 단
		if round_:
			_mi(_cyl(1.68, 1.72, 0.3, 18), stone2, hp + Vector3(0, 0.15, 0), b)
		else:
			_mi(_rbox(Vector3(3.05, 0.3, 2.85), 0.06), stone2, hp + Vector3(0, 0.15, 0), b)
		# 문: 어두운 안쪽 + 돌 문틀 · 상인방 + 반쯤 열린 나무 문짝
		var dz := 1.52 if round_ else 1.3
		_mi(_rbox(Vector3(0.8, 1.3, 0.2), 0.04), dark, hp + b * Vector3(0, 0.65, dz - 0.02), b)
		for sd: float in [-1.0, 1.0]:
			_mi(_rbox(Vector3(0.18, 1.4, 0.3), 0.04), stone2, hp + b * Vector3(sd * 0.49, 0.7, dz), b)
		_mi(_rbox(Vector3(1.3, 0.22, 0.34), 0.05), stone2, hp + b * Vector3(0, 1.5, dz), b)
		_mi(_rbox(Vector3(0.74, 1.24, 0.07), 0.02), wood, hp + b * Vector3(-0.62, 0.64, dz + 0.42), b * Basis(Vector3.UP, -1.1))
		# 창문: 어두운 안쪽 + 돌 창턱 + 나무 살
		for sd: float in [-1.0, 1.0]:
			var wx := sd * (1.5 if round_ else 1.38)
			_mi(_box(Vector3(0.12, 0.45, 0.45)), dark, hp + b * Vector3(wx, wall_h * 0.62, 0), b)
			_mi(_rbox(Vector3(0.24, 0.1, 0.66), 0.03), stone2, hp + b * Vector3(wx + sd * 0.03, wall_h * 0.62 - 0.28, 0), b)
			_mi(_rbox(Vector3(0.22, 0.1, 0.66), 0.03), stone2, hp + b * Vector3(wx + sd * 0.03, wall_h * 0.62 + 0.28, 0), b)
			_mi(_box(Vector3(0.05, 0.45, 0.05)), wood, hp + b * Vector3(wx + sd * 0.06, wall_h * 0.62, 0), b)
		# 지붕 (몇 채는 무너짐)
		if broken:
			for q in 4:
				var rp := hp + b * Vector3(_rng.randf_range(-1.6, 1.6), 0.15, _rng.randf_range(1.8, 2.6))
				_mi(_box(Vector3(0.5, 0.3, 0.4)), stone2, rp, Basis(Vector3.UP, _rng.randf() * TAU))
			_mi(_cyl(0.0, 1.0, 0.9, 12), roof_r, hp + Vector3(1.6, 0.35, -1.4), Basis(Vector3(0, 0, 1), 1.9))
		elif round_:
			_mi(_cyl(0.0, 1.85, 1.5, 18), roof_r, hp + Vector3(0, wall_h + 0.75, 0))
			_mi(_cyl(1.6, 1.6, 0.06, 18), moss, hp + Vector3(0, wall_h + 0.03, 0))
		else:
			for sd: float in [-1.0, 1.0]:
				_mi(_box(Vector3(3.3, 0.14, 1.95)), roof, hp + b * Vector3(0, wall_h + 0.5, sd * 0.74), b * Basis(Vector3(1, 0, 0), sd * 0.62))
				# 박공벽 (지붕 아래 세모난 벽) 대신 굵은 들보
				_mi(_rbox(Vector3(0.16, 0.16, 2.9), 0.03), wood, hp + b * Vector3(sd * 1.3, wall_h + 0.08, 0), b)
			_mi(_rbox(Vector3(3.4, 0.2, 0.2), 0.05), wood, hp + b * Vector3(0, wall_h + 1.08, 0), b)   # 용마루
			_mi(_prism(2.6, 0.98, 2.76), stone, hp + b * Vector3(0, wall_h - 0.02, 0), b)             # 박공벽
			_mi(_box(Vector3(0.6, 0.9, 0.6)), stone2, hp + b * Vector3(0.8, wall_h + 0.8, -0.5), b)   # 굴뚝
		_block(Vector2(hp.x, hp.z), 2.3)
	# 마을을 두른 낮은 돌담 (군데군데 무너짐)
	var wall_n := 12 if tidy else 26
	for k in wall_n:
		var a := TAU * k / wall_n
		var x := at.x + cos(a) * (5.6 if tidy else 9.0)
		var z := at.y + sin(a) * (3.2 if tidy else 8.0)
		if _rng.randf() < 0.3 or not _free_spot(x, z, 0.5):
			continue
		var hgt := _rng.randf_range(0.35, 1.1)
		_mi(_rbox(Vector3(1.9, hgt, 0.6), 0.08), stone2, Vector3(x, ground_height(x, z) + hgt * 0.5, z), Basis(Vector3.UP, -a))
		_block(Vector2(x, z), 0.8)


## 기울어진 등대 + 빙글빙글 도는 불빛
func _lighthouse(at: Vector2) -> void:
	var p := _find_free(at.x, at.y, 2.6, 1.5)
	if p.x == INF:
		return
	_rock(p + Vector3(0, -0.6, 0), 3.0)
	var root := Node3D.new()
	root.position = p + Vector3(0, 0.6, 0)
	root.rotation = Vector3(0.07, 0.4, -0.05)
	add_child(root)
	var white := _smat(Color(0.93, 0.92, 0.88), "paint", 0.0, 0.35)
	var red := _smat(Color(0.74, 0.17, 0.18), "paint", 0.0, 0.35)
	var dark := _mat(Color(0.12, 0.14, 0.16), 0.4, 0.5)
	var h := 0.0
	var r := 1.7
	for k in 7:
		var seg_h := 1.6
		_mi(_cyl(r - 0.12, r, seg_h, 20), red if k % 2 == 1 else white, Vector3(0, h + seg_h * 0.5, 0), Basis(), root)
		h += seg_h
		r -= 0.12
	# 창문
	for k in 3:
		_mi(_rbox(Vector3(0.35, 0.6, 0.15), 0.05), dark, Vector3(0, 2.4 + k * 3.2, 1.62 - k * 0.38), Basis(), root)
	# 발코니 + 난간
	_mi(_cyl(r + 0.5, r + 0.3, 0.2, 20), dark, Vector3(0, h + 0.1, 0), Basis(), root)
	for k in 14:
		var a := TAU * k / 14.0
		_mi(_cyl(0.03, 0.03, 0.6, 6), dark, Vector3(cos(a) * (r + 0.42), h + 0.5, sin(a) * (r + 0.42)), Basis(), root)
	_mi(_torus_mesh(r + 0.42, 0.04), dark, Vector3(0, h + 0.8, 0), Basis(), root)
	# 등불 방
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.95, 0.7, 0.5)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.9, 0.55)
	glass.emission_energy_multiplier = 2.2
	_mi(_cyl(r * 0.75, r * 0.75, 1.4, 16), glass, Vector3(0, h + 0.9, 0), Basis(), root)
	_mi(_cyl(0.0, r * 0.95, 1.0, 16), red, Vector3(0, h + 2.1, 0), Basis(), root)
	var ball := SphereMesh.new()
	ball.radius = 0.22
	ball.height = 0.44
	_mi(ball, _mat(Color(1.0, 0.8, 0.3), 0.2, 0.9), Vector3(0, h + 2.7, 0), Basis(), root)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.9, 0.6)
	lamp.light_energy = 3.0
	lamp.omni_range = 14.0
	lamp.position = Vector3(0, h + 0.9, 0)
	root.add_child(lamp)
	# 도는 불빛 (양쪽으로 뻗는 빛기둥)
	var rot := Node3D.new()
	rot.position = Vector3(0, h + 0.9, 0)
	root.add_child(rot)
	var beam_m := ShaderMaterial.new()
	beam_m.shader = preload("res://shaders/light_beam.gdshader")
	beam_m.set_shader_parameter("strength", 0.0 if surface else 0.2)      # 한낮(물 위 섬)엔 평소에 안 보임
	beam_m.set_shader_parameter("half_len", 13.0)
	for sd: float in [-1.0, 1.0]:
		var beam := _cyl(0.25, 3.4, 26.0, 40)
		beam.cap_top = false
		beam.cap_bottom = false
		var bm := _mi(beam, beam_m, Vector3(sd * 13.2, 0, 0), Basis(Vector3(0, 0, 1), sd * PI / 2), rot)
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rotors.append([rot, 0.7])
	lh_lamp = lamp
	lh_glass = glass
	lh_beam = beam_m
	lh_rotor = _rotors.back()
	lh_top = root.to_global(Vector3(0, h + 0.9, 0))
	_block(Vector2(p.x, p.z), 3.6)


## 결승 연출: 등대 불을 환하게 켜고 빛기둥을 빠르게 돌림
func lighthouse_celebrate(time: float = 1.2) -> void:
	if lh_lamp == null:
		return
	var t := create_tween().set_parallel(true)
	t.tween_property(lh_lamp, "light_energy", 14.0, time)
	t.tween_property(lh_lamp, "omni_range", 26.0, time)
	t.tween_property(lh_glass, "emission_energy_multiplier", 9.0, time)
	t.tween_method(func(v: float) -> void: lh_beam.set_shader_parameter("strength", v), float(lh_beam.get_shader_parameter("strength")), 0.36, time)
	if not lh_rotor.is_empty():
		var r := lh_rotor
		t.tween_method(func(v: float) -> void: r[1] = v, float(r[1]), 2.6, time)


func _torus_mesh(ring_r: float, tube_r: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = ring_r - tube_r
	t.outer_radius = ring_r + tube_r
	t.rings = 32
	t.ring_segments = 8
	return t


## 거대한 산호 첨탑: 바위 기둥이 비틀리며 솟고, 층마다 산호 가지 · 접시 산호 · 관해면이 붙고 끝마다 빛나는 폴립
func _coral_spire(at: Vector2) -> void:
	var p := _find_free(at.x, at.y, 3.4, 1.5)
	if p.x == INF:
		return
	var root := Node3D.new()
	root.position = p + Vector3(0, -0.3, 0)
	add_child(root)
	var rock := _rock_mat(1)
	var rock2 := _rock_mat(2)
	# 밑동 바위들
	for k in 7:
		var a := k * TAU / 7.0 + _rng.randf_range(-0.3, 0.3)
		_rock(p + Vector3(cos(a) * 2.6, -0.4, sin(a) * 2.6), _rng.randf_range(0.9, 1.5))
	# 비틀린 바위 기둥 (층마다 조금씩 어긋나며 가늘어짐) + 옆으로 갈라진 작은 기둥 하나
	var h := 0.0
	var r := 2.4
	var off := Vector3.ZERO
	var ledges := []
	for k in 8:
		var seg := 1.3 + _rng.randf_range(-0.15, 0.2)
		var nr := r * 0.85
		_mi(_cyl(nr, r, seg, 14), rock if k % 2 == 0 else rock2, off + Vector3(0, h + seg * 0.5, 0),
			Basis(Vector3.UP, k * 0.7) * Basis(Vector3(1, 0, 0), _rng.randf_range(-0.06, 0.06)), root)
		ledges.append([off + Vector3(0, h + seg, 0), nr])
		h += seg * 0.92
		r = nr
		off += Vector3(_rng.randf_range(-0.22, 0.22), 0, _rng.randf_range(-0.22, 0.22))
	var bh := 0.0
	var br := 1.1
	for k in 4:
		var seg := 1.1
		_mi(_cyl(br * 0.82, br, seg, 10), rock2, Vector3(2.1, bh + seg * 0.5, 0.8), Basis(Vector3(0, 0, 1), -0.18), root)
		bh += seg * 0.9
		br *= 0.82
	var cols := [Color(1.0, 0.45, 0.4), Color(1.0, 0.62, 0.3), Color(0.8, 0.45, 1.0), Color(1.0, 0.4, 0.66), Color(0.4, 0.88, 0.82), Color(1.0, 0.85, 0.4)]
	# 꼭대기 산호 왕관 · 곁기둥 꼭대기
	var top: Vector3 = (ledges[ledges.size() - 1][0] as Vector3)
	_coral(root.position + top, cols[0], 1.8)
	_coral(root.position + top + Vector3(0.5, -0.4, 0.3), cols[3], 1.3)
	_coral(root.position + top + Vector3(-0.4, -0.5, -0.3), cols[5], 1.1)
	_coral(root.position + Vector3(2.35, bh, 0.8), cols[2], 1.1)
	# 층마다 세 방향: 산호 가지 · 접시 산호 · 관해면, 그리고 빛나는 폴립
	var glow := _glow_mat(Color(0.5, 1.0, 0.9), 2.6)
	var plate := _smat(Color(0.95, 0.72, 0.45), "coral")
	var sponge := _smat(Color(0.62, 0.36, 0.86), "coral")
	var sponge2 := _smat(Color(1.0, 0.55, 0.35), "coral")
	for k in range(0, ledges.size() - 1):
		var lc: Vector3 = ledges[k][0]
		var lr := float(ledges[k][1])
		var a0 := k * 2.1
		for m in 3:
			var a := a0 + m * TAU / 3.0 + _rng.randf_range(-0.3, 0.3)
			var side := Vector3(cos(a), 0, sin(a))
			var tang := Vector3(-side.z, 0, side.x)
			match (k + m) % 3:
				0:
					_coral(root.position + lc + side * lr * 0.9 - Vector3(0, 0.35, 0), cols[(k + m) % cols.size()], _rng.randf_range(0.8, 1.2))
				1:
					for q in 3:
						var pp := lc + side * (lr + 0.45 + q * 0.12) + Vector3(0, -0.25 - q * 0.3, 0) + tang * (q - 1) * 0.45
						_mi(_cyl(0.8 - q * 0.12, 0.72 - q * 0.12, 0.09, 16), plate, pp, Basis(tang.normalized(), -0.12), root)
				_:
					for q in 5:
						var th := _rng.randf_range(0.6, 1.2)
						var pp := lc + side * (lr * 0.85) + tang * _rng.randf_range(-0.4, 0.4) + Vector3(0, th * 0.5 - 0.2, 0)
						_mi(_cyl(0.14, 0.12, th, 10), sponge if q % 2 == 0 else sponge2, pp, Basis(tang.normalized(), _rng.randf_range(-0.4, 0.4)), root)
			# 빛나는 폴립
			var gp := lc + side.rotated(Vector3.UP, 0.9) * lr * 1.0 + Vector3(0, -0.5, 0)
			var orb := SphereMesh.new()
			orb.radius = 0.12
			orb.height = 0.24
			_mi(orb, glow, gp, Basis(), root)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.45, 1.0, 0.85)
	gl.light_energy = 1.6
	gl.omni_range = 8.0
	gl.position = Vector3(0, h * 0.6, 0)
	root.add_child(gl)
	_block(Vector2(p.x, p.z), 4.0)


## 모래에 반쯤 묻힌 거대한 석상 머리 (눈이 에메랄드로 빛남)
func _colossus(at: Vector2) -> void:
	var p := _find_free(at.x, at.y, 3.6, 1.5)
	if p.x == INF:
		return
	var stone := _smat(Color(0.66, 0.66, 0.6), "stone", 0.0, 0.85)
	var moss := _mat(Color(0.3, 0.52, 0.36), 0.95)
	var root := Node3D.new()
	root.position = p + Vector3(0, -0.4, 0)
	root.rotation = Vector3(-0.12, 0.45, 0.14)   # 얼굴이 카메라(남쪽) 쪽을 보게
	add_child(root)
	_mi(_rbox(Vector3(4.6, 6.4, 4.0), 1.1), stone, Vector3(0, 3.0, 0), Basis(), root)              # 머리
	_mi(_rbox(Vector3(5.0, 1.0, 4.4), 0.3), stone, Vector3(0, 5.4, 0.1), Basis(), root)            # 머리띠
	_mi(_rbox(Vector3(4.8, 0.9, 1.2), 0.3), stone, Vector3(0, 4.3, 1.8), Basis(), root)            # 이마
	_mi(_rbox(Vector3(1.0, 2.2, 1.2), 0.3), stone, Vector3(0, 3.0, 2.2), Basis(Vector3(1, 0, 0), -0.12), root)   # 코
	_mi(_rbox(Vector3(2.6, 0.35, 0.5), 0.12), _mat(Color(0.3, 0.3, 0.3), 0.9), Vector3(0, 1.5, 2.0), Basis(), root)   # 입
	for sd: float in [-1.0, 1.0]:
		var eye := SphereMesh.new()
		eye.radius = 0.42
		eye.height = 0.6
		_mi(eye, _glow_mat(Color(0.3, 1.0, 0.75), 2.4), Vector3(sd * 1.1, 3.75, 1.86), Basis(), root)
		_mi(_rbox(Vector3(0.6, 2.4, 1.6), 0.25), stone, Vector3(sd * 2.45, 3.0, 0.2), Basis(), root)   # 귀
	var cap := SphereMesh.new()
	cap.radius = 2.4
	cap.height = 1.4
	cap.is_hemisphere = true
	_mi(cap, moss, Vector3(0, 5.9, -0.1), Basis(), root)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.4, 1.0, 0.8)
	gl.light_energy = 1.5
	gl.omni_range = 6.0
	gl.position = Vector3(0, 3.8, 3.0)
	root.add_child(gl)
	# 주변에 떨어진 돌덩이
	for k in 5:
		var q := _find_free(p.x + _rng.randf_range(-5, 5), p.z + _rng.randf_range(-5, 5), 0.8, 1.0)
		if q.x != INF:
			_mi(_rbox(Vector3(_rng.randf_range(0.8, 1.6), _rng.randf_range(0.5, 1.0), _rng.randf_range(0.8, 1.4)), 0.15), stone, q + Vector3(0, 0.3, 0), Basis(Vector3.UP, _rng.randf() * TAU))
			_block(Vector2(q.x, q.z), 1.0)
	_block(Vector2(p.x, p.z), 4.2)


## 모래에서 솟아오른 거대한 돌 손
func _giant_hand(at: Vector2) -> void:
	var p := _find_free(at.x, at.y, 2.2, 1.0)
	if p.x == INF:
		return
	var stone := _smat(Color(0.72, 0.7, 0.64), "stone", 0.0, 0.8)
	var root := Node3D.new()
	root.position = p + Vector3(0, -0.3, 0)
	root.rotation = Vector3(0.0, _rng.randf() * TAU, 0.15)
	add_child(root)
	_mi(_cyl(0.85, 1.1, 2.2, 14), stone, Vector3(0, 1.1, 0), Basis(), root)              # 손목
	_mi(_rbox(Vector3(2.1, 2.0, 1.0), 0.4), stone, Vector3(0, 3.0, 0), Basis(), root)     # 손바닥
	for k in 4:
		var x := -0.75 + k * 0.5
		var ln: float = [1.5, 1.9, 1.8, 1.3][k]
		var bend := 0.25 + k * 0.08
		var f1 := Vector3(x, 4.0 + ln * 0.25, 0)
		_mi(_cyl(0.2, 0.23, ln * 0.55, 10), stone, f1, Basis(Vector3(1, 0, 0), bend * 0.4), root)
		var tip := f1 + Basis(Vector3(1, 0, 0), bend * 0.4) * Vector3(0, ln * 0.27, 0)
		_mi(_cyl(0.17, 0.2, ln * 0.5, 10), stone, tip + Basis(Vector3(1, 0, 0), bend) * Vector3(0, ln * 0.24, 0), Basis(Vector3(1, 0, 0), bend), root)
	_mi(_cyl(0.22, 0.26, 1.3, 10), stone, Vector3(1.25, 3.0, 0.2), Basis(Vector3(0, 0, 1), -0.9), root)   # 엄지
	# 손바닥 위 빛나는 진주
	var pearl := SphereMesh.new()
	pearl.radius = 0.45
	pearl.height = 0.9
	_mi(pearl, _glow_mat(Color(0.82, 0.86, 0.95), 0.35), Vector3(0, 3.0, 0.85), Basis(), root)
	_block(Vector2(p.x, p.z), 2.6)


## 빛나는 수정 밭
func _crystals(at: Vector2) -> void:
	var cols := [Color(0.35, 0.95, 1.0), Color(0.7, 0.45, 1.0), Color(0.4, 1.0, 0.7)]
	for c in 7:
		var cp := _find_free(at.x + _rng.randfn(0.0, 3.5), at.y + _rng.randfn(0.0, 3.5), 1.2, 1.0)
		if cp.x == INF:
			continue
		var col: Color = cols[c % cols.size()]
		# 수정: 스스로 하얗게 타지 않고, 매끈한 면에 빛이 맺히며 속이 살짝 비침
		var m := _glow_mat(col.darkened(0.25), 0.45)
		m.albedo_color = Color(col.darkened(0.15), 0.82)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.04
		m.metallic = 0.25
		m.metallic_specular = 1.0
		m.rim_enabled = true
		m.rim = 0.8
		m.rim_tint = 0.4
		var n := _rng.randi_range(4, 7)
		for k in n:
			var hgt := _rng.randf_range(0.9, 2.8) * (1.4 if k == 0 else 1.0)
			var rad := hgt * 0.16
			var tilt := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3(1, 0, 0), 0.0 if k == 0 else _rng.randf_range(0.25, 0.7))
			var base := cp + tilt * Vector3(0, -0.2, 0)
			_mi(_cyl(rad, rad, hgt, 6), m, base + tilt * Vector3(0, hgt * 0.5, 0), tilt)
			_mi(_cyl(0.0, rad, hgt * 0.3, 6), m, base + tilt * Vector3(0, hgt + hgt * 0.15, 0), tilt)
		if c % 2 == 0:
			_light(cp + Vector3(0, 1.4, 0), col, 1.4, 5.0)
		_block(Vector2(cp.x, cp.z), 1.5)


## 뜨거운 물이 뿜어져 나오는 굴뚝
func _vents(at: Vector2) -> void:
	var rock := _smat(Color(0.36, 0.32, 0.29), "stone", 0.0, 0.2)
	for k in 4:
		var vp := _find_free(at.x + _rng.randfn(0.0, 2.2), at.y + _rng.randfn(0.0, 2.2), 0.9, 1.0)
		if vp.x == INF:
			continue
		var hgt := _rng.randf_range(1.5, 3.6)
		_rock(vp + Vector3(0, -0.25, 0), 1.25)
		var segs := 6
		for s2 in segs:
			var f := float(s2) / segs
			var f1 := f + 1.0 / segs
			# 아래는 넓게 퍼지고 마디마다 살짝 불룩한 굴뚝
			var r0 := lerpf(0.3, 0.8, pow(1.0 - f, 1.6)) * (1.08 if s2 % 2 == 0 else 1.0)
			var r1 := lerpf(0.3, 0.8, pow(1.0 - f1, 1.6))
			_mi(_cyl(r1, r0, hgt / segs + 0.02, 14), rock, vp + Vector3(_rng.randf_range(-0.08, 0.08), hgt * (f + 0.5 / segs), _rng.randf_range(-0.08, 0.08)))
		_mi(_cyl(0.28, 0.28, 0.06, 10), _glow_mat(Color(1.0, 0.5, 0.2), 2.5), vp + Vector3(0, hgt + 0.02, 0))
		var smoke := bubbles_at(vp + Vector3(0, hgt + 0.2, 0), 26, 0.15)
		smoke.initial_velocity_min = 1.4
		smoke.initial_velocity_max = 2.6
		_block(Vector2(vp.x, vp.z), 1.1)
	_light(Vector3(at.x, ground_height(at.x, at.y) + 2.0, at.y), Color(1.0, 0.55, 0.25), 1.6, 6.0)


## 땅에 꽂힌 거대한 황금 삼지창
func _trident(at: Vector2) -> void:
	var p := _find_free(at.x, at.y, 1.2, 1.0)
	if p.x == INF:
		return
	var gold := _mat(Color(1.0, 0.78, 0.3), 0.25, 0.9)
	var b := Basis(Vector3.UP, 0.6) * Basis(Vector3(0, 0, 1), 0.2)
	var base := p + Vector3(0, -0.5, 0)
	_mi(_cyl(0.18, 0.22, 9.0, 12), gold, base + b * Vector3(0, 4.5, 0), b)
	_mi(_box(Vector3(2.6, 0.3, 0.3)), gold, base + b * Vector3(0, 9.0, 0), b)
	for x: float in [-1.15, 0.0, 1.15]:
		var hh := 2.4 if x == 0.0 else 1.9
		_mi(_cyl(0.13, 0.16, hh, 10), gold, base + b * Vector3(x, 9.0 + hh * 0.5, 0), b)
		_mi(_cyl(0.0, 0.3, 0.7, 10), gold, base + b * Vector3(x, 9.0 + hh + 0.3, 0), b)
	var gem := SphereMesh.new()
	gem.radius = 0.35
	gem.height = 0.7
	_mi(gem, _glow_mat(Color(0.3, 1.0, 0.75), 2.2), base + b * Vector3(0, 9.0, 0.2))
	for k in 4:
		_rock(p + Vector3(cos(k * 1.6) * 1.0, -0.4, sin(k * 1.6) * 1.0), _rng.randf_range(0.6, 0.9))
	_block(Vector2(p.x, p.z), 2.0)


## 쇠사슬이 달린 거대한 닻 (모래에 누움)
func _anchor(at: Vector2) -> void:
	var p := _find_free(at.x, at.y, 2.5, 1.5)
	if p.x == INF:
		return
	var iron := _smat(Color(0.24, 0.23, 0.24), "iron", 0.0, 0.5)
	var yaw := _rng.randf() * TAU
	var root := Node3D.new()
	# 옆으로 쓰러진 닻: 몸대는 바닥에 눕고, 한쪽 갈고리는 모래에 박히고 다른 쪽은 위로 솟음
	root.position = p + Vector3(0, 0.26, 0)
	root.rotation = Vector3(0, yaw, PI / 2 - 0.06)
	add_child(root)
	# 몸대 (아래로 갈수록 굵음) + 고리 구멍 + 고리
	_mi(_cyl(0.19, 0.27, 6.0, 14), iron, Vector3(0, 0, 0), Basis(), root)
	_mi(_cyl(0.3, 0.3, 0.34, 14), iron, Vector3(0, 3.05, 0), Basis(Vector3(1, 0, 0), PI / 2), root)
	_mi(_torus_mesh(0.62, 0.11), iron, Vector3(0, 3.7, 0), Basis(Vector3(1, 0, 0), PI / 2) * Basis(Vector3(0, 0, 1), 0.3), root)
	# 가로대 (양 끝이 가늘고 둥근 마개)
	for sd: float in [-1.0, 1.0]:
		_rod(Vector3(0, 2.5, 0), Vector3(0, 2.5, sd * 1.7), 0.2, iron, root, 12, 0.12)
		var knob := SphereMesh.new()
		knob.radius = 0.19
		knob.height = 0.38
		_mi(knob, iron, Vector3(0, 2.5, sd * 1.7), Basis(), root)
	# 둥글게 휘어 올라간 팔 + 잎 모양 갈고리 날
	var crown := SphereMesh.new()
	crown.radius = 0.36
	crown.height = 0.72
	_mi(crown, iron, Vector3(0, -3.0, 0), Basis(), root)
	for sd: float in [-1.0, 1.0]:
		var prev := Vector3(0, -3.0, 0)
		var steps := 7
		for k in steps:
			var t := 1.3 * float(k + 1) / steps
			var nx := Vector3(sd * 2.0 * sin(t), -3.0 + 1.7 * (1.0 - cos(t)), 0)
			var r0 := lerpf(0.27, 0.16, float(k) / steps)
			var r1 := lerpf(0.27, 0.16, float(k + 1) / steps)
			_rod(prev, nx, r0, iron, root, 12, r1)
			var joint := SphereMesh.new()
			joint.radius = r1
			joint.height = r1 * 2.0
			_mi(joint, iron, nx, Basis(), root)
			prev = nx
		var fluke := SphereMesh.new()
		fluke.radius = 0.5
		fluke.height = 1.0
		var fm := _mi(fluke, iron, prev + Vector3(sd * -0.12, -0.1, 0), Basis(Vector3(0, 0, 1), sd * -0.5), root)
		fm.scale = Vector3(0.62, 1.0, 0.16)
	# 쇠사슬: 고리에서 풀려 모래 위에 늘어짐
	var ring_at := Basis(Vector3.UP, yaw) * Vector3(-4.2, 0, 0)
	var dir := (Basis(Vector3.UP, yaw + 0.5) * Vector3(-1, 0, 0)).normalized()
	var cp := p + ring_at
	for k in 16:
		var q := cp + dir * (k * 0.4) + Vector3(-dir.z, 0, dir.x) * sin(k * 0.5) * 0.4
		var gy := ground_height(q.x, q.z)
		var link := _torus_mesh(0.2, 0.055)
		var lb := Basis(Vector3.UP, atan2(dir.x, dir.z) + cos(k * 0.5) * 0.4) * (Basis(Vector3(0, 0, 1), PI / 2 - 0.5) if k % 2 == 0 else Basis())
		_mi(link, iron, Vector3(q.x, gy + (0.14 if k % 2 == 0 else 0.05), q.z), lb * Basis(Vector3(1, 0, 0), PI / 2))
	_block(Vector2(p.x, p.z), 3.5)


## 가라앉은 화물: 대포 · 나무통 · 상자
func _cargo(at: Vector2, spread := 3.0) -> void:
	var wood := _smat(Color(0.5, 0.34, 0.2), "wood")
	var dark := _smat(Color(0.3, 0.2, 0.12), "wood")
	var iron := _smat(Color(0.2, 0.2, 0.22), "iron", 0.0, 0.3)
	var band := _mat(Color(0.35, 0.33, 0.3), 0.5, 0.6)
	for k in 3:
		var cp := _find_free(at.x + _rng.randfn(0.0, spread), at.y + _rng.randfn(0.0, spread), 1.3, spread / 3.0)
		if cp.x == INF:
			continue
		var b := Basis(Vector3.UP, _rng.randf() * TAU)
		_mi(_cyl(0.22, 0.36, 2.6, 14), iron, cp + Vector3(0, 0.62, 0) + b * Vector3(0, 0, 0.2), b * Basis(Vector3(1, 0, 0), PI / 2 - 0.15))
		_mi(_torus_mesh(0.3, 0.07), iron, cp + Vector3(0, 0.75, 0) + b * Vector3(0, 0, 1.45), b)
		_mi(_rbox(Vector3(1.0, 0.45, 1.4), 0.06), dark, cp + Vector3(0, 0.22, -0.2), b)
		for sd: float in [-1.0, 1.0]:
			_mi(_cyl(0.32, 0.32, 0.1, 12), dark, cp + Vector3(0, 0.3, 0) + b * Vector3(sd * 0.55, 0, -0.2), b * Basis(Vector3(0, 0, 1), PI / 2))
		_block(Vector2(cp.x, cp.z), 1.6)
	for k in 8:
		var bp := _find_free(at.x + _rng.randfn(0.0, spread * 1.15), at.y + _rng.randfn(0.0, spread * 1.15), 0.6, spread / 3.0)
		if bp.x == INF:
			continue
		if k % 3 == 0:
			_mi(_rbox(Vector3(1.1, 1.0, 1.1), 0.06), wood, bp + Vector3(0, 0.5, 0), Basis(Vector3.UP, _rng.randf() * TAU))
		else:
			var lying := k % 3 == 1
			var bb := Basis(Vector3.UP, _rng.randf() * TAU) * (Basis(Vector3(1, 0, 0), PI / 2) if lying else Basis())
			var c := bp + Vector3(0, 0.45 if lying else 0.6, 0)
			_mi(_cyl(0.42, 0.42, 1.2, 14), wood, c, bb)
			for e: float in [-0.35, 0.35]:
				_mi(_cyl(0.45, 0.45, 0.08, 14), band, c + bb * Vector3(0, e, 0), bb)
		_block(Vector2(bp.x, bp.z), 0.8)


## 금빛 무늬가 빛나는 오벨리스크
func _obelisk(at: Vector2) -> void:
	var p := _find_free(at.x, at.y, 1.0, 1.0)
	if p.x == INF:
		return
	var stone := _smat(Color(0.3, 0.34, 0.38), "stone", 0.0, 0.35)
	var b := Basis(Vector3.UP, PI / 4 + _rng.randf_range(-0.2, 0.2))
	_mi(_rbox(Vector3(2.0, 0.5, 2.0), 0.08), stone, p + Vector3(0, 0.25, 0), b)
	_mi(_cyl(0.55, 0.85, 5.5, 4), stone, p + Vector3(0, 0.5 + 2.75, 0), b)
	_mi(_cyl(0.0, 0.58, 0.9, 4), _mat(Color(1.0, 0.78, 0.3), 0.25, 0.9), p + Vector3(0, 6.0 + 0.45, 0), b)
	var rune := _glow_mat(Color(0.35, 1.0, 0.8), 1.8)
	for k in 3:
		var y := 1.8 + k * 1.4
		var rr := lerpf(0.85, 0.55, (y - 0.5) / 5.5) + 0.02
		_mi(_cyl(rr, rr, 0.12, 4), rune, p + Vector3(0, y, 0), b)
	_block(Vector2(p.x, p.z), 1.5)


func _free_spot(x: float, z: float, r: float) -> bool:
	# 판 테두리 너머 바깥 해저 (볼거리 자리): 다른 볼거리와만 안 겹치면 됨
	if not surface and (absf(x) > half_w + 1.6 + r or absf(z) > half_d + 1.6 + r):
		return not _is_blocked(x, z, r)
	if absf(x) > half_w - 1.5 or absf(z) > half_d - 1.5:
		return false
	if _in_chasm(x, z):
		return false
	for i in _near(x, z):
		var sp: Dictionary = spaces[i]
		var b: Vector3 = sp["base"]
		var rr := PLAZA * 0.5 + 1.5 if sp["kind"] == "start" else 2.2
		if Vector2(x - b.x, z - b.z).length() < rr + r:
			return false
	# 길 사이 (연결선) 근처도 피함
	for pair in _near_links(x, z):
		var a: Vector3 = spaces[pair[0]]["base"]
		var b: Vector3 = spaces[pair[1]]["base"]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(x - a.x, z - a.z)
		var t := clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		if (ap - ab * t).length() < 1.4 + r:
			return false
	for ar in arches:
		if Vector2(x, z).distance_to(ar["at"]) < 3.5 + r:
			return false
	return not _is_blocked(x, z, r)


func _is_blocked(x: float, z: float, r: float) -> bool:
	var cx := floori(x / GRID)
	var cz := floori(z / GRID)
	for gx in range(cx - 1, cx + 2):
		for gz in range(cz - 1, cz + 2):
			var k := Vector2i(gx, gz)
			if _blocked_grid.has(k):
				for bl in _blocked_grid[k]:
					if Vector2(x, z).distance_to(bl[0]) < float(bl[1]) + r:
						return true
	return false


## 장식을 놓지 않을 자리 기록
func _block(at: Vector2, r: float) -> void:
	_blocked.append([at, r])
	var k := Vector2i(floori(at.x / GRID), floori(at.y / GRID))
	if not _blocked_grid.has(k):
		_blocked_grid[k] = []
	_blocked_grid[k].append([at, r])


var _rock_meshes: Array = []

## 바위 모양 몇 가지를 미리 만들어 두고 돌려 씀 (여러 겹 울퉁불퉁 + 바닥은 평평하게 묻힘)
func _rock_mesh() -> Mesh:
	if _rock_meshes.is_empty():
		for v in 8:
			var fn := FastNoiseLite.new()
			fn.seed = 100 + v
			fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			fn.fractal_type = FastNoiseLite.FRACTAL_RIDGED if v % 2 == 0 else FastNoiseLite.FRACTAL_FBM
			fn.fractal_octaves = 4
			fn.frequency = 0.9
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = 32
			sm.rings = 18
			var arr := sm.get_mesh_arrays()
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for i in verts.size():
				var d := verts[i]
				var k := 1.0 + fn.get_noise_3dv(d * 1.2) * 0.32
				var q := d * k
				# 납작한 면 (깎인 바위 느낌)
				if q.y > 0.55:
					q.y = lerpf(q.y, 0.55 + (q.y - 0.55) * 0.35, 0.8)
				if q.y < -0.25:
					q.y = -0.25 + (q.y + 0.25) * 0.3
				verts[i] = q
			# 노멀: 같은 자리 꼭짓점끼리 면 노멀을 모아 평균 (구 이음새에 줄이 안 생기게)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var acc := {}
			for t in range(0, idx.size(), 3):
				var a3 := verts[idx[t]]
				var b3 := verts[idx[t + 1]]
				var c3 := verts[idx[t + 2]]
				var fnrm := (b3 - a3).cross(c3 - a3)
				for vi in [idx[t], idx[t + 1], idx[t + 2]]:
					var key := Vector3i((verts[vi] * 1000.0).round())
					acc[key] = (acc.get(key, Vector3.ZERO) as Vector3) + fnrm
			var norms := PackedVector3Array()
			norms.resize(verts.size())
			var sgn := 1.0
			for i in verts.size():
				var nn: Vector3 = (acc[Vector3i((verts[i] * 1000.0).round())] as Vector3).normalized()
				norms[i] = nn
			# 바깥을 보도록 방향 맞추기
			if norms[0].dot(verts[0]) < 0.0 and norms[verts.size() / 2].dot(verts[verts.size() / 2]) < 0.0:
				sgn = -1.0
			for i in verts.size():
				norms[i] *= sgn
			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_NORMAL] = norms
			arr[Mesh.ARRAY_TANGENT] = null
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			_rock_meshes.append(am)
	return _rock_meshes[_rng.randi() % _rock_meshes.size()]


func _rock(p: Vector3, r: float) -> void:
	# 비탈에서는 낮은 쪽에 맞춰 묻음 (한쪽이 허공에 뜨지 않게)
	var lo := p.y
	var hi := p.y
	for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var gh := ground_height(p.x + d.x * r * 0.7, p.z + d.y * r * 0.7)
		lo = minf(lo, gh)
		hi = maxf(hi, gh)
	if surface and hi - lo > maxf(r * 1.1, 0.8):
		return      # 절벽 한가운데엔 안 놓음 (벽에 매달려 떠 보임)
	p.y = minf(p.y, lo + r * 0.12)
	var mi := _mi(_rock_mesh(), _rock_mat(_rng.randi() % 3), p)
	mi.scale = Vector3(r * _rng.randf_range(0.9, 1.3), r * _rng.randf_range(0.6, 0.85), r * _rng.randf_range(0.9, 1.2))
	mi.rotation = Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf() * TAU, _rng.randf_range(-0.12, 0.12))


func _coral(p: Vector3, c: Color, size: float) -> void:
	var m := _smat(c, "coral")
	var tip := _smat(c.lightened(0.25), "coral")
	var stack := [[p, Vector3.UP, 0.9 * size, 0.13 * size, 3]]
	for k in 2:
		stack.append([p, Vector3(_rng.randf_range(-0.5, 0.5), 1.0, _rng.randf_range(-0.5, 0.5)).normalized(), 0.8 * size, 0.11 * size, 3])
	while stack.size() > 0:
		var it: Array = stack.pop_back()
		var a: Vector3 = it[0]
		var d: Vector3 = it[1]
		var ln: float = it[2]
		var rad: float = it[3]
		var depth: int = it[4]
		var b := a + d * ln
		var q := Quaternion(Vector3.UP, d)
		_mi(_cyl(rad * 0.75, rad, ln, 8), m, (a + b) * 0.5, Basis(q))
		if depth == 0:
			var s := SphereMesh.new()
			s.radius = rad * 0.8
			s.height = rad * 1.6
			s.radial_segments = 8
			s.rings = 4
			_mi(s, tip, b)
			continue
		for side in [-1.0, 1.0]:
			var nd := (d + Vector3(side * _rng.randf_range(0.35, 0.7), _rng.randf_range(0.05, 0.3), _rng.randf_range(-0.5, 0.5))).normalized()
			stack.append([b, nd, ln * 0.74, rad * 0.74, depth - 1])


func _sponge(p: Vector3, c: Color) -> void:
	var m := _smat(c, "coral")
	var inner := _mat(c.darkened(0.6), 0.9)
	for k in _rng.randi_range(3, 5):
		var off := Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5))
		var h := _rng.randf_range(1.0, 2.2)
		var r := _rng.randf_range(0.18, 0.28)
		_mi(_cyl(r, r * 1.1, h, 12), m, p + off + Vector3(0, h * 0.5, 0))
		_mi(_cyl(r * 0.75, r * 0.75, 0.02, 12), inner, p + off + Vector3(0, h + 0.005, 0))


func _rock_mat(k: int) -> ShaderMaterial:
	var key := "rock_%d" % k
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = RockShader
		var rc: Color = [Color(0.52, 0.52, 0.48), Color(0.47, 0.5, 0.47), Color(0.56, 0.52, 0.47)][k % 3]
		if surface:
			rc = Color(rc.r * 1.5, rc.g * 1.4, rc.b * 1.25)      # 햇빛에 바랜 밝은 바위 (물속 색 그대로면 시커멓게 보임)
		m.set_shader_parameter("rock_color", rc)
		m.set_shader_parameter("rock_tex", RockAlbedo)
		m.set_shader_parameter("moss", float(cfg.get("rock_moss", 1.0)))
		m.set_shader_parameter("rock_nrm", RockNormal)
		_mats[key] = m
	return _mats[key]


func _kelp(p: Vector3, h: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = KelpShader
	m.set_shader_parameter("phase", _rng.randf() * TAU)
	m.set_shader_parameter("height", h)
	m.set_shader_parameter("tip_color", Color(0.62, 0.68, 0.22).lerp(Color(0.42, 0.66, 0.3), _rng.randf()))
	_mi(ReefKit.kelp_mesh(_rng, h), m, p, Basis(Vector3.UP, _rng.randf() * TAU))
	# 공기주머니
	var bl := SphereMesh.new()
	bl.radius = 0.09
	bl.height = 0.18
	bl.radial_segments = 8
	bl.rings = 4
	for k in 2:
		_mi(bl, _mat(Color(0.66, 0.6, 0.22), 0.3), p + Vector3(_rng.randf_range(-0.2, 0.2), h * _rng.randf_range(0.2, 0.5), _rng.randf_range(-0.2, 0.2)))


## 뇌산호
func _brain(p: Vector3, c: Color, size: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = BrainShader
	m.set_shader_parameter("color", c)
	var mi := _mi(ReefKit.brain_mesh(_rng), m, p - Vector3(0, 0.05, 0))
	mi.scale = Vector3(size, size, size) * _rng.randf_range(0.5, 0.8)


## 탁자산호 (줄기 위에 넓적한 판)
func _table_coral(p: Vector3, c: Color, size: float) -> void:
	var m := _smat(c, "coral")
	var h := 0.9 * size
	_mi(_cyl(0.12 * size, 0.2 * size, h, 10), m, p + Vector3(0, h * 0.5, 0))
	for k in 2:
		var r := (1.0 - k * 0.35) * size
		var plate := _cyl(r, r * 0.92, 0.1, 20)
		_mi(plate, m if k == 0 else _smat(c.lightened(0.2), "coral"), p + Vector3(_rng.randf_range(-0.2, 0.2), h + k * 0.35, _rng.randf_range(-0.2, 0.2)),
			Basis(Vector3(1, 0, 0), _rng.randf_range(-0.12, 0.12)))


## 부채산호 (그물 무늬 판, 양면)
func _fan_coral(p: Vector3, c: Color, size: float) -> void:
	var key := "fan_" + c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = FAN_TEX
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.6
		m.emission_enabled = true
		m.emission = c * 0.15
		_mats[key] = m
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0) * size
	var mi := _mi(q, _mats[key], p + Vector3(0, size * 0.95, 0), Basis(Vector3.UP, _rng.randf() * TAU))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## 말미잘
func _anemone(p: Vector3, c: Color) -> void:
	var m := ShaderMaterial.new()
	m.shader = AnemoneShader
	m.set_shader_parameter("base_color", c)
	m.set_shader_parameter("tip_color", c.lightened(0.55))
	m.set_shader_parameter("phase", _rng.randf() * TAU)
	var mi := _mi(ReefKit.anemone_mesh(_rng), m, p)
	mi.scale = Vector3.ONE * _rng.randf_range(0.9, 1.4)


## 항아리 (옛날 배에서 떨어진)
func _amphora(p: Vector3, tipped: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := [Vector2(0.0, 0.0), Vector2(0.1, 0.0), Vector2(0.17, 0.02), Vector2(0.24, 0.1), Vector2(0.3, 0.2), Vector2(0.35, 0.32), Vector2(0.38, 0.44),
		Vector2(0.385, 0.54), Vector2(0.36, 0.66), Vector2(0.31, 0.77), Vector2(0.23, 0.87), Vector2(0.16, 0.94),
		Vector2(0.13, 0.98), Vector2(0.12, 1.15), Vector2(0.19, 1.22)]
	var n := 32
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[i + 1]
		for j in n:
			var t0 := TAU * j / n
			var t1 := TAU * (j + 1) / n
			var v := [Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x), Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x),
				Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x), Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)]
			var out := Vector3(cos((t0 + t1) * 0.5), 0, sin((t0 + t1) * 0.5))
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var A: Vector3 = v[tri[0]]
				var B: Vector3 = v[tri[1]]
				var C: Vector3 = v[tri[2]]
				if (B - A).cross(C - A).dot(out) > 0.0:
					var tmp := B
					B = C
					C = tmp
				st.add_vertex(A)
				st.add_vertex(B)
				st.add_vertex(C)
	st.index()
	st.generate_normals()
	var b := Basis(Vector3.UP, _rng.randf() * TAU)
	if tipped:
		b = b * Basis(Vector3(0, 0, 1), PI / 2 - 0.15)
	var mi := _mi(st.commit(), _smat(Color(0.78, 0.45, 0.3), "clay"), p + (Vector3(0, 0.35, 0) if tipped else Vector3.ZERO), b)
	mi.scale = Vector3.ONE * 1.3


## 가라앉은 보물상자 (반짝반짝 금화)
func _treasure(p: Vector3) -> void:
	var root := Node3D.new()
	root.position = p
	root.rotation.y = _rng.randf_range(-0.6, 0.6)
	add_child(root)
	var wood := _smat(Color(0.45, 0.27, 0.15), "wood", 0.0, 0.3)
	var gold := _mat(Color(1.0, 0.8, 0.3), 0.2, 0.9)
	_mi(_rbox(Vector3(1.6, 0.9, 1.0), 0.06), wood, Vector3(0, 0.45, 0), Basis(), root)
	for x in [-0.6, 0.0, 0.6]:
		_mi(_box(Vector3(0.12, 0.94, 1.04)), gold, Vector3(x, 0.45, 0), Basis(), root)
	# 열린 뚜껑
	var lid := _cyl(0.5, 0.5, 1.6, 16)
	var lid_mi := _mi(lid, wood, Vector3(0, 1.05, -0.55), Basis(Vector3(0, 0, 1), PI / 2), root)
	lid_mi.scale = Vector3(1, 1, 0.55)
	# 금화 무더기
	var coin := _cyl(0.13, 0.13, 0.03, 12)
	for k in 26:
		var a := _rng.randf() * TAU
		var r := _rng.randf() * 0.6
		var cp := Vector3(cos(a) * r * 0.9, 0.92 + _rng.randf() * 0.15, sin(a) * r * 0.5)
		if k > 16:
			cp = Vector3(_rng.randf_range(-1.4, 1.4), 0.03, _rng.randf_range(0.5, 1.3))
		_mi(coin, gold, cp, Basis(Vector3(1, 0, 0), _rng.randf_range(-0.5, 0.5)), root)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.82, 0.4)
	glow.light_energy = 1.2
	glow.omni_range = 3.5
	glow.position = Vector3(0, 1.3, 0.2)
	root.add_child(glow)
	_block(Vector2(p.x, p.z), 2.0)


## 해적의 맹세: 모래에서 솟는 보물상자 (참나무 · 놋쇠 띠 · 금화 더미 · 여닫는 뚜껑). add_child 는 부른 쪽에서
func pirate_chest() -> Dictionary:
	var root := Node3D.new()
	var wood := _smat(Color(0.42, 0.25, 0.13), "wood", 0.0, 0.35)
	var brass := _mat(Color(0.86, 0.62, 0.24), 0.32, 0.9)
	var gold := _mat(Color(1.0, 0.79, 0.28), 0.22, 0.9)
	_mi(_rbox(Vector3(1.6, 0.78, 1.0), 0.05), wood, Vector3(0, 0.39, 0), Basis(), root)
	for x in [-0.68, 0.0, 0.68]:
		_mi(_box(Vector3(0.13, 0.82, 1.05)), brass, Vector3(x, 0.4, 0), Basis(), root)
	for y in [0.05, 0.75]:
		_mi(_box(Vector3(1.66, 0.07, 1.06)), brass, Vector3(0, y, 0), Basis(), root)
	# 뚜껑: 뒤쪽 경첩을 중심으로 젖혀짐
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.79, -0.5)
	root.add_child(lid)
	var top := _mi(_cyl(0.5, 0.5, 1.6, 24), wood, Vector3(0, 0.0, 0.5), Basis(Vector3(0, 0, 1), PI / 2), lid)
	top.scale = Vector3(0.8, 1, 1)
	for x in [-0.68, 0.0, 0.68]:
		var band := _mi(_cyl(0.525, 0.525, 0.13, 24), brass, Vector3(x, 0.0, 0.5), Basis(Vector3(0, 0, 1), PI / 2), lid)
		band.scale = Vector3(0.8, 1, 1)
	_mi(_rbox(Vector3(0.26, 0.3, 0.1), 0.03), brass, Vector3(0, 0.0, 1.03), Basis(), lid)
	# 금화 더미
	var heap := SphereMesh.new()
	heap.radius = 0.5
	heap.height = 1.0
	heap.radial_segments = 24
	heap.rings = 12
	var hm := _mi(heap, gold, Vector3(0, 0.66, 0), Basis(), root)
	hm.scale = Vector3(1.42, 0.42, 0.86)
	var coin := _cyl(0.13, 0.13, 0.035, 14)
	for k in 26:
		var a := k * 2.39996
		var r := 0.12 + 0.6 * sqrt(k / 26.0)
		_mi(coin, gold, Vector3(cos(a) * r * 0.95, 0.88 - r * r * 0.28, sin(a) * r * 0.55), Basis(Vector3(cos(a * 1.7), 0, sin(a * 1.7)), 0.25 + 0.4 * r), root)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.8, 0.38)
	glow.light_energy = 0.0
	glow.omni_range = 4.0
	glow.position = Vector3(0, 1.35, 0.25)
	root.add_child(glow)
	return {"root": root, "lid": lid, "glow": glow}


## 여러 개를 한 번에 그리기 (MultiMesh)
func _multi(mesh: Mesh, mat: Material, xforms: Array, colors: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors.size() > 0
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if colors.size() > 0:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	return mmi


## 해초밭 (덤불 수백 개)
func _seagrass() -> void:
	var meshes := [ReefKit.grass_clump_mesh(_rng, 6, 0.8), ReefKit.grass_clump_mesh(_rng, 5, 1.1), ReefKit.grass_clump_mesh(_rng, 8, 0.6)]
	var m := ShaderMaterial.new()
	m.shader = SeagrassShader
	var lists := [[], [], []]
	for patch in int(cfg.get("seagrass", 22)):
		var cx := _rng.randf_range(-half_w + 3, half_w - 3)
		var cz := _rng.randf_range(-half_d + 3, half_d - 3)
		var rad := _rng.randf_range(1.5, 3.2)
		for k in 55:
			var x := cx + _rng.randfn(0.0, rad * 0.5)
			var z := cz + _rng.randfn(0.0, rad * 0.5)
			if not _free_spot(x, z, 0.1):
				continue
			if tidy and _path_dist(x, z) < 2.8:
				continue
			var y := ground_height(x, z)
			if y < -1.0:
				continue
			var sc := _rng.randf_range(0.7, 1.3)
			var t := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, y - 0.03, z))
			lists[_rng.randi() % 3].append(t)
	# 길가 풀 (길 가장자리를 따라 듬성듬성)
	for i in (0 if tidy else spaces.size()):
		var a: Vector3 = spaces[i]["base"]
		for j in spaces[i]["links"]:
			if j < i:
				continue
			var b: Vector3 = spaces[j]["base"]
			var dir := Vector3(b.x - a.x, 0, b.z - a.z)
			if dir.length() < 0.1:
				continue
			var side := Vector3(dir.z, 0, -dir.x).normalized()
			for k in 3:
				var p := a.lerp(b, _rng.randf_range(0.2, 0.8)) + side * (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(1.7, 2.3)
				if not _free_spot(p.x, p.z, 0.1):
					continue
				var y := ground_height(p.x, p.z)
				if y < -1.0:
					continue
				var sc := _rng.randf_range(0.5, 0.95)
				lists[_rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(p.x, y - 0.03, p.z)))
	for i in 3:
		if lists[i].size() > 0:
			_multi(meshes[i], m, lists[i])


## 고리 안쪽 정원: 말을 가리지 않게 낮고 작은 것만 촘촘히 — 짧은 해초 다발 · 작은 산호 · 뇌산호 · 말미잘 ·
## 작은 돌 · 부서진 기둥 토막 · 반쯤 묻힌 돌판 (바랜 유적 + 산호 정원 느낌으로 통일)
func _inner_garden() -> void:
	# 흩뿌리면 위에서 볼 때 먼지처럼 자글자글함 → 안쪽 네 구역마다 '산호 화단' 하나 + '유적 조각' 하나로 모으고
	# 나머지는 깨끗한 모래로 둠
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for sp in spaces:
		if sp.get("ship", false) or sp.get("deck", false):
			continue
		var b: Vector3 = sp["base"]
		lo = Vector2(minf(lo.x, b.x), minf(lo.y, b.z))
		hi = Vector2(maxf(hi.x, b.x), maxf(hi.y, b.z))
	var mid := (lo + hi) * 0.5
	var quarter := (hi - lo) * 0.25
	var stone := _smat(Color(0.7, 0.68, 0.6), "stone")
	var col_m := _smat(Color(0.74, 0.72, 0.64), "column")
	var grass_meshes := [ReefKit.grass_clump_mesh(_rng, 6, 0.55), ReefKit.grass_clump_mesh(_rng, 8, 0.42)]
	var gm := ShaderMaterial.new()
	gm.shader = SeagrassShader
	var grass := [[], []]
	var add_grass := func(c: Vector2, rad: float, n: int) -> void:
		for q in n:
			var x: float = c.x + _rng.randfn(0.0, rad)
			var z: float = c.y + _rng.randfn(0.0, rad)
			if _path_dist(x, z) < 2.0:
				continue
			var sc := _rng.randf_range(0.6, 1.0)
			grass[_rng.randi() % 2].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, ground_height(x, z) - 0.02, z)))
	var spot := func(c: Vector2, rad: float, r: float) -> Vector3:
		for t in 30:
			var x: float = c.x + _rng.randfn(0.0, rad)
			var z: float = c.y + _rng.randfn(0.0, rad)
			if _path_dist(x, z) >= 2.3 and _free_spot(x, z, r):
				return Vector3(x, ground_height(x, z), z)
		return Vector3(INF, 0, INF)
	for qi in 4:
		var sx := -1.0 if qi % 2 == 0 else 1.0
		var sz := -1.0 if qi < 2 else 1.0
		var qc := Vector2(mid.x + sx * quarter.x, mid.y + sz * quarter.y)
		# 산호 화단: 작은 산호 · 뇌산호 · 말미잘이 한데 모이고 둘레에 짧은 해초
		var bed := qc + Vector2(-sx * 2.0 + _rng.randf_range(-0.8, 0.8), -1.0 + _rng.randf_range(-0.6, 0.6))
		add_grass.call(bed, 0.8, 28)
		for k in 6:
			var p: Vector3 = spot.call(bed, 0.75, 0.35)
			if p.x == INF:
				continue
			var col: Color = CORAL_TIDY[_rng.randi() % CORAL_TIDY.size()]
			match k % 3:
				0:
					_coral(p, col, _rng.randf_range(0.26, 0.36))
				1:
					_brain(p, col.lerp(Color(0.9, 0.84, 0.68), 0.4), _rng.randf_range(0.6, 0.85))
				_:
					_anemone(p, col)
			_block(Vector2(p.x, p.z), 0.45)
		# 유적 조각: 기둥 토막 · 누운 기둥 · 반쯤 묻힌 돌판 · 작은 돌
		var ruin := qc + Vector2(sx * 2.2 + _rng.randf_range(-0.8, 0.8), 1.2 + _rng.randf_range(-0.6, 0.6))
		add_grass.call(ruin, 0.6, 12)
		var pieces := ["stub", "slab", "lying", "rock", "stub"]
		for k in pieces.size():
			var p: Vector3 = spot.call(ruin, 0.8, 0.45)
			if p.x == INF:
				continue
			match String(pieces[k]):
				"stub":
					var h := _rng.randf_range(0.25, 0.55)
					_mi(_cyl(0.3, 0.34, h, 12), col_m, p + Vector3(0, h * 0.5, 0), Basis(Vector3.UP, _rng.randf() * TAU))
				"lying":
					_mi(_cyl(0.26, 0.26, _rng.randf_range(0.9, 1.2), 12), col_m, p + Vector3(0, 0.2, 0),
						Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3(0, 0, 1), PI / 2))
				"slab":
					_mi(_rbox(Vector3(_rng.randf_range(0.9, 1.3), 0.12, _rng.randf_range(0.6, 0.9)), 0.04), stone,
						p + Vector3(0, 0.03, 0), Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3(1, 0, 0), _rng.randf_range(-0.12, 0.12)))
				_:
					var rr := _rng.randf_range(0.3, 0.5)
					_rock(Vector3(p.x, p.y - rr * 0.25, p.z), rr)
			_block(Vector2(p.x, p.z), 0.7)
	for i in 2:
		if grass[i].size() > 0:
			_multi(grass_meshes[i], gm, grass[i])


## 작은 자연물 화단: [가운데, 반지름, 개수] — 짧은 해초 덤불 + 조개 · 불가사리 + 작은 산호 · 말미잘 · 돌 (말보다 낮게)
func _garden_beds() -> void:
	var beds: Array = cfg.get("garden_beds", [])
	if beds.is_empty():
		return
	var grass_meshes := [ReefKit.grass_clump_mesh(_rng, 6, 0.55), ReefKit.grass_clump_mesh(_rng, 8, 0.42)]
	var gm := ShaderMaterial.new()
	gm.shader = SeagrassShader
	var grass := [[], []]
	var vm := StandardMaterial3D.new()
	vm.vertex_color_use_as_albedo = true
	vm.roughness = 0.5
	var shells := [[], []]
	var stars := [[], []]
	var shell_cols := [Color(0.99, 0.92, 0.82), Color(1.0, 0.76, 0.66), Color(0.98, 0.7, 0.78), Color(0.95, 0.85, 0.6)]
	var star_cols := [Color(1.0, 0.5, 0.25), Color(1.0, 0.42, 0.55), Color(0.62, 0.42, 0.95), Color(1.0, 0.78, 0.3)]
	for bed: Array in beds:
		var c: Vector2 = bed[0]
		var rad := float(bed[1])
		var n := int(bed[2])
		var ok := func(x: float, z: float, r: float) -> bool:
			return _path_dist(x, z) >= 2.2 and _free_spot(x, z, r)
		# 해초 덤불 (가운데 쪽에 촘촘히)
		for q in n * 5:
			var x := c.x + _rng.randfn(0.0, rad * 0.7)
			var z := c.y + _rng.randfn(0.0, rad * 0.7)
			if not ok.call(x, z, 0.05):
				continue
			var sc := _rng.randf_range(0.55, 1.0)
			grass[_rng.randi() % 2].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, ground_height(x, z) - 0.02, z)))
		# 조개 · 불가사리 (둘레까지 흩어짐)
		for q in n * 2:
			var x := c.x + _rng.randfn(0.0, rad)
			var z := c.y + _rng.randfn(0.0, rad)
			if not ok.call(x, z, 0.05):
				continue
			var b := Basis(Vector3.UP, _rng.randf() * TAU)
			if q % 3 == 0:
				stars[0].append(Transform3D(b.scaled(Vector3.ONE * _rng.randf_range(0.2, 0.32)), Vector3(x, ground_height(x, z) + 0.01, z)))
				stars[1].append(star_cols[_rng.randi() % star_cols.size()])
			else:
				shells[0].append(Transform3D(b.scaled(Vector3.ONE * _rng.randf_range(0.18, 0.3)), Vector3(x, ground_height(x, z) + 0.01, z)))
				shells[1].append(shell_cols[_rng.randi() % shell_cols.size()])
		# 작은 산호 · 말미잘 · 돌 몇 개
		for k in n:
			var x := c.x + _rng.randfn(0.0, rad * 0.6)
			var z := c.y + _rng.randfn(0.0, rad * 0.6)
			if not ok.call(x, z, 0.35):
				continue
			var p := Vector3(x, ground_height(x, z), z)
			var col: Color = CORAL_TIDY[_rng.randi() % CORAL_TIDY.size()]
			match k % 4:
				0:
					_coral(p, col, _rng.randf_range(0.22, 0.3))
				1:
					_anemone(p, col)
				2:
					_brain(p, col.lerp(Color(0.9, 0.84, 0.68), 0.4), _rng.randf_range(0.5, 0.7))
				_:
					var rr := _rng.randf_range(0.25, 0.42)
					_rock(Vector3(p.x, p.y - rr * 0.25, p.z), rr)
			_block(Vector2(p.x, p.z), 0.4)
	for i in 2:
		if grass[i].size() > 0:
			_multi(grass_meshes[i], gm, grass[i])
	if shells[0].size() > 0:
		_multi(ReefKit.shell_mesh(), vm, shells[0], shells[1])
	if stars[0].size() > 0:
		_multi(ReefKit.starfish_mesh(), vm, stars[0], stars[1])


## 바닥에 흩어진 불가사리·조개·자갈
func _scatter() -> void:
	var star_cols := [Color(1.0, 0.5, 0.25), Color(1.0, 0.42, 0.55), Color(0.62, 0.42, 0.95), Color(1.0, 0.78, 0.3)]
	var shell_cols := [Color(0.99, 0.92, 0.82), Color(1.0, 0.76, 0.66), Color(0.98, 0.7, 0.78)]
	var pebble_cols := [Color(0.72, 0.7, 0.64), Color(0.86, 0.83, 0.75), Color(0.6, 0.62, 0.6), Color(0.9, 0.78, 0.72)]
	var vm := StandardMaterial3D.new()
	vm.vertex_color_use_as_albedo = true
	vm.roughness = 0.5
	var sets := {"star": [[], []], "shell": [[], []], "pebble": [[], []]}
	var want: Dictionary = cfg.get("scatter", {"star": 34, "shell": 40, "pebble": 420})
	for kind in want:
		var n := 0
		var tries := 0
		while n < int(want[kind]) and tries < int(want[kind]) * 8:
			tries += 1
			var x := _rng.randf_range(-half_w + 1.5, half_w - 1.5)
			var z := _rng.randf_range(-half_d + 1.5, half_d - 1.5)
			if not _free_spot(x, z, 0.1):
				continue
			if tidy and _path_dist(x, z) < 2.6:
				continue
			var y := ground_height(x, z)
			var sc := 0.0
			var col := Color.WHITE
			var b := Basis(Vector3.UP, _rng.randf() * TAU)
			match kind:
				"star":
					sc = _rng.randf_range(0.22, 0.36)
					col = star_cols[_rng.randi() % star_cols.size()]
				"shell":
					sc = _rng.randf_range(0.18, 0.3)
					col = shell_cols[_rng.randi() % shell_cols.size()]
				_:
					sc = _rng.randf_range(0.06, 0.16)
					col = pebble_cols[_rng.randi() % pebble_cols.size()]
					b = b.scaled(Vector3(1.0, 0.55, 1.0))
			sets[kind][0].append(Transform3D(b.scaled(Vector3.ONE * sc), Vector3(x, y + 0.01, z)))
			sets[kind][1].append(col)
			n += 1
	var pm := SphereMesh.new()
	pm.radius = 1.0
	pm.height = 2.0
	pm.radial_segments = 8
	pm.rings = 4
	_multi(ReefKit.starfish_mesh(), vm, sets["star"][0], sets["star"][1])
	_multi(ReefKit.shell_mesh(), vm, sets["shell"][0], sets["shell"][1])
	_multi(pm, vm, sets["pebble"][0], sets["pebble"][1])


## 물고기 떼 (셰이더가 헤엄치게 함)
func _fish_school(center: Vector3, radius: float, count: int, speed: float, length: float, col_a: Color, col_b: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = ReefKit.fish_mesh(length)
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(_rng.randfn(0.0, 0.35), _rng.randfn(0.0, 0.9), _rng.randfn(0.0, 0.6), _rng.randf()))
	var m := ShaderMaterial.new()
	m.shader = FishShader
	m.set_shader_parameter("center", center)
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("color_a", col_a)
	m.set_shader_parameter("color_b", col_b)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 40, 120))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## 해파리 (둥실둥실) — 실사풍: 거의 투명한 종 모양 갓 + 안쪽 생식소 넷 + 프릴 입팔 넷 + 가늘고 긴 촉수
## c = 생식소(안쪽 고리) 색. 갓 · 촉수는 물빛에 가까운 옅은 색으로 통일 (원색 플라스틱처럼 보이지 않게)
const JellyShader := preload("res://shaders/jelly.gdshader")
var _jelly_bell_mesh: ArrayMesh
var _jelly_strand_mesh: ArrayMesh


func _jelly(p: Vector3, c: Color) -> void:
	var root := Node3D.new()
	root.position = p
	add_child(root)
	var ph := _rng.randf() * TAU
	var tint := Color(0.74, 0.88, 1.0).lerp(c, 0.18)
	var bm := ShaderMaterial.new()
	bm.shader = JellyShader
	bm.set_shader_parameter("part", 0)
	bm.set_shader_parameter("tint", tint)
	bm.set_shader_parameter("phase", ph)
	var bell := MeshInstance3D.new()
	bell.mesh = _jelly_bell()
	bell.material_override = bm
	bell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bell)
	# 생식소: 갓 속에 비치는 네 잎 고리 (반투명, 은은히 빛남)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(c.lerp(Color(1.0, 0.8, 0.85), 0.5), 0.32)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.emission_enabled = true
	gm.emission = c
	gm.emission_energy_multiplier = 0.3
	gm.roughness = 0.4
	var gonad := TorusMesh.new()
	gonad.inner_radius = 0.05
	gonad.outer_radius = 0.11
	gonad.rings = 12
	gonad.ring_segments = 6
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4.0
		var g := MeshInstance3D.new()
		g.mesh = gonad
		g.material_override = gm
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.position = Vector3(cos(a) * 0.15, 0.2, sin(a) * 0.15)
		g.scale = Vector3(1.0, 0.45, 1.0)
		root.add_child(g)
	var sm := ShaderMaterial.new()
	sm.shader = JellyShader
	sm.set_shader_parameter("part", 1)
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("phase", ph)
	var strands := MeshInstance3D.new()
	strands.mesh = _jelly_strands()
	strands.material_override = sm
	strands.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(strands)
	_jellies.append({"node": root, "base": p, "phase": ph})


## 바닥이 뚫린 종 모양 갓 (테두리는 살짝 안으로 말림)
func _jelly_bell() -> ArrayMesh:
	if _jelly_bell_mesh:
		return _jelly_bell_mesh
	var prof := [Vector2(0.0, 0.4), Vector2(0.14, 0.39), Vector2(0.28, 0.34), Vector2(0.4, 0.25), Vector2(0.49, 0.14),
		Vector2(0.54, 0.04), Vector2(0.54, -0.02), Vector2(0.5, -0.05)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 28
	for k in prof.size():
		var pr: Vector2 = prof[k]
		for j in seg + 1:
			var a := TAU * j / seg
			st.set_uv(Vector2(float(j) / seg, float(k) / (prof.size() - 1)))
			st.add_vertex(Vector3(cos(a) * pr.x, pr.y, sin(a) * pr.x))
	var w := seg + 1
	for k in prof.size() - 1:
		for j in seg:
			var i0 := k * w + j
			st.add_index(i0); st.add_index(i0 + w + 1); st.add_index(i0 + 1)
			st.add_index(i0); st.add_index(i0 + w); st.add_index(i0 + w + 1)
	st.generate_normals()
	_jelly_bell_mesh = st.commit()
	return _jelly_bell_mesh


## 촉수 16가닥 (갓 테두리에서 가늘고 길게) + 입팔 4장 (가운데에서 넓은 커튼) — 가닥마다 십자 띠 두 장
func _jelly_strands() -> ArrayMesh:
	if _jelly_strand_mesh:
		return _jelly_strand_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7071
	var n := 20
	for k in n:
		var arm := k >= 16
		var a := TAU * k / 16.0 + rng.randf() * 0.2 if not arm else TAU * (k - 16) / 4.0 + PI / 4.0
		var r0 := 0.5 if not arm else 0.06
		var start := Vector3(cos(a) * r0, -0.03, sin(a) * r0)
		var ln := rng.randf_range(1.4, 2.4) if not arm else rng.randf_range(0.8, 1.1)
		var w0 := 0.012 if not arm else 0.09
		var sd := rng.randf()
		var segs := 12
		for cross in 2:
			var side := Vector3(-sin(a), 0, cos(a)) if cross == 0 else Vector3(cos(a), 0, sin(a))
			for s in segs:
				var t0 := float(s) / segs
				var t1 := float(s + 1) / segs
				var drift := Vector3(cos(a), 0, sin(a)) * (0.12 if not arm else -0.02)   # 촉수는 바깥으로 살짝 퍼짐
				var p0 := start + Vector3(0, -t0 * ln, 0) + drift * t0
				var p1 := start + Vector3(0, -t1 * ln, 0) + drift * t1
				var hw0 := w0 * (1.0 - t0 * 0.7)
				var hw1 := w0 * (1.0 - t1 * 0.7)
				var quad := [[p0 - side * hw0, t0], [p0 + side * hw0, t0], [p1 + side * hw1, t1], [p1 - side * hw1, t1]]
				for idx in [0, 1, 2, 0, 2, 3]:
					st.set_uv(Vector2(sd, quad[idx][1]))
					st.set_uv2(Vector2(1.0 if arm else 0.0, 0.0))
					st.set_normal(Vector3(cos(a), 0, sin(a)))
					st.add_vertex(quad[idx][0])
	_jelly_strand_mesh = st.commit()
	return _jelly_strand_mesh


## 빈자리 찾기 (가까운 곳부터)
func _find_free(x: float, z: float, r: float, spread: float = 3.0) -> Vector3:
	for t in 60:
		var xx := x + (_rng.randfn(0.0, spread) if t > 0 else 0.0)
		var zz := z + (_rng.randfn(0.0, spread) if t > 0 else 0.0)
		if _free_spot(xx, zz, r):
			return Vector3(xx, ground_height(xx, zz), zz)
	return Vector3(INF, 0, 0)


func _decor() -> void:
	var coral_cols := [Color(1.0, 0.4, 0.38), Color(1.0, 0.6, 0.28), Color(0.76, 0.42, 0.98), Color(1.0, 0.38, 0.64), Color(1.0, 0.84, 0.38),
		Color(0.35, 0.85, 0.8)]
	# 보물상자 · 항아리 (먼저 자리 잡기)
	for at in cfg.get("treasures", []):
		var tp := _find_free(at.x, at.y, 1.5)
		if tp.x != INF:
			_treasure(tp)
	for at in cfg.get("amphoras", []):
		var ap := _find_free(at.x, at.y, 0.6, 1.5)
		if ap.x != INF:
			_amphora(ap, _rng.randf() < 0.5)
			_block(Vector2(ap.x, ap.z), 0.9)
	if bool(cfg.get("inner_garden", false)):
		_inner_garden()
	_garden_beds()
	# 산호 무리
	for z in cfg.get("decor_zones", []):
		var c: Vector2 = z[0]
		for k in z[2]:
			for t in 20:
				var x: float = c.x + _rng.randfn(0.0, z[1])
				var zz: float = c.y + _rng.randfn(0.0, z[1])
				if _free_spot(x, zz, 0.8):
					var p := Vector3(x, ground_height(x, zz), zz)
					var col: Color = (CORAL_TIDY if tidy else coral_cols)[_rng.randi() % (CORAL_TIDY if tidy else coral_cols).size()]
					var roll := _rng.randf()
					if tidy and roll >= 0.87:
						roll = 0.5          # 깔끔한 판: 긴 원통 해면은 빼고 판 산호로
					if roll < 0.32:
						_coral(p, col, _rng.randf_range(0.8, 1.4))
					elif roll < 0.47:
						_brain(p, col.lerp(Color(0.95, 0.85, 0.6), 0.4), _rng.randf_range(0.9, 1.4))
					elif roll < 0.6:
						_table_coral(p, col, _rng.randf_range(0.7, 1.1))
					elif roll < 0.74:
						_fan_coral(p, col, _rng.randf_range(0.8, 1.3))
					elif roll < 0.87:
						_anemone(p, col)
					else:
						_sponge(p, col)
					_block(Vector2(x, zz), 0.6)
					break
	# 바위
	for k in int(cfg.get("rocks", 40)):
		for t in 20:
			var x := _rng.randf_range(-half_w + 2, half_w - 2)
			var zz := _rng.randf_range(-half_d + 2, half_d - 2)
			var r := _rng.randf_range(0.5, 1.6) if _rng.randf() < 0.85 else _rng.randf_range(1.8, 2.8)
			if tidy and _path_dist(x, zz) < r + 3.5:
				continue
			if _free_spot(x, zz, r):
				_rock(Vector3(x, ground_height(x, zz) - r * 0.25, zz), r)
				_block(Vector2(x, zz), r * 0.8)
				break
	# 다시마 숲 + 판 가장자리 (가운데 길 쪽은 비워서 카메라를 가리지 않게)
	for kf in cfg.get("kelp_forests", []):
		var c: Vector2 = kf[0]
		var spread: Vector2 = kf[1]
		for k in int(kf[2]):
			for t in 10:
				var x := c.x + _rng.randfn(0.0, spread.x)
				var zz := c.y + _rng.randfn(0.0, spread.y)
				if _free_spot(x, zz, 0.4):
					_kelp(Vector3(x, ground_height(x, zz), zz), _rng.randf_range(4.0, 7.5))
					break
	for k in int(cfg.get("kelp_edge", 40)):
		for t in 10:
			var x := _rng.randf_range(-half_w + 1.5, half_w - 1.5)
			var zz := _rng.randf_range(-half_d + 1.5, half_d - 1.5)
			if absf(x) < half_w - 5.0 and absf(zz) < half_d - 4.0:
				continue
			if tidy and zz > half_d - 8.0:
				continue      # 남쪽 가장자리 다시마는 카메라 바로 앞을 가로질러 판을 가림
			if _free_spot(x, zz, 0.4):
				_kelp(Vector3(x, ground_height(x, zz), zz), _rng.randf_range(3.5, 6.5))
				break
	# 언덕 가장자리 바위 (절벽 아래가 맨땅으로 뚝 끊기지 않게)
	for pl in plateaus:
		var pc: Vector2 = pl["c"]
		var pr: Vector2 = pl["r"]
		var pn := int((pr.x + pr.y) * 1.7)
		for k in pn:
			var a := TAU * k / pn + _rng.randf_range(-0.12, 0.12)
			var f := _rng.randf_range(1.03, 1.2)
			var x := pc.x + cos(a) * pr.x * f
			var z := pc.y + sin(a) * pr.y * f
			var rr := _rng.randf_range(0.45, 1.25)
			if _free_spot(x, z, rr * 0.7):
				_rock(Vector3(x, ground_height(x, z) - rr * 0.3, z), rr)
				_block(Vector2(x, z), rr * 0.8)
	# 칸 받침 모서리에 자잘한 돌 · 풀 (칸이 땅에 붙어 있는 느낌)
	var peb := SphereMesh.new()
	peb.radius = 0.12
	peb.height = 0.12
	peb.radial_segments = 10
	peb.rings = 5
	var peb_cols := [Color(0.6, 0.58, 0.52), Color(0.7, 0.62, 0.55), Color(0.5, 0.56, 0.52), Color(0.66, 0.64, 0.6)]
	var px_list := []
	var pc_list := []
	for sp in ([] if tidy else spaces):
		if sp["kind"] == "start" or sp.get("deck", false) or _in_chasm((sp["base"] as Vector3).x, (sp["base"] as Vector3).z):
			continue
		var b3: Vector3 = sp["base"]
		var tb := Basis(Vector3.UP, sp["yaw"])
		var half := tile_size * 0.5 + 0.3
		for corner in 4:
			if _rng.randf() < 0.55:
				continue
			var cx := -1.0 if corner % 2 == 0 else 1.0
			var cz := -1.0 if corner < 2 else 1.0
			var cp := b3 + tb * Vector3(cx * half, 0, cz * half)
			for q in _rng.randi_range(2, 4):
				var o := Vector3(_rng.randf_range(-0.35, 0.35), 0, _rng.randf_range(-0.35, 0.35))
				var pp := cp + o
				var sc := _rng.randf_range(0.6, 1.4)
				px_list.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * 0.7, sc * 1.2)), Vector3(pp.x, ground_height(pp.x, pp.z) + 0.02, pp.z)))
				pc_list.append(peb_cols[_rng.randi() % peb_cols.size()])
	if px_list.size() > 0:
		var pm := StandardMaterial3D.new()
		pm.vertex_color_use_as_albedo = true
		pm.roughness = 0.75
		_multi(peb, pm, px_list, pc_list)
	# 험한 길 옆 큰 바위들
	for sp in spaces:
		if not sp.get("rough", false):
			continue
		var b3: Vector3 = sp["base"]
		var side := Basis(Vector3.UP, sp["yaw"]).x
		for sd: float in [-1.0, 1.0]:
			if _rng.randf() < 0.45:
				continue
			var q := b3 + side * sd * _rng.randf_range(2.4, 3.2)
			var rr := _rng.randf_range(0.6, 1.2)
			if _free_spot(q.x, q.z, rr * 0.6):
				_rock(Vector3(q.x, ground_height(q.x, q.z) - rr * 0.2, q.z), rr)
				_block(Vector2(q.x, q.z), rr * 0.8)
	_seagrass()
	_scatter()
	# 물고기 떼
	for f in cfg.get("fish", []):
		_fish_school(f[0], f[1], f[2], f[3], f[4], f[5], f[6])
	# 해파리
	for jp in cfg.get("jellies", []):
		_jelly(jp, [Color(1.0, 0.55, 0.8), Color(0.65, 0.6, 1.0), Color(0.5, 0.95, 0.95)][_rng.randi() % 3])


# ── 물방울·빛줄기 ────────────────────────────────────────────
func _bubble_mesh(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 1.0, 0.97, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.emission_enabled = true
	m.emission = Color(0.4, 0.7, 0.65)
	m.emission_energy_multiplier = 0.4
	s.material = m
	return s


func bubbles_at(p: Vector3, amount: int, radius: float, one_shot: bool = false) -> CPUParticles3D:
	if surface:
		return _spray_at(p, amount, radius, one_shot)
	var c := CPUParticles3D.new()
	c.mesh = _bubble_mesh(0.09)
	c.amount = amount
	c.lifetime = 4.0
	c.one_shot = one_shot
	c.explosiveness = 0.9 if one_shot else 0.0
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = radius
	c.direction = Vector3.UP
	c.spread = 18.0
	c.gravity = Vector3(0, 1.4, 0)
	c.initial_velocity_min = 0.6
	c.initial_velocity_max = 1.6
	c.scale_amount_min = 0.5
	c.scale_amount_max = 2.2
	c.position = p
	add_child(c)
	c.emitting = true
	return c


func _effects() -> void:
	for v in volcanoes:
		var at: Vector2 = v["at"]
		bubbles_at(Vector3(at.x, natural_height(at.x, at.y) + 0.5, at.y), 40, 0.6)
	for c in chasms:
		var cc: Vector2 = c["c"]
		bubbles_at(Vector3(cc.x, -float(c["depth"]) + 0.5, cc.y), 14, 1.5)
	# 떠다니는 알갱이
	var snow := CPUParticles3D.new()
	# 둥글고 가장자리가 흐린 점 (예전엔 각진 구라서 카메라 가까이 오면 네모 종잇조각처럼 보였음)
	var sm := QuadMesh.new()
	sm.size = Vector2(0.075, 0.075)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.width = 32
	gt.height = 32
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.8, 0.97, 0.93, 0.6)
	smat.albedo_texture = gt
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA      # 코앞의 알갱이는 사라지게
	smat.distance_fade_min_distance = 2.0
	smat.distance_fade_max_distance = 5.5
	sm.material = smat
	snow.mesh = sm
	snow.amount = int(400 * clampf(half_w * half_d / 400.0, 1.0, 5.0))
	snow.lifetime = 14.0
	snow.preprocess = 14.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(half_w, 4.0, half_d)
	snow.position = Vector3(0, 4.0, 0)
	snow.gravity = Vector3(0, -0.03, 0)
	snow.initial_velocity_min = 0.0
	snow.initial_velocity_max = 0.15
	snow.spread = 180.0
	add_child(snow)
	# 빛줄기
	for k in int(cfg.get("rays", 9)):
		var q := QuadMesh.new()
		q.size = Vector2(_rng.randf_range(2.0, 5.0), 34.0)
		var m := ShaderMaterial.new()
		m.shader = RayShader
		m.set_shader_parameter("phase", _rng.randf() * TAU)
		m.set_shader_parameter("strength", _rng.randf_range(0.025, 0.06) * float(cfg.get("ray_strength", 1.0)))
		var p := Vector3(_rng.randf_range(-half_w, half_w), 14.0, _rng.randf_range(-half_d, half_d))
		var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3(0, 0, 1), deg_to_rad(18))
		_mi(q, m, p, b)


# ── 칸 소품 (포탈 고리 · 상점 노점 · 찬스 카드) ───────────────
func _unshaded(c: Color, energy: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


func _tile_props() -> void:
	for i in spaces.size():
		match String(spaces[i]["kind"]):
			"portal":
				_portal_gate(i)
			"shop":
				_shop_stall(i)
			"chance":
				_chance_card(i)
			"harpoon":
				_harpoon_gun(i)
			"eel":
				_eel_den(i)
			"goal":
				_finish_gate(i)
			"gate_tide", "gate_cliff", "gate_stairs":
				_gate_posts(i)


## 개울 · 폭포: 가운데 줄기를 따라 땅 위에 물 띠를 깔고 (절벽에선 그대로 쏟아져 내려 폭포), 폭포 밑엔 물보라
func _rivers() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/river.gdshader")
	for rv in rivers:
		var pts: Array = rv["pts"]
		var w0 := float(rv.get("w", 2.4))
		var w := w0
		# 0.35 m 간격으로 다시 나눔
		var cs := []
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var n := maxi(1, int(a.distance_to(b) / 0.35))
			for k in n:
				cs.append(a.lerp(b, float(k) / n))
		cs.append(pts[pts.size() - 1])
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var along := 0.0
		var prev_y := INF
		var rows := []
		for k in cs.size():
			var c: Vector2 = cs[k]
			var dir: Vector2 = ((cs[mini(k + 1, cs.size() - 1)] as Vector2) - (cs[maxi(k - 1, 0)] as Vector2)).normalized()
			var side := Vector2(-dir.y, dir.x)
			var bed := _island_height(c.x, c.y)
			var bank := bed + river_cut(c.x, c.y)
			var y := maxf(bank - 0.27, bed + 0.07)
			if bank < WATER_Y + 0.02:
				y = WATER_Y + 0.03
			var drop := 0.0 if prev_y == INF else prev_y - y
			var stp := clampf(drop / 0.35, 0.0, 1.0)      # 한 칸(0.35 m)에 0.35 m 이상 떨어지면 폭포
			if k > 0:
				along += (c - (cs[k - 1] as Vector2)).length() + maxf(drop, 0.0)
			rows.append([c, side, y, along, stp, river_width(rv, float(k) / maxf(cs.size() - 1, 1))])
			if prev_y != INF and drop > 1.2 and (rows.size() < 3 or float(rows[rows.size() - 2][4]) < 0.5):
				pass
			prev_y = y
			if bank < WATER_Y - 0.1 and k > 4:
				break      # 바다에 닿음
		# 폭포가 끝나는 곳(가파르다 → 평평)엔 물보라
		for k in range(1, rows.size()):
			if float(rows[k - 1][4]) > 0.6 and float(rows[k][4]) < 0.3:
				var cc: Vector2 = rows[k][0]
				_waterfall_mist(Vector3(cc.x, float(rows[k][2]), cc.y), w)
		for k in rows.size() - 1:
			var r0: Array = rows[k]
			var r1: Array = rows[k + 1]
			var verts := []
			for rr: Array in [r0, r1]:
				var c: Vector2 = rr[0]
				var sd: Vector2 = rr[1]
				var yy := float(rr[2])
				var ww := float(rr[5])
				verts.append([Vector3(c.x - sd.x * ww * 0.5, yy, c.y - sd.y * ww * 0.5), Vector2(0, float(rr[3]) / w0), float(rr[4])])
				verts.append([Vector3(c.x + sd.x * ww * 0.5, yy, c.y + sd.y * ww * 0.5), Vector2(1, float(rr[3]) / w0), float(rr[4])])
			for idx in [0, 1, 2, 1, 3, 2]:
				var v: Array = verts[idx]
				st.set_color(Color(float(v[2]), 0, 0))
				st.set_uv(v[1])
				st.set_normal(Vector3.UP)
				st.add_vertex(v[0])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		for k in range(0, rows.size(), 4):
			var cb: Vector2 = rows[k][0]
			_block(cb, w * 0.5 + 0.4)


func _waterfall_mist(at: Vector3, w: float) -> void:
	var c := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.09
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.94, 0.97, 0.98, 0.2)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = m
	c.mesh = sm
	c.amount = 60
	c.lifetime = 0.9
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(w * 0.4, 0.1, w * 0.4)
	c.direction = Vector3.UP
	c.spread = 50.0
	c.gravity = Vector3(0, -1.0, 0)
	c.initial_velocity_min = 0.8
	c.initial_velocity_max = 1.8
	c.scale_amount_min = 1.0
	c.scale_amount_max = 2.6
	c.position = at + Vector3(0, 0.15, 0)
	add_child(c)


## 석상 칸 옆 돌 석상: 칸을 바라보고 섬. 받침 · 몸통 · 긴 얼굴(눈썹 · 코 · 입) · 눈 (평소엔 꺼진 돌 눈, 켜지면 빛남)
## 등대 계단 표시: 결승까지 남은 칸 수를 새긴 돌기둥을 마지막 몇 칸 옆에 세움
##   dist = {칸: 남은 칸}. 결승은 딱 맞는 숫자로만 들어가니 미리 세어 볼 수 있게
func final_markers(dist: Dictionary, n: int) -> void:
	var font := load("res://fonts/GowunBatang-Bold.ttf") as Font
	for i in spaces.size():
		var d := int(dist.get(i, 9999))
		if d < 1 or d > n:
			continue
		var base: Vector3 = spaces[i]["base"]
		var dir := Vector3.ZERO
		for j in spaces[i]["links"]:
			var o: Vector3 = spaces[j]["base"]
			var dd := Vector3(o.x - base.x, 0, o.z - base.z).normalized()
			dir += dd if spaces[i].get("next", []).has(j) else -dd
		dir = dir.normalized() if dir.length() > 0.1 else Vector3(1, 0, 0)
		var side := Vector3(dir.z, 0, -dir.x)
		# 다른 칸 · 낭떠러지에서 먼 쪽
		var best := 1.0
		var bs := -INF
		for sg: float in [1.0, -1.0]:
			var q := base + side * sg * 1.85
			var md := INF
			for k in spaces.size():
				if k != i:
					var b: Vector3 = spaces[k]["base"]
					md = minf(md, Vector2(q.x - b.x, q.z - b.z).length())
			md -= absf(ground_height(q.x, q.z) - base.y) * 2.0
			if md > bs:
				bs = md
				best = sg
		var q := base + side * best * 1.85
		var root := Node3D.new()
		root.position = Vector3(q.x, ground_height(q.x, q.z) - 0.08, q.z)
		root.rotation.y = atan2(dir.x, dir.z)
		add_child(root)
		var stone := _rock_mat(i)
		var post := BoxMesh.new()
		post.size = Vector3(0.46, 1.05, 0.46)
		_mesh(post, stone, root, Vector3(0, 0.52, 0))
		var cap := BoxMesh.new()
		cap.size = Vector3(0.58, 0.12, 0.58)
		_mesh(cap, stone, root, Vector3(0, 1.1, 0))
		var foot := BoxMesh.new()
		foot.size = Vector3(0.62, 0.14, 0.62)
		_mesh(foot, stone, root, Vector3(0, 0.07, 0))
		# 새긴 숫자 (앞 · 뒤): 짙은 홈 + 위쪽 밝은 가장자리
		for sg: float in [1.0, -1.0]:
			var l := Label3D.new()
			l.text = str(d)
			l.font = font
			l.font_size = 120
			l.pixel_size = 0.0034
			l.modulate = Color(0.16, 0.13, 0.1)
			l.outline_size = 10
			l.outline_modulate = Color(0.78, 0.74, 0.66, 0.55)
			l.double_sided = false
			l.shaded = true
			l.position = Vector3(0, 0.62, sg * 0.236)
			l.rotation.y = 0.0 if sg > 0 else PI
			root.add_child(l)
		_block(Vector2(q.x, q.z), 0.6)


func _mesh(m: Mesh, mat: Material, parent: Node3D, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


func _statues() -> void:
	# 석상 칸마다 길 옆 두 자리 (왼 · 오른). 석상들은 모두 같은 쪽에 나란히 서도록 두 쪽 점수를 합쳐 고름
	var cands := {}
	var score := {1.0: 0.0, -1.0: 0.0}
	for i in spaces.size():
		var kind := String(spaces[i]["kind"])
		if kind != "statue_blue" and kind != "statue_red":
			continue
		var base: Vector3 = spaces[i]["base"]
		var dir := Vector3.ZERO
		for j in spaces[i]["links"]:
			var o: Vector3 = spaces[j]["base"]
			var d := Vector3(o.x - base.x, 0, o.z - base.z).normalized()
			dir += d if spaces[i].get("next", []).has(j) else -d
		dir = dir.normalized() if dir.length() > 0.1 else Vector3(1, 0, 0)
		var side := Vector3(dir.z, 0, -dir.x)
		cands[i] = {}
		for sg: float in [1.0, -1.0]:
			var q := base + side * sg * STATUE_GAP
			var md := INF
			for k in spaces.size():
				if k == i:
					continue
				var b: Vector3 = spaces[k]["base"]
				md = minf(md, Vector2(q.x - b.x, q.z - b.z).length())
			if coast_dist(q.x, q.z) > -2.0:
				md -= 10.0
			var slope := absf(ground_height(q.x + 1.2, q.z) - ground_height(q.x - 1.2, q.z)) + absf(ground_height(q.x, q.z + 1.2) - ground_height(q.x, q.z - 1.2))
			md -= slope * 3.0
			score[sg] += minf(md, 6.0)
			cands[i][sg] = q
	var pick := 1.0 if score[1.0] >= score[-1.0] else -1.0
	for i in cands.keys():
		var q: Vector3 = cands[i][pick]
		var base: Vector3 = spaces[i]["base"]
		var at := Vector3(q.x, ground_height(q.x, q.z), q.z)
		var face := atan2(base.x - at.x, base.z - at.z)     # 칸 쪽을 봄
		statues[i] = _statue_model(at, face, String(spaces[i]["kind"]) == "statue_blue")
		_block(Vector2(at.x, at.z), 1.9)


func _statue_model(at: Vector3, face: float, blue: bool) -> Dictionary:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = face
	add_child(root)
	# 파란 석상: 푸른 기 도는 현무암 · 청금석 안료 / 빨간 석상: 붉은 사암 · 진사 안료
	var stone_c := Color(0.42, 0.45, 0.5) if blue else Color(0.64, 0.36, 0.27)
	var paint_c := Color(0.12, 0.26, 0.58) if blue else Color(0.6, 0.14, 0.08)
	var stone := _smat(stone_c, "stone", 0.0, 0.55)
	var stone2 := _smat(stone_c.darkened(0.15), "stone", 0.0, 0.85)
	var paint := _smat(paint_c, "stone", 0.0, 0.25)
	var b := Basis()
	# 받침: 깨지고 이가 빠진 큰 돌판 두 장 (살짝 비뚤게) + 둘레 잔돌
	_mi(_rbox(Vector3(3.6, 0.35, 3.3), 0.1), stone2, Vector3(0.03, 0.15, -0.02), Basis(Vector3.UP, 0.04), root)
	_mi(_rbox(Vector3(3.1, 0.32, 2.8), 0.08), stone2, Vector3(-0.02, 0.48, 0.02), Basis(Vector3.UP, -0.03), root)
	_mi(_rbox(Vector3(2.75, 0.42, 2.4), 0.06), stone, Vector3(0.0, 0.84, 0.0), Basis(Vector3.UP, 0.02), root)
	_mi(_rbox(Vector3(2.77, 0.08, 2.42), 0.02), paint, Vector3(0.0, 0.9, 0.0), Basis(Vector3.UP, 0.02), root)
	var rr := RandomNumberGenerator.new()
	rr.seed = int(at.x * 13.0 + at.z * 7.0)
	for k in 6:
		var a2 := rr.randf() * TAU
		var rk := SphereMesh.new()
		rk.radius = rr.randf_range(0.12, 0.24)
		rk.height = rk.radius * rr.randf_range(1.0, 1.4)
		rk.radial_segments = 7
		rk.rings = 4
		_mi(rk, stone2, Vector3(cos(a2) * 1.85, 0.05, sin(a2) * 1.65), Basis(Vector3(rr.randf(), 1, rr.randf()).normalized(), rr.randf() * TAU), root)
	# 몸통 + 머리: 한 덩어리로 깎은 석상
	var sculpt: Array = _prep.statue[blue]
	_mi(_mesh_of(sculpt[0]), stone, Vector3(0, 1.03, 0), b, root)
	# 눈: 깊은 눈구멍 안쪽의 둥근 돌 (켜지면 빛남)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.1, 0.1, 0.11)
	eye_mat.roughness = 0.4
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(0.35, 0.65, 1.0) if blue else Color(1.0, 0.28, 0.16)
	eye_mat.emission_energy_multiplier = 0.0
	var eyes := []
	var lights := []
	for ep: Vector3 in sculpt[1]:
		var e := SphereMesh.new()
		e.radius = 0.1
		e.height = 0.17
		var pos := Vector3(0, 1.03, 0) + ep
		eyes.append(_mi(e, eye_mat, pos, Basis().scaled(Vector3(1.3, 0.9, 0.7)), root))
		var lt := OmniLight3D.new()
		lt.light_color = eye_mat.emission
		lt.light_energy = 0.0
		lt.omni_range = 4.5
		lt.position = pos + Vector3(0, 0, 0.3)
		root.add_child(lt)
		lights.append(lt)
	return {"node": root, "eyes": eyes, "eye_mat": eye_mat, "lights": lights, "blue": blue}


## 깎아 만든 석상 (발끝 받침 위 0 → 정수리 h). 앞은 +z.
## 몸통은 어깨가 넓은 둥근 기둥, 머리는 길쭉한 얼굴. 앞쪽에 눈썹 · 움푹한 눈 · 긴 콧날 · 콧방울 · 입술 · 턱,
## 옆엔 귀, 몸통엔 배 위에 모은 두 손과 팔 부조. 겉면은 비바람에 닳은 울퉁불퉁함.
## 돌려줌: [메시, [왼눈 · 오른눈 자리], 가슴 문양 자리]
func _sculpt_statue(h: float, ph: float) -> Array:
	var seg := 128
	var rows := 150
	# 네모난 단면은 각도로 나누면 점이 모서리에만 몰림 → 둘레 길이를 따라 고르게 나눈 각도 표를 먼저 만듦
	var dense := 4000
	var acc := [0.0]
	var prev := Vector2.ZERO
	for k in dense + 1:
		var thk := PI + float(k) / dense * TAU
		var q := Vector2(signf(sin(thk)) * pow(absf(sin(thk)), 0.2), 0.62 * signf(cos(thk)) * pow(absf(cos(thk)), 0.2))
		if k > 0:
			acc.append(float(acc[k - 1]) + q.distance_to(prev))
		prev = q
	var total: float = acc[dense]
	var ths := []
	var kk := 0
	for i in seg + 1:
		var target := total * float(i) / seg
		while kk < dense and float(acc[kk + 1]) < target:
			kk += 1
		ths.append(PI + float(kk) / dense * TAU)
	var pts := []
	for j in rows + 1:
		var y := float(j) / rows
		var row := []
		for i in seg + 1:
			row.append(_statue_point(ths[i], y, h, ph))      # 이음매는 등 뒤에
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j in rows:
		for i in seg:
			var a: Vector3 = pts[j][i]
			var b2: Vector3 = pts[j][i + 1]
			var c: Vector3 = pts[j + 1][i]
			var d: Vector3 = pts[j + 1][i + 1]
			for v in [a, c, b2, b2, c, d]:
				st.set_uv(Vector2(v.x + v.z, v.y) * 0.6)
				st.add_vertex(v)
	st.generate_normals()
	st.generate_tangents()
	# 눈 자리: 눈구멍 가운데 (겉면보다 살짝 안쪽)
	var eyes := []
	for ux: float in [-0.135 * STATUE_W, 0.135 * STATUE_W]:
		var ye := 0.765
		var lo := 0.0
		var hi := PI * 0.5
		for it in 40:
			var mid := (lo + hi) * 0.5
			if _statue_point(mid, ye, h, ph).x < absf(ux):
				lo = mid
			else:
				hi = mid
		var sp := _statue_point(lo * signf(ux), ye, h, ph)
		eyes.append(sp + Vector3(0, 0, 0.02))
	var chest := _statue_point(0.0, 0.34, h, ph) + Vector3(0, 0, 0.01)
	return [st.commit_to_arrays(), eyes, chest]


func _statue_rx(y: float) -> float:
	var r := lerpf(0.6, 0.68, smoothstep(0.0, 0.42, y))             # 몸통 (어깨로 갈수록 넓게)
	r = lerpf(r, 0.4, smoothstep(0.445, 0.47, y))                   # 어깨에서 머리로 턱 꺾임 (각진 어깨 선반)
	return r


## 매끈한 계단: a~b 사이에서 1 (가장자리 s 만큼만 부드럽게) → 깎아 낸 면처럼 각진 굴곡
func _sbox(v: float, a: float, b: float, s: float) -> float:
	return smoothstep(a - s, a + s, v) * smoothstep(b + s, b - s, v)


## 각진 석상: 단면이 둥근 네모(초타원)라 앞 · 옆이 평평한 면이고 모서리만 둥글게 닳음.
## 얼굴은 정으로 쪼아 낸 듯 각진 굴곡: 선반처럼 튀어나온 눈썹 · 네모난 눈구멍 · 삼각 쐐기 콧날 · 각진 입술 · 네모 턱 · 판자 같은 귀
func _statue_point(th: float, y: float, h: float, ph: float) -> Vector3:
	var rx := _statue_rx(y)
	var rz := lerpf(0.42, 0.37, smoothstep(0.445, 0.47, y))
	var top := 1.0
	if y > 0.985:
		top = 1.0 - smoothstep(0.985, 1.0, y) * 0.12                  # 정수리: 평평한 윗면, 모서리만 아주 살짝
	var sx := sin(th)
	var cz := cos(th)
	var pe := 2.0 / 10.0                                             # 초타원 (10 제곱) → 거의 네모난 단면, 모서리만 살짝 닳음
	var qx := signf(sx) * pow(absf(sx), pe)
	var qz := signf(cz) * pow(absf(cz), pe)
	var x := rx * qx * top
	var z := rz * qz * top
	var u := x
	var front := smoothstep(0.55, 0.8, qz)                           # 앞면 (평평한 얼굴 · 가슴)
	var sidew := smoothstep(0.8, 0.95, absf(qx)) * float(qz > -0.4)
	var dz := 0.0
	var dx := 0.0
	if y > 0.5:
		dz += 0.07 * _sbox(y, 0.792, 0.83, 0.006) * _sbox(absf(u), -1.0, 0.31, 0.015)                  # 눈썹 선반
		dz -= 0.06 * _sbox(y, 0.745, 0.785, 0.007) * _sbox(absf(u), 0.055, 0.215, 0.012)               # 네모난 눈구멍
		var t := clampf((0.79 - y) / 0.14, 0.0, 1.0)
		var nw := lerpf(0.05, 0.13, t)
		dz += lerpf(0.06, 0.24, t) * maxf(0.0, 1.0 - absf(u) / nw) * _sbox(y, 0.645, 0.8, 0.004)      # 쐐기 콧날 (아래로 갈수록 높고 넓게)
		dz += 0.03 * _sbox(y, 0.612, 0.632, 0.004) * _sbox(absf(u), -1.0, 0.13, 0.01)                  # 윗입술
		dz -= 0.025 * _sbox(y, 0.6, 0.607, 0.002) * _sbox(absf(u), -1.0, 0.12, 0.01)                   # 다문 입
		dz += 0.022 * _sbox(y, 0.585, 0.6, 0.003) * _sbox(absf(u), -1.0, 0.11, 0.01)                   # 아랫입술
		dz += 0.05 * _sbox(y, 0.535, 0.575, 0.006) * _sbox(absf(u), -1.0, 0.17, 0.012)                 # 네모 턱
		dz -= 0.02 * _sbox(y, 0.64, 0.72, 0.01) * _sbox(absf(u), 0.2, 0.33, 0.015)                     # 볼 아래 깎인 면
		dx += 0.055 * _sbox(y, 0.68, 0.83, 0.008) * _sbox(z, -0.12, 0.12, 0.02) * sidew                 # 판자 같은 귀
	else:
		dz += 0.045 * _sbox(y, 0.165, 0.235, 0.006) * _sbox(absf(u), -1.0, 0.33, 0.015)                # 배 위에 모은 두 손
		for k in 4:
			dz -= 0.012 * _sbox(absf(u), 0.04 + k * 0.075, 0.05 + k * 0.075, 0.004) * _sbox(y, 0.165, 0.235, 0.004)   # 손가락 홈
		dx += 0.04 * _sbox(y, 0.06, 0.42, 0.01) * _sbox(z, -0.18, 0.2, 0.02) * sidew                   # 몸에 붙인 팔
		dz += 0.025 * _sbox(y, 0.43, 0.47, 0.006) * front                                                # 목 둘레 띠
	dz *= front
	# 정으로 쪼아 낸 자국 · 닳은 모서리 (각을 해치지 않게 잘게)
	var n := (_noise2(qx * 3.0 + ph, y * 12.0 + qz * 3.0) - 0.5) * 0.012 + (_noise2(qx * 9.0 + ph + 3.0, y * 34.0 + qz * 9.0) - 0.5) * 0.008
	x += signf(x) * (dx + n * absf(qx))
	z += dz + n * qz
	return Vector3(x * STATUE_W, y * h, z * STATUE_W)


## 석상 눈 켜기 · 끄기 (0 ~ 1)
func statue_eyes(tile: int, on: float) -> void:
	if not statues.has(tile):
		return
	var s: Dictionary = statues[tile]
	(s["eye_mat"] as StandardMaterial3D).emission_energy_multiplier = on * 9.0
	(s["eye_mat"] as StandardMaterial3D).albedo_color = Color(0.12, 0.12, 0.14).lerp(Color(1, 1, 1), on * 0.6)
	for lt in s["lights"]:
		(lt as OmniLight3D).light_energy = on * 2.2


## 바다 위 잔교 칸 받침: 칸보다 넓은 널판 단 + 네 귀퉁이 굵은 말뚝 (바닷속까지) + 가로 버팀목
func _pier_platform(base: Vector3, b: Basis, size: float) -> void:
	var plank := _wood(Color(0.52, 0.38, 0.24), Vector3(1, 0, 0), 0.15)
	var post := _wood(Color(0.32, 0.22, 0.14), Vector3(0, 1, 0), 0.5)
	var w := size + 1.3
	var n := 9
	for k in n:
		var z := lerpf(-w * 0.5, w * 0.5, (k + 0.5) / n)
		_mi(_rbox(Vector3(w + _rng.randf_range(-0.08, 0.08), 0.12, w / n * 0.92), 0.02), plank, base + b * Vector3(0, -0.04, z), b)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var q := base + b * Vector3(cx * (w * 0.5 - 0.15), 0, cz * (w * 0.5 - 0.15))
			_rod(q + Vector3(0, -4.0, 0), q + Vector3(0, 0.35, 0), 0.16, post, null, 8, 0.18)
			_mi(_torus_mesh(0.18, 0.03), _mat(Color(0.75, 0.65, 0.45), 0.9), q + Vector3(0, 0.15, 0))
	for cz: float in [-1.0, 1.0]:
		_mi(_rbox(Vector3(w, 0.18, 0.16), 0.02), post, base + b * Vector3(0, -0.8, cz * (w * 0.5 - 0.15)), b)


## 잔교 칸 사이: 널판 길 (가운데 말뚝 한 쌍) + 양옆 밧줄 난간
func _pier_walk(p0: Vector3, p1: Vector3, y0: float, y1: float, bas: Basis, glen: float) -> void:
	var plank := _wood(Color(0.5, 0.36, 0.22), Vector3(1, 0, 0), 0.15)
	var plank2 := _wood(Color(0.44, 0.31, 0.19), Vector3(1, 0, 0), 0.15)
	var post := _wood(Color(0.32, 0.22, 0.14), Vector3(0, 1, 0), 0.5)
	var rope := _mat(Color(0.78, 0.68, 0.48), 0.9)
	var a := Vector3(p0.x, y0 + TILE_H - 0.12, p0.z)
	var c := Vector3(p1.x, y1 + TILE_H - 0.12, p1.z)
	var span := (c - a).length()
	var pitch := -atan2(c.y - a.y, glen)
	var pb := bas * Basis(Vector3(1, 0, 0), pitch)
	var n := maxi(3, int(round(span / 0.3)))
	for k in n:
		var f := (k + 0.5) / n
		_mi(_rbox(Vector3(1.7 * link_w + _rng.randf_range(-0.07, 0.07), 0.08, span / n * 0.9), 0.02), plank if k % 3 else plank2,
			a.lerp(c, f), pb * Basis(Vector3.UP, _rng.randf_range(-0.03, 0.03)))
	var mid := a.lerp(c, 0.5)
	for sd: float in [-1.0, 1.0]:
		var q := mid + bas.x * sd * 0.95 * link_w
		_rod(q + Vector3(0, -4.2, 0), q + Vector3(0, 0.9, 0), 0.1, post, null, 8, 0.12)
		for e: float in [0.02, 0.98]:
			var r0 := a.lerp(c, e) + bas.x * sd * 0.95 * link_w
			_rod(r0 + Vector3(0, -0.1, 0), r0 + Vector3(0, 0.9, 0), 0.06, post, null, 6, 0.07)
		for hgt: float in [0.85, 0.45]:
			var prev := a + bas.x * sd * 0.95 * link_w + Vector3(0, hgt, 0)
			for k in 4:
				var t := (k + 1) / 4.0
				var nx := a.lerp(c, t) + bas.x * sd * 0.95 * link_w + Vector3(0, hgt - sin(t * PI) * 0.1, 0)
				_rod(prev, nx, 0.02, rope)
				prev = nx


## 횃불 불꽃: 늘 카메라를 보는 일렁이는 불 (p = 불 밑동)
var _flame_mat: ShaderMaterial


func _flame(p: Vector3, h: float, parent: Node = null) -> void:
	if _flame_mat == null:
		_flame_mat = ShaderMaterial.new()
		_flame_mat.shader = preload("res://shaders/flame.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2(h * 0.62, h)
	q.center_offset = Vector3(0, h * 0.5, 0)
	var mi := _mi(q, _flame_mat, p, Basis(), parent)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0


## 단과 단을 잇는 큰 계단: 양옆 나무 난간 (기둥 + 밧줄) + 아래위 횃불 한 쌍
func _grand_stairs(p0: Vector3, p1: Vector3, y0: float, y1: float, bas: Basis, glen: float) -> void:
	var post := _wood(Color(0.36, 0.25, 0.15), Vector3(0, 1, 0), 0.3)
	var rope := _mat(Color(0.78, 0.68, 0.48), 0.9)
	var a := Vector3(p0.x, y0 + TILE_H, p0.z)
	var c := Vector3(p1.x, y1 + TILE_H, p1.z)
	var posts := 4
	for sd: float in [-1.0, 1.0]:
		var prev := Vector3.INF
		for k in posts + 1:
			var f := float(k) / posts
			var q := a.lerp(c, f) + bas.x * sd * 1.25 * link_w
			var gy := maxf(ground_height(q.x, q.z), lerpf(y0, y1, f) + 0.1)
			var tp := Vector3(q.x, gy + 1.0, q.z)
			_rod(Vector3(q.x, gy - 0.3, q.z), tp, 0.07, post, null, 6, 0.08)
			if prev != Vector3.INF:
				_rod(prev, tp, 0.03, rope)
				_rod(prev - Vector3(0, 0.45, 0), tp - Vector3(0, 0.45, 0), 0.025, rope)
			prev = tp
		# 횃불: 계단 아래 · 위 양옆
		for e: float in [0.0, 1.0]:
			var q := a.lerp(c, e) + bas.x * sd * 1.75 * link_w + bas.z * (-0.6 if e < 0.5 else 0.6)
			var gy := ground_height(q.x, q.z)
			_rod(Vector3(q.x, gy - 0.2, q.z), Vector3(q.x, gy + 1.7, q.z), 0.06, post, null, 6, 0.07)
			_mi(_cyl(0.18, 0.1, 0.22, 8), _mat(Color(0.2, 0.16, 0.12), 0.7), Vector3(q.x, gy + 1.78, q.z))
			_flame(Vector3(q.x, gy + 1.84, q.z), 0.75)
			_block(Vector2(q.x, q.z), 0.4)
		if sd > 0.0:
			var lt := OmniLight3D.new()
			lt.light_color = Color(1.0, 0.6, 0.28)
			lt.light_energy = 1.1
			lt.omni_range = 5.5
			lt.position = c + Vector3(0, 1.8, 0)
			add_child(lt)


## 해변 레이스 도착점: 칸을 가로지르는 나무 기둥 문 + 펄럭이는 체크 무늬 천 + 양쪽 횃불 + 높은 깃대
func _finish_gate(i: int) -> void:
	var top: Vector3 = spaces[i]["pos"]
	var yaw: float = spaces[i]["yaw"]
	var b := Basis(Vector3.UP, yaw)
	var root := Node3D.new()
	root.position = top
	root.basis = b
	add_child(root)
	var wood := _mat(Color(0.42, 0.28, 0.16), 0.85)
	var rope := _mat(Color(0.78, 0.68, 0.5), 0.95)
	var half := tile_size * 0.5 + 0.7
	for s: float in [-1.0, 1.0]:
		_rod(Vector3(s * half, -0.3, 0), Vector3(s * half, 4.4, 0), 0.16, wood, root, 10, 0.2)
		# 기둥 머리 밧줄 감기
		for k in 4:
			var r := MeshInstance3D.new()
			r.mesh = _cyl(0.2, 0.2, 0.06, 10)
			r.material_override = rope
			r.position = Vector3(s * half, 3.6 + k * 0.1, 0)
			root.add_child(r)
		# 횃불
		# 횃불: 쇠 그릇 + 위로 가늘어지는 불꽃 (공처럼 보이지 않게)
		var bowl := MeshInstance3D.new()
		bowl.mesh = _cyl(0.24, 0.12, 0.2, 10)
		bowl.material_override = _mat(Color(0.15, 0.13, 0.12), 0.5, 0.7)
		bowl.position = Vector3(s * half, 4.45, 0)
		root.add_child(bowl)
		var fl := MeshInstance3D.new()
		fl.mesh = _cyl(0.0, 0.17, 0.55, 8)
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = Color(1.0, 0.62, 0.22, 0.85)
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fl.material_override = fmat
		fl.position = Vector3(s * half, 4.8, 0)
		root.add_child(fl)
		flag_nodes.append(fl)
		var lt := OmniLight3D.new()
		lt.light_color = Color(1.0, 0.62, 0.28)
		lt.light_energy = 1.4
		lt.omni_range = 6.0
		lt.position = fl.position
		root.add_child(lt)
	_rod(Vector3(-half - 0.3, 4.15, 0), Vector3(half + 0.3, 4.15, 0), 0.13, wood, root, 10, 0.13)
	# 체크 무늬 천 (두 기둥 사이에 매달림)
	var img := Image.create(256, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 256:
			var on := (int(x / 32) + int(y / 32)) % 2 == 0
			img.set_pixel(x, y, Color(0.95, 0.94, 0.9) if on else Color(0.06, 0.06, 0.07))
	var tex := ImageTexture.create_from_image(img)
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = tex
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.roughness = 0.9
	var q := QuadMesh.new()
	q.size = Vector2(half * 2.0, 0.9)
	q.subdivide_width = 16
	var cloth := MeshInstance3D.new()
	cloth.mesh = q
	cloth.material_override = cm
	cloth.position = Vector3(0, 3.62, 0)
	root.add_child(cloth)
	flag_nodes.append(cloth)
	# 높은 깃대 + 큰 체크 깃발 (멀리서도 도착점이 보이게)
	var pole_at := Vector3(half + 1.4, 0, -0.6)
	_rod(pole_at + Vector3(0, -0.3, 0), pole_at + Vector3(0, 9.0, 0), 0.08, _mat(Color(0.86, 0.84, 0.8), 0.4, 0.6), root, 8, 0.1)
	var fq := QuadMesh.new()
	fq.size = Vector2(3.2, 2.0)
	var flag := MeshInstance3D.new()
	flag.mesh = fq
	flag.material_override = cm
	flag.position = pole_at + Vector3(1.6, 8.0, 0)
	root.add_child(flag)
	flag_nodes.append(flag)


## 관문 칸: 길을 가로막는 돌기둥 두 개 + 밧줄 (조건을 맞춰야 지나감)
func _gate_posts(i: int) -> void:
	var top: Vector3 = spaces[i]["pos"]
	var root := Node3D.new()
	root.position = top
	root.basis = Basis(Vector3.UP, float(spaces[i]["yaw"]))
	add_child(root)
	var stone := _mat(Color(0.62, 0.6, 0.55), 0.95)
	var rope := _mat(Color(0.8, 0.68, 0.48), 0.95)
	var half := tile_size * 0.5 + 0.35
	for s: float in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		post.mesh = _cyl(0.28, 0.36, 1.6, 8)
		post.material_override = stone
		post.position = Vector3(s * half, 0.6, tile_size * 0.5)
		root.add_child(post)
		var cap := MeshInstance3D.new()
		cap.mesh = _cyl(0.36, 0.3, 0.18, 8)
		cap.material_override = stone
		cap.position = Vector3(s * half, 1.48, tile_size * 0.5)
		root.add_child(cap)
	# 축 늘어진 밧줄 (점 몇 개를 잇는 막대)
	var pts := []
	for k in 9:
		var f := k / 8.0
		pts.append(Vector3(lerpf(-half, half, f), 1.25 - sin(f * PI) * 0.35, tile_size * 0.5))
	for k in pts.size() - 1:
		_rod(pts[k], pts[k + 1], 0.05, rope, root, 6)


var flag_nodes: Array = []   ## 도착점 깃발 (바람에 펄럭이게 _process 에서 흔듦)


## 상점을 판 곳곳에 더 깖: 보통 칸 중에서 길을 따라 고르게, 다른 상점과 4 칸 이상 떨어지게 (항상 같은 자리)
func _extra_shops(n: int) -> void:
	if n <= 0:
		return
	var shops: Array = spaces_of_kind("shop")
	var cand := []
	for i in spaces.size():
		var kd: String = spaces[i]["kind"]
		if kd in ["plain", "minigame", "chance"] and not spaces[i].has("special") and not bool(spaces[i].get("bridge", false)) and not bool(spaces[i].get("ship", false)):
			cand.append(i)
	if cand.is_empty():
		return
	var step := maxf(1.0, float(cand.size()) / n)
	var f := step * 0.5
	var placed := 0
	while placed < n and f < cand.size():
		var i: int = cand[int(f)]
		var sp3: Vector3 = spaces[i]["pos"]
		if _graph_near(i, shops, 4) or _under_coil(Vector2(sp3.x, sp3.z)):
			f += 1.0
			continue
		spaces[i]["kind"] = "shop"
		spaces[i]["special"] = true
		shops.append(i)
		placed += 1
		f += step


## 전기뱀장어 감전 범위(앞뒤 EEL_RANGE 칸) 안에 갈림길 · START 가 있으면 판정이 애매함 →
## 범위에 갈림길이 없는 가장 가까운 평범한 칸과 자리를 바꿈 (다른 뱀장어와도 떨어지게 · 항상 같은 결과)
const EelRules := preload("res://scripts/board/rules.gd")
func _fix_eels() -> void:
	var r := int(EelRules.EEL_RANGE)
	var hubs := []
	for i in spaces.size():
		if spaces[i]["kind"] == "start" or spaces[i]["links"].size() > 2:
			hubs.append(i)
	var eels: Array = spaces_of_kind("eel")
	for e in eels.duplicate():
		if not _graph_near(e, hubs, r):
			continue
		var others := eels.filter(func(x: int) -> bool: return x != e)
		var ep: Vector3 = spaces[e]["base"]
		var best := -1
		# 다른 뱀장어와 되도록 멀리 (안 되면 조금 가까워도)
		for gap in [r + 4, r + 2, r + 1]:
			var bd := INF
			for j in spaces.size():
				var kd: String = spaces[j]["kind"]
				if not (kd in ["plain", "minigame", "chance"]) or spaces[j].has("special") \
						or bool(spaces[j].get("ship", false)) or bool(spaces[j].get("deck", false)) \
						or bool(spaces[j].get("bridge", false)) or _in_chasm((spaces[j]["base"] as Vector3).x, (spaces[j]["base"] as Vector3).z):
					continue
				if _graph_near(j, hubs, r) or _graph_near(j, others, gap):
					continue
				var d := (spaces[j]["base"] as Vector3).distance_to(ep)
				if d < bd:
					bd = d
					best = j
			if best >= 0:
				break
		if best < 0:
			continue
		spaces[e]["kind"] = spaces[best]["kind"]
		spaces[e].erase("special")
		spaces[best]["kind"] = "eel"
		spaces[best]["special"] = true
		eels.erase(e)
		eels.append(best)


## i 에서 길(links)을 따라 max_d 칸 안에 targets 중 하나가 있나
func _graph_near(i: int, targets: Array, max_d: int) -> bool:
	var seen := {i: 0}
	var q := [i]
	while not q.is_empty():
		var a: int = q.pop_front()
		if a in targets:
			return true
		if int(seen[a]) >= max_d:
			continue
		for b in spaces[a]["links"]:
			if not seen.has(int(b)):
				seen[int(b)] = int(seen[a]) + 1
				q.append(int(b))
	return false


## 작살 칸: 옆에 포경선에서 떼어 온 듯한 작살포 (돌 받침 · 나무 기둥 · 돌아가는 쇠 포신 · 장전된 작살 · 밧줄 타래)
var harpoon_guns := {}   ## 칸 → {"root", "yaw", "barrel", "loaded", "muzzle"} (움직이는 부분은 합치지 않게 붙잡아 둠)


func _harpoon_gun(i: int) -> void:
	var sp: Dictionary = spaces[i]
	var base: Vector3 = sp["base"]
	var side := Basis(Vector3.UP, _path_yaw(i)).x
	var at := base + side * 2.4
	for sgn in [1.0, -1.0, 1.25, -1.25]:
		var c: Vector3 = base + side * (2.4 * sgn)
		if _stall_ok(c, i):
			at = c
			break
	at.y = base.y
	build_harpoon_gun(i, at)


## 작살포 세우기 (at = 받침 자리 · 처음엔 칸 쪽을 겨눔). 배 위 작살 칸도 이걸 씀
func build_harpoon_gun(i: int, at: Vector3, parent: Node = null) -> void:
	var base: Vector3 = spaces[i]["base"]
	var root := Node3D.new()
	root.position = at
	(parent if parent else self).add_child(root)
	var stone := _mat(Color(0.5, 0.49, 0.46), 0.92)
	var wood := _smat(Color(0.4, 0.28, 0.18), "wood", 0.0, 0.2)
	var iron := _mat(Color(0.2, 0.21, 0.23), 0.42, 0.85)
	var brass := _mat(Color(0.72, 0.55, 0.28), 0.35, 0.9)
	var rope := _mat(Color(0.7, 0.6, 0.42), 0.95)
	# 받침돌 + 나무 기둥 + 쇠띠
	_mi(_cyl(0.5, 0.62, 0.45, 9), stone, Vector3(0, 0.05, 0), Basis(), root)
	_mi(_cyl(0.15, 0.18, 1.15, 10), wood, Vector3(0, 0.82, 0), Basis(), root)
	for y in [0.55, 1.2]:
		_mi(_cyl(0.19, 0.19, 0.06, 12), iron, Vector3(0, y, 0), Basis(), root)
	# 밧줄 타래 (받침돌 위에 겹겹이)
	for k in 3:
		var tor := TorusMesh.new()
		tor.inner_radius = 0.24 + k * 0.01
		tor.outer_radius = 0.33 + k * 0.01
		tor.rings = 20
		tor.ring_segments = 8
		_mi(tor, rope, Vector3(0.05, 0.31 + k * 0.07, 0.02), Basis(Vector3.UP, k * 0.7), root)
	# 돌아가는 부분: 처음엔 칸 쪽을 겨눔
	var yaw := Node3D.new()
	yaw.position = Vector3(0, 1.45, 0)
	var world_at := at + ((parent as Node3D).position if parent is Node3D else Vector3.ZERO)
	var to_tile := base - world_at
	yaw.rotation.y = atan2(to_tile.x, to_tile.z)
	root.add_child(yaw)
	_mi(_box(Vector3(0.42, 0.1, 0.34)), iron, Vector3(0, 0.0, 0), Basis(), yaw)
	for x in [-0.17, 0.17]:
		_mi(_box(Vector3(0.05, 0.26, 0.16)), iron, Vector3(x, 0.14, 0), Basis(), yaw)
	var barrel := Node3D.new()
	barrel.position = Vector3(0, 0.22, 0)
	yaw.add_child(barrel)
	var along := Basis(Vector3(1, 0, 0), PI / 2)      # 원기둥(위아래) → 앞뒤(+Z)
	_mi(_cyl(0.085, 0.12, 1.25, 14), iron, Vector3(0, 0, 0.18), along, barrel)
	_mi(_cyl(0.11, 0.11, 0.07, 14), brass, Vector3(0, 0, 0.8), along, barrel)
	_mi(_cyl(0.13, 0.13, 0.1, 14), iron, Vector3(0, 0, -0.42), along, barrel)
	# 손잡이 (뒤로 뻗은 쇠막대 두 개)
	for x in [-0.12, 0.12]:
		_mi(_cyl(0.025, 0.025, 0.55, 6), iron, Vector3(x, -0.04, -0.68), along * Basis(Vector3(1, 0, 0), 0.25), barrel)
	# 장전된 작살: 포구 밖으로 촉이 나와 있음
	var loaded := harpoon_mesh(0.7)
	loaded.position = Vector3(0, 0, 0.95)
	barrel.add_child(loaded)
	var muzzle := Node3D.new()
	muzzle.position = Vector3(0, 0, 0.9)
	barrel.add_child(muzzle)
	harpoon_guns[i] = {"root": root, "yaw": yaw, "barrel": barrel, "loaded": loaded, "muzzle": muzzle}


## 작살 한 자루 (앞 = +Z): 나무 자루 · 쇠 촉 · 뒤로 젖혀진 미늘. length = 촉에서 끝까지 길이 (m)
func harpoon_mesh(length: float = 1.6) -> Node3D:
	var h := Node3D.new()
	var along := Basis(Vector3(1, 0, 0), PI / 2)
	var wood := _mat(Color(0.5, 0.36, 0.22), 0.7)
	var steel := _mat(Color(0.66, 0.68, 0.7), 0.3, 0.9)
	var shaft := length * 0.78
	_mi(_cyl(0.04, 0.045, shaft, 8), wood, Vector3(0, 0, -shaft * 0.5), along, h)
	_mi(_cyl(0.045, 0.045, 0.08, 10), steel, Vector3(0, 0, 0.0), along, h)
	_mi(_cyl(0.0, 0.085, length * 0.2, 10), steel, Vector3(0, 0, length * 0.1 + 0.04), along, h)
	# 미늘: 촉 뒤에서 바깥쪽 · 뒤로 젖혀짐 (원뿔 끝이 뒤를 봄)
	for sgn in [-1.0, 1.0]:
		_mi(_cyl(0.0, 0.026, 0.2, 6), steel, Vector3(sgn * 0.06, 0, 0.0),
			Basis(Vector3.UP, -sgn * 0.45) * Basis(Vector3(1, 0, 0), -PI / 2), h)
	_mi(_cyl(0.05, 0.05, 0.04, 10), steel, Vector3(0, 0, -shaft), along, h)
	return h


## 작살포가 target 을 겨눔 → 포구 위치(월드)를 돌려줌
func harpoon_aim(tile: int, target: Vector3) -> Vector3:
	var g: Dictionary = harpoon_guns[tile]
	var yaw: Node3D = g["yaw"]
	var root: Node3D = g["root"]
	var d := target - yaw.global_position
	var want := atan2(d.x, d.z) - root.rotation.y
	var goal := yaw.rotation.y + angle_difference(yaw.rotation.y, want)
	var flat := Vector2(d.x, d.z).length()
	var pitch := -atan2(d.y, flat) - clampf(flat * 0.004, 0.0, 0.12)
	Audio.play("creak")
	var t := create_tween().set_parallel(true)
	t.tween_property(yaw, "rotation:y", goal, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(g["barrel"], "rotation:x", pitch, 0.7).set_trans(Tween.TRANS_CUBIC)
	await t.finished
	return (g["muzzle"] as Node3D).global_position


## 쏨: 장전된 작살이 사라지고(날아가는 건 따로) 포신이 뒤로 튐 + 연기
func harpoon_fired(tile: int) -> void:
	var g: Dictionary = harpoon_guns[tile]
	(g["loaded"] as Node3D).visible = false
	var b: Node3D = g["barrel"]
	var rt := create_tween()
	rt.tween_property(b, "position:z", -0.28, 0.05)
	rt.tween_property(b, "position:z", 0.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	bubbles_at((g["muzzle"] as Node3D).global_position, 14, 0.5, true)


func harpoon_reload(tile: int) -> void:
	var l: Node3D = harpoon_guns[tile]["loaded"]
	l.visible = true
	l.scale = Vector3.ONE * 0.01
	create_tween().tween_property(l, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 전기뱀장어 칸: 옆의 바위굴에서 뱀장어가 몸을 내밀고 칸 쪽을 노려봄 (평소엔 천천히 꿈틀)
var eel_dens := {}   ## 칸 → {"root", "body", "head", "mat"}


func _eel_den(i: int) -> void:
	var sp: Dictionary = spaces[i]
	var base: Vector3 = sp["base"]
	var side := Basis(Vector3.UP, _path_yaw(i)).x
	var at := base + side * 2.5
	for sgn in [1.0, -1.0, 1.3, -1.3]:
		var c: Vector3 = base + side * (2.5 * sgn)
		if _stall_ok(c, i):
			at = c
			break
	at.y = base.y
	var root := Node3D.new()
	root.position = at
	var to_tile := base - at
	root.rotation.y = atan2(to_tile.x, to_tile.z)     # +Z 가 칸 쪽
	add_child(root)
	# 굴: 울퉁불퉁한 바위 무더기 + 칸 쪽으로 뚫린 검은 구멍
	var rock := _smat(Color(0.5, 0.49, 0.45), "stone", 0.0, 0.7)
	for r in [[Vector3(0, 0.25, -0.15), Vector3(1.0, 0.75, 0.9)], [Vector3(-0.5, 0.15, -0.35), Vector3(0.6, 0.5, 0.6)],
			[Vector3(0.48, 0.12, -0.3), Vector3(0.55, 0.42, 0.55)]]:
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 12
		sm.rings = 6
		_mi(sm, rock, r[0], Basis.from_scale(r[1]), root)
	var hole := _cyl(0.24, 0.24, 0.1, 16)
	_mi(hole, _mat(Color(0.02, 0.02, 0.03), 1.0), Vector3(0, 0.32, 0.27), Basis(Vector3(1, 0, 0), PI / 2 - 0.35), root)
	# 뱀장어: 굴에서 S 자로 휘어져 나온 매끈한 몸 (한 덩어리 관), 등은 짙은 올리브 · 배는 누런빛,
	#   등줄기를 따라 낮은 지느러미, 옆구리에 푸르게 빛나는 발전 기관 점들, 넓적한 머리 · 벌린 입 · 노란 눈
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.roughness = 0.32
	skin.metallic_specular = 0.7
	skin.rim_enabled = true
	skin.rim = 0.35
	skin.rim_tint = 0.6
	var mat := StandardMaterial3D.new()       # 발전 기관 점 (공격할 때 확 밝아짐)
	mat.albedo_color = Color(0.5, 0.85, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.45, 0.85, 1.0)
	mat.emission_energy_multiplier = 0.6
	var belly := StandardMaterial3D.new()
	belly.albedo_color = Color(0.55, 0.36, 0.2)
	belly.roughness = 0.5
	var body := Node3D.new()
	body.position = Vector3(0, 0.32, 0.25)
	root.add_child(body)
	# 몸의 길 (굴 → 위로 솟았다가 칸 쪽으로 고개를 숙임)
	var pts: Array[Vector3] = []
	var rad: Array[float] = []
	var N := 40
	for k in N:
		var t := float(k) / (N - 1)
		pts.append(Vector3(0.2 * sin(t * 5.2) * (1.0 - t * 0.5), 0.9 * sin(t * 1.75) + 0.02, 1.1 * t))
		# 굵기: 몸통 → 목은 가늘게 → 머리는 조금 넓게 → 주둥이 끝은 뭉툭
		var r := lerpf(0.16, 0.115, smoothstep(0.0, 0.78, t))
		if t > 0.8:
			var h := (t - 0.8) / 0.2
			r = lerpf(0.115, 0.135, smoothstep(0.0, 0.45, h)) * (1.0 - smoothstep(0.55, 1.0, h) * 0.62)
		rad.append(r)
	_mi(_eel_tube(pts, rad, 14), skin, Vector3.ZERO, Basis(), body)
	# 등지느러미 (몸 중간부터 목까지 낮은 띠)
	var fin := StandardMaterial3D.new()
	fin.albedo_color = Color(0.2, 0.22, 0.14, 0.85)
	fin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fin.cull_mode = BaseMaterial3D.CULL_DISABLED
	fin.roughness = 0.6
	_mi(_eel_fin(pts, rad, 6, 32), fin, Vector3.ZERO, Basis(), body)
	# 옆구리 발전 기관 점 (양쪽 한 줄씩)
	for k in range(6, 32, 3):
		var fr := _eel_frame(pts, k)
		for sgn in [1.0, -1.0]:
			var dot_m := SphereMesh.new()
			dot_m.radius = 0.022
			dot_m.height = 0.044
			dot_m.radial_segments = 6
			dot_m.rings = 3
			_mi(dot_m, mat, pts[k] + (fr[1] as Vector3) * sgn * rad[k] * 0.93 - (fr[2] as Vector3) * rad[k] * 0.15, Basis(), body)
	# 머리: 몸 끝에 붙은 아래턱(살짝 벌어짐) · 이빨 · 눈
	var hk := N - 4
	var hf := _eel_frame(pts, hk)
	var head := Node3D.new()
	head.position = pts[hk]
	head.basis = Basis(hf[1] as Vector3, hf[2] as Vector3, hf[0] as Vector3)    # x = 옆, y = 위, z = 앞
	body.add_child(head)
	var jaw := MeshInstance3D.new()
	var jm := SphereMesh.new()
	jm.radius = 0.5
	jm.height = 1.0
	jaw.mesh = jm
	jaw.material_override = belly
	jaw.scale = Vector3(0.2, 0.055, 0.24)
	jaw.position = Vector3(0, -0.075, 0.06)
	jaw.rotation.x = 0.32
	head.add_child(jaw)
	var tooth := _mat(Color(0.92, 0.9, 0.82), 0.4)
	for k in 5:
		var x := (k - 2) * 0.03
		_mi(_cyl(0.0, 0.009, 0.035, 4), tooth, Vector3(x, -0.04, 0.12 - absf(x) * 0.5), Basis(), head)
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(0.95, 0.8, 0.2)
	eye.emission_enabled = true
	eye.emission = Color(1.0, 0.75, 0.15)
	eye.emission_energy_multiplier = 0.8
	var pupil := _mat(Color(0.02, 0.02, 0.02), 0.1)
	for sgn in [1.0, -1.0]:
		var em := SphereMesh.new()
		em.radius = 0.026
		em.height = 0.052
		_mi(em, eye, Vector3(sgn * 0.085, 0.045, 0.02), Basis(), head)
		_mi(_box(Vector3(0.004, 0.034, 0.012)), pupil, Vector3(sgn * 0.108, 0.045, 0.024), Basis(), head)
	# 평소: 천천히 고개를 흔듦
	var sway := create_tween().set_loops()
	sway.tween_property(body, "rotation:y", 0.18, 1.6 + i % 3 * 0.2).set_trans(Tween.TRANS_SINE)
	sway.tween_property(body, "rotation:y", -0.18, 1.6 + i % 3 * 0.2).set_trans(Tween.TRANS_SINE)
	eel_dens[i] = {"root": root, "body": body, "head": head, "mat": mat}


## 곡선 위 한 점의 방향들: [앞, 옆, 위]
func _eel_frame(pts: Array[Vector3], k: int) -> Array:
	var a := pts[maxi(k - 1, 0)]
	var b := pts[mini(k + 1, pts.size() - 1)]
	var fwd := (b - a).normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	if side.length() < 0.5:
		side = Vector3.RIGHT
	var up := side.cross(fwd).normalized()
	return [fwd, side, up]


## 뱀장어 몸: 곡선을 따라 굵기가 변하는 관 (등은 짙고 배는 누런 정점 색, 양 끝은 막음)
func _eel_tube(pts: Array[Vector3], rad: Array[float], sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var back := Color(0.16, 0.17, 0.1)
	var flank := Color(0.3, 0.29, 0.16)
	var bel := Color(0.62, 0.45, 0.22)
	var rings: Array = []
	for k in pts.size():
		var fr := _eel_frame(pts, k)
		var ring := []
		for j in sides + 1:
			var a := TAU * j / sides
			var nrm: Vector3 = (fr[1] as Vector3) * cos(a) + (fr[2] as Vector3) * sin(a)
			# 몸통은 옆으로 조금 납작 (뱀장어 단면)
			var off: Vector3 = (fr[1] as Vector3) * cos(a) * rad[k] * 0.82 + (fr[2] as Vector3) * sin(a) * rad[k]
			var upness := sin(a)
			var col := flank.lerp(back, clampf(upness, 0, 1)) if upness > 0 else flank.lerp(bel, clampf(-upness * 1.4, 0, 1))
			ring.append([pts[k] + off, nrm, col, Vector2(float(j) / sides, float(k) / (pts.size() - 1))])
		rings.append(ring)
	for k in pts.size() - 1:
		for j in sides:
			var q := [rings[k][j], rings[k + 1][j], rings[k + 1][j + 1], rings[k][j + 1]]
			for idx in [0, 1, 2, 0, 2, 3]:
				var v: Array = q[idx]
				st.set_normal(v[1])
				st.set_color(v[2])
				st.set_uv(v[3])
				st.add_vertex(v[0])
	st.generate_tangents()
	return st.commit()


## 등지느러미: 곡선 등줄기를 따라 세운 얇은 띠 (가운데가 가장 높음)
func _eel_fin(pts: Array[Vector3], rad: Array[float], k0: int, k1: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(k0, k1):
		var quad := []
		for kk in [k, k + 1]:
			var fr := _eel_frame(pts, kk)
			var t := float(kk - k0) / (k1 - k0)
			var h := 0.09 * sin(t * PI) + 0.015
			var basev: Vector3 = pts[kk] + (fr[2] as Vector3) * rad[kk] * 0.9
			quad.append([basev, basev + (fr[2] as Vector3) * h, fr[1]])
		var a: Array = quad[0]
		var b: Array = quad[1]
		for v in [a[0], b[0], b[1], a[0], b[1], a[1]]:
			st.set_normal(a[2])
			st.add_vertex(v)
	return st.commit()


## 곰덫 (쇠 받침 + 톱니 턱 두 개). jaws[0] · [1] 의 rotation:x 로 열고 닫음 (열림 0 · 닫힘 ±1.45)
func bear_trap() -> Dictionary:
	var root := Node3D.new()
	# 금속 성분이 크면 물속에선 새까맣게 보여서 낮춤. 이빨은 갈린 쇠처럼 밝게
	var iron := _mat(Color(0.4, 0.36, 0.32), 0.5, 0.35)
	var rust := _mat(Color(0.5, 0.27, 0.15), 0.85, 0.15)
	var tooth := _mat(Color(0.78, 0.75, 0.68), 0.35, 0.3)
	_mi(_cyl(0.16, 0.18, 0.05, 14), rust, Vector3(0, 0.03, 0), Basis(), root)
	for sx: float in [-1.0, 1.0]:      # 양옆 용수철 판
		_mi(_box(Vector3(0.34, 0.035, 0.1)), rust, Vector3(sx * 0.58, 0.03, 0), Basis(), root)
		_mi(_cyl(0.05, 0.05, 0.1, 10), iron, Vector3(sx * 0.46, 0.05, 0), Basis(), root)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.4
	ring.outer_radius = 0.46
	ring.rings = 28
	ring.ring_segments = 6
	_mi(ring, iron, Vector3(0, 0.03, 0), Basis(), root)
	var jaws := []
	for sgn in [1.0, -1.0]:
		var pv := Node3D.new()
		pv.position = Vector3(0, 0.05, 0)
		root.add_child(pv)
		for k in 11:
			var a := PI * (k + 0.5) / 11
			var p := Vector3(cos(a) * 0.43, 0, sgn * sin(a) * 0.43)
			_mi(_box(Vector3(0.135, 0.075, 0.05)), rust if k % 4 == 1 else iron, p, Basis(Vector3.UP, -sgn * a + PI / 2), pv)
			_mi(_cyl(0.0, 0.05, 0.17, 4), tooth, p + Vector3(0, 0.11, 0) - p.normalized() * 0.02, Basis(Vector3.UP, -sgn * a), pv)
		jaws.append(pv)
	return {"root": root, "jaws": jaws}


## 흡혈 해파리 (반투명 분홍 갓 + 늘어진 촉수, 스스로 빛남)
func jelly() -> Node3D:
	var root := Node3D.new()
	var bell := StandardMaterial3D.new()
	bell.albedo_color = Color(0.95, 0.45, 0.75, 0.55)
	bell.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bell.emission_enabled = true
	bell.emission = Color(1.0, 0.3, 0.6)
	bell.emission_energy_multiplier = 1.2
	bell.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sm := SphereMesh.new()
	sm.radius = 0.45
	sm.height = 0.5
	sm.is_hemisphere = true
	var b := MeshInstance3D.new()
	b.mesh = sm
	b.material_override = bell
	b.name = "Bell"
	root.add_child(b)
	var core := SphereMesh.new()
	core.radius = 0.16
	core.height = 0.3
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(1.0, 0.2, 0.35)
	cm.emission_enabled = true
	cm.emission = Color(1.0, 0.15, 0.3)
	cm.emission_energy_multiplier = 2.0
	_mi(core, cm, Vector3(0, 0.12, 0), Basis(), root)
	var tent := StandardMaterial3D.new()
	tent.albedo_color = Color(1.0, 0.6, 0.85, 0.7)
	tent.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tent.emission_enabled = true
	tent.emission = Color(1.0, 0.35, 0.7)
	for k in 8:
		var a := TAU * k / 8
		var pv := Node3D.new()
		pv.name = "T%d" % k
		pv.position = Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3)
		root.add_child(pv)
		var L := 0.9 + 0.25 * (k % 3)
		_mi(_cyl(0.012, 0.02, L, 5), tent, Vector3(0, -L * 0.5, 0), Basis(), pv)
	return root


## 포탈: 칸 위에 서 있는 빛나는 고리 (말이 그 사이를 지나감) + 반짝이 + 보라 불빛
func _portal_gate(i: int) -> void:
	var sp: Dictionary = spaces[i]
	var top: Vector3 = sp["pos"]
	var yaw := _path_yaw(i)
	var ring_mat := _unshaded(Color(0.72, 0.48, 1.0), 2.2)
	var t := TorusMesh.new()
	t.inner_radius = 1.04
	t.outer_radius = 1.26
	t.rings = 40
	t.ring_segments = 12
	var pivot := Node3D.new()
	pivot.position = top + Vector3(0, 1.3, 0)
	pivot.basis = Basis(Vector3.UP, yaw) * Basis(Vector3(1, 0, 0), PI / 2)
	add_child(pivot)
	var ring := MeshInstance3D.new()
	ring.mesh = t
	ring.material_override = ring_mat
	pivot.add_child(ring)
	# 고리 바깥 돌테
	var t2 := TorusMesh.new()
	t2.inner_radius = 1.24
	t2.outer_radius = 1.4
	t2.rings = 40
	t2.ring_segments = 8
	var frame := MeshInstance3D.new()
	frame.mesh = t2
	frame.material_override = _mat(Color(0.36, 0.3, 0.46), 0.6, 0.2)
	pivot.add_child(frame)
	# 받침돌 두 개
	var side := Basis(Vector3.UP, yaw).x
	for sgn in [-1.0, 1.0]:
		_mi(_rbox(Vector3(0.42, 0.34, 0.5), 0.09), _mat(Color(0.4, 0.34, 0.5), 0.45, 0.3), top + side * (1.18 * sgn) + Vector3(0, 0.12, 0), Basis(Vector3.UP, yaw))
	# 고리 둘레 반짝이
	var sparks := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _unshaded(Color(0.92, 0.8, 1.0), 3.0)
	sparks.mesh = sm
	sparks.amount = 36
	sparks.lifetime = 1.6
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sparks.emission_ring_axis = Vector3(0, 1, 0)   # 고리 축 (피벗 기준)
	sparks.emission_ring_radius = 1.15
	sparks.emission_ring_inner_radius = 0.9
	sparks.emission_ring_height = 0.1
	sparks.direction = Vector3(0, 0, 0)
	sparks.spread = 180.0
	sparks.gravity = Vector3.ZERO
	sparks.initial_velocity_min = 0.05
	sparks.initial_velocity_max = 0.3
	sparks.scale_amount_min = 0.4
	sparks.scale_amount_max = 1.2
	pivot.add_child(sparks)
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 0.45, 1.0)
	light.light_energy = 1.6
	light.omni_range = 5.5
	light.position = top + Vector3(0, 1.0, 0)
	add_child(light)
	_portal_fx.append({"node": pivot, "mat": ring_mat, "light": light, "phase": float(i)})
	_block(Vector2(top.x, top.z), 2.0)


## 상점: 칸 옆에 줄무늬 차양을 친 작은 노점
func _shop_stall(i: int) -> void:
	var sp: Dictionary = spaces[i]
	var base: Vector3 = sp["base"]
	var yaw := _path_yaw(i)
	var side := Basis(Vector3.UP, yaw).x
	var at := Vector3.ZERO
	var dir := 0.0
	for sgn in [1.0, -1.0]:
		var c: Vector3 = base + side * (2.9 * sgn)
		if _stall_ok(c, i):
			at = c
			dir = sgn
			break
	if dir == 0.0:
		at = base + side * 2.9
		dir = 1.0
	at.y = base.y
	# 노점 정면(+Z)이 칸을 보게
	var face := -side * dir
	var b := Basis(Vector3.UP, atan2(face.x, face.z))
	var root := Node3D.new()
	root.transform = Transform3D(b, at)
	add_child(root)
	var wood := _smat(Color(0.55, 0.36, 0.22), "wood", 0.0, 0.15)
	var light_wood := _smat(Color(0.78, 0.6, 0.4), "wood", 0.0, 0.1)
	var pink := _mat(Color(0.94, 0.43, 0.56), 0.55)
	var cream := _mat(Color(0.99, 0.95, 0.88), 0.55)
	if tidy:
		pink = _mat(Color(0.66, 0.26, 0.24), 0.8)      # 물에 바랜 빨간 천
		cream = _mat(Color(0.84, 0.78, 0.64), 0.8)
	# 받침 + 계산대
	_mi(_box(Vector3(2.3, 0.9, 1.7)), _mat(Color(0.6, 0.6, 0.56), 0.9), Vector3(0, -0.37, 0), Basis(), root)
	_mi(_box(Vector3(1.9, 0.9, 0.7)), wood, Vector3(0, 0.53, 0.35), Basis(), root)
	_mi(_box(Vector3(2.05, 0.08, 0.86)), light_wood, Vector3(0, 1.02, 0.35), Basis(), root)
	_mi(_box(Vector3(1.6, 0.12, 0.02)), pink, Vector3(0, 0.75, 0.71), Basis(), root)
	# 기둥
	for x in [-0.9, 0.9]:
		_mi(_cyl(0.06, 0.07, 2.5, 8), wood, Vector3(x, 1.3, -0.45), Basis(), root)
		_mi(_cyl(0.06, 0.07, 2.15, 8), wood, Vector3(x, 1.12, 0.66), Basis(), root)
	# 줄무늬 차양 (앞으로 기울어짐)
	var tilt := Basis(Vector3(1, 0, 0), 0.32)
	for k in 7:
		var x := -1.05 + 0.35 * k
		_mi(_box(Vector3(0.35, 0.05, 1.5)), pink if k % 2 == 0 else cream, Vector3(x + 0.175, 2.35, 0.12), tilt, root)
	# 차양 끝 물결 장식
	for k in 7:
		var x := -0.875 + 0.35 * k
		var sph := SphereMesh.new()
		sph.radius = 0.16
		sph.height = 0.2
		sph.radial_segments = 10
		sph.rings = 5
		_mi(sph, pink if k % 2 == 0 else cream, Vector3(x, 2.05, 0.86), Basis(), root)
	# 간판 (쇼핑백 그림)
	_mi(_box(Vector3(0.9, 0.9, 0.08)), pink, Vector3(0, 2.95, -0.2), Basis(), root)
	var q := QuadMesh.new()
	q.size = Vector2(0.72, 0.72)
	var icon_m := StandardMaterial3D.new()
	icon_m.albedo_texture = ICONS["shop"]
	icon_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	icon_m.alpha_scissor_threshold = 0.4
	icon_m.emission_enabled = true
	icon_m.emission = Color(0.4, 0.35, 0.35)
	_mi(q, icon_m, Vector3(0, 2.95, -0.155), Basis(), root)
	# 물건: 진주, 작은 보물상자, 병
	var pearl := SphereMesh.new()
	pearl.radius = 0.12
	pearl.height = 0.24
	for k in 3:
		_mi(pearl, _mat(Color(0.95, 0.93, 1.0).lerp(Color(1.0, 0.75, 0.85), k * 0.4), 0.15, 0.3), Vector3(-0.65 + k * 0.22, 1.18, 0.35), Basis(), root)
	_mi(_box(Vector3(0.42, 0.28, 0.3)), _mat(Color(0.6, 0.38, 0.18), 0.6), Vector3(0.25, 1.2, 0.3), Basis(), root)
	_mi(_box(Vector3(0.44, 0.06, 0.32)), _mat(Color(0.95, 0.75, 0.25), 0.3, 0.6), Vector3(0.25, 1.36, 0.3), Basis(), root)
	_mi(_cyl(0.08, 0.1, 0.36, 10), _mat(Color(0.35, 0.8, 0.7), 0.1), Vector3(0.7, 1.24, 0.38), Basis(), root)
	# 등불
	var lamp := SphereMesh.new()
	lamp.radius = 0.13
	lamp.height = 0.26
	_mi(lamp, _unshaded(Color(1.0, 0.8, 0.45), 2.5), Vector3(0.7, 1.95, 0.75), Basis(), root)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.5)
	l.light_energy = 1.0
	l.omni_range = 4.0
	l.position = Vector3(0.7, 1.9, 0.9)
	root.add_child(l)
	_block(Vector2(at.x, at.z), 1.8)


func _stall_ok(c: Vector3, own: int) -> bool:
	if spaces[own].get("ship", false):
		return ship.deck_free(c, own)
	if _in_chasm(c.x, c.z) or absf(c.x) > half_w - 1.5 or absf(c.z) > half_d - 1.5:
		return false
	if absf(natural_height(c.x, c.z) - (spaces[own]["base"] as Vector3).y) > 0.9:
		return false
	if _is_blocked(c.x, c.z, 1.2):
		return false
	for j in spaces.size():
		if j == own:
			continue
		var b: Vector3 = spaces[j]["base"]
		var r := PLAZA * 0.5 + 1.0 if spaces[j]["kind"] == "start" else 2.4
		if Vector2(c.x - b.x, c.z - b.z).length() < r:
			return false
	for i in spaces.size():
		for j in spaces[i]["links"]:
			var a: Vector3 = spaces[i]["base"]
			var b: Vector3 = spaces[j]["base"]
			var ab := Vector2(b.x - a.x, b.z - a.z)
			var ap := Vector2(c.x - a.x, c.z - a.z)
			var t := clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			if (ap - ab * t).length() < 1.7:
				return false
	return true


## 찬스: 칸 위에 떠서 빙글빙글 도는 ? 카드
## parent: 배 위 찬스 칸은 배 노드에 달아야 섬 ↔ 배 전환 때 같이 숨겨지고 보임
func _chance_card(i: int, parent: Node3D = null) -> void:
	var top: Vector3 = spaces[i]["pos"]
	var pivot := Node3D.new()
	(parent if parent else self).add_child(pivot)
	pivot.global_position = top + Vector3(0, 2.9, 0)
	var m := StandardMaterial3D.new()
	m.albedo_texture = CHANCE_CARD_TEX
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.emission_enabled = true
	m.emission_texture = CHANCE_CARD_TEX
	m.emission = Color.WHITE
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # 더하기(기본)면 하얀 빛이 카드 전체를 덮어 흰 종이처럼 보임
	m.emission_energy_multiplier = 0.45
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC   # 멀리서 금박 무늬가 자글자글 깨지지 않게
	m.roughness = 0.35
	for back in [false, true]:
		var q := QuadMesh.new()
		q.size = Vector2(0.8, 1.16)   # 카드 그림 비율 (800 × 1160)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.position = Vector3(0, 0, -0.012 if back else 0.012)
		mi.rotation.y = PI if back else 0.0
		pivot.add_child(mi)
	# 카드 아래 작은 빛
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.8, 0.35)
	glow.light_energy = 0.5
	glow.omni_range = 3.0
	pivot.add_child(glow)
	_spinners.append({"node": pivot, "base_y": pivot.position.y, "phase": float(i) * 0.7})
	if surface:      # 길 따라 도는 카메라 코앞에 오면 잠깐 숨김
		occluders.append([pivot, pivot.position])


## 칸에서 길이 나가는 방향 (yaw)
func _path_yaw(i: int) -> float:
	var sp: Dictionary = spaces[i]
	var links: Array = sp["links"]
	if links.size() >= 2:
		var a: Vector3 = spaces[links[0]]["base"]
		var b: Vector3 = spaces[links[1]]["base"]
		var d := b - a
		return atan2(d.x, d.z)
	return float(sp["yaw"])


func _process(delta: float) -> void:
	_time += delta
	for s in _spinners:
		var n: Node3D = s["node"]
		n.rotation.y += delta * 1.3
		n.position.y = float(s["base_y"]) + sin(_time * 2.0 + float(s["phase"])) * 0.15
	for sg: Array in _sky_gull_list:
		var a := _time * float(sg[3]) + float(sg[4])
		var gn: Node3D = sg[0]
		var gs := gn.scale
		gn.position = Vector3(cos(a) * float(sg[1]), float(sg[2]) + sin(_time * 0.5 + float(sg[4])) * 0.9, sin(a) * float(sg[1]) * 0.8)
		gn.rotation = Vector3(0, -a + (PI if float(sg[3]) > 0.0 else 0.0), 0.3 * signf(float(sg[3])))      # 도는 쪽으로 몸을 기울임
		gn.scale = gs
	for k in flag_nodes.size():
		var f: Node3D = flag_nodes[k]
		f.rotation.x = sin(_time * 1.7 + k) * 0.12
		f.rotation.y = sin(_time * 1.1 + k * 2.0) * 0.08
	for r in _rotors:
		(r[0] as Node3D).rotation.y += delta * float(r[1])
	for i in _dangers:
		var dd: Dictionary = _dangers[i]
		var dn: Dictionary = dd["tn"]
		if is_instance_valid(dn["root"]):
			_pose_tentacle(dn, dd["axis"], -0.15 + sin(_time * 1.3 + i) * 0.12, -0.35 + sin(_time * 2.1 + i) * 0.2, 0.35, _time)
	if kraken_root and kraken_root.visible:
		for c: Dictionary in kraken_coils:
			_pose_coil(c, _time)
		kraken_root.basis = Basis(Vector3.UP, sin(_time * 0.2) * 0.05) * Basis(Vector3.RIGHT, KRAKEN_TILT + sin(_time * 0.31) * 0.03).scaled(Vector3.ONE * kraken_scale)
	for k in kraken_arms.size():
		var arm: Node3D = kraken_arms[k][0]
		arm.rotation.z = sin(_time * 0.7 + k * 1.3) * 0.12
	for g in _glows:
		(g[0] as StandardMaterial3D).emission_energy_multiplier = float(g[1]) * (0.75 + 0.25 * sin(_time * 1.7 + float(g[2])))
	for j in _jellies:
		var jn: Node3D = j["node"]
		var ph: float = j["phase"]
		var pulse := 0.5 + 0.5 * sin(_time * 1.6 + ph)
		jn.position = (j["base"] as Vector3) + Vector3(sin(_time * 0.2 + ph) * 0.8, sin(_time * 0.8 + ph) * 0.6, cos(_time * 0.17 + ph) * 0.8)
		jn.scale = Vector3(1.0 + pulse * 0.12, 1.0 - pulse * 0.1, 1.0 + pulse * 0.12)
	for c in _critters:
		var cn: Node3D = c["node"]
		var ang: float = float(c["phase"]) + _time * float(c["speed"])
		var cen: Vector3 = c["center"]
		var rad: Vector2 = c["radius"]
		var pos := cen + Vector3(cos(ang) * rad.x, sin(_time * 0.3 + float(c["phase"])) * 0.8, sin(ang) * rad.y)
		var nxt := cen + Vector3(cos(ang + 0.05 * signf(float(c["speed"]))) * rad.x, 0, sin(ang + 0.05 * signf(float(c["speed"]))) * rad.y)
		cn.position = pos
		var fwd := Vector3(nxt.x - pos.x, 0, nxt.z - pos.z)
		if fwd.length() > 0.0001:
			cn.rotation.y = atan2(fwd.x, fwd.z)
		var flap := sin(_time * float(c["flap"]) + float(c["phase"]))
		for w in c["wings"]:
			var wn: Node3D = w[0]
			wn.rotation.z = float(w[1]) * (0.25 + flap * float(w[2]))
	for f in _portal_fx:
		var k := 0.5 + 0.5 * sin(_time * 3.0 + float(f["phase"]))
		(f["mat"] as StandardMaterial3D).emission_energy_multiplier = 1.6 + k * 1.6
		(f["light"] as OmniLight3D).light_energy = 1.2 + k * 0.9


# ── 판 바깥 바다 밑 (판이 허공에 떠 있지 않고 바다 속 세상 한가운데에 놓이게) ──
var _outer_noise: FastNoiseLite
const OUTER_EXT := 75.0


## 판 바깥 해저 높이 (테두리에서 멀어질수록 깊어짐)
func outer_height(x: float, z: float) -> float:
	if _outer_noise == null:
		_outer_noise = FastNoiseLite.new()
		_outer_noise.seed = 11
		_outer_noise.frequency = 0.035
	var out := maxf(absf(x) - (half_w + 1.4), absf(z) - (half_d + 1.4))
	var k := clampf(out / OUTER_EXT, 0.0, 1.0)
	return -0.4 - pow(k, 1.1) * 16.0 + _outer_noise.get_noise_2d(x, z) * (0.2 + k * 7.0)


func _outer_seabed() -> void:
	var inner_w := half_w + 1.4
	var inner_d := half_d + 1.4
	var hf := func(x: float, z: float) -> float:
		return outer_height(x, z)
	var m := ShaderMaterial.new()
	m.shader = FloorShader
	m.set_shader_parameter("board_rect", Vector4(-half_w, -half_d, half_w * 2.0, half_d * 2.0))
	var blank := Image.create(1, 1, false, Image.FORMAT_RG8)
	blank.fill(Color(0, 0, 0))
	m.set_shader_parameter("path_mask", ImageTexture.create_from_image(blank))
	_set_sand(m)
	_mi(_mesh_of(_prep.outer), m, Vector3.ZERO)
	# 멀리 보이는 큰 바위 언덕 · 다시마 숲 실루엣
	for k in 46:
		var a := _rng.randf() * TAU
		var dist := _rng.randf_range(8.0, 50.0)
		var x := cos(a) * (half_w + dist)
		var z := sin(a) * (half_d + dist)
		if absf(x) < inner_w + 2.0 and absf(z) < inner_d + 2.0:
			continue
		var y: float = hf.call(x, z)
		var r := _rng.randf_range(2.5, 6.5) * (1.0 + dist / 50.0)
		_rock(Vector3(x, y - r * 0.35, z), r)
		if _rng.randf() < 0.6:
			for q in _rng.randi_range(3, 7):
				var kx := x + _rng.randf_range(-r, r) * 1.3
				var kz := z + _rng.randf_range(-r, r) * 1.3
				_kelp(Vector3(kx, hf.call(kx, kz), kz), _rng.randf_range(6.0, 12.0))
		elif _rng.randf() < 0.5:
			var oc: Array = CORAL_TIDY if tidy else [Color(1.0, 0.45, 0.4), Color(0.8, 0.45, 1.0), Color(1.0, 0.75, 0.35)]
			_coral(Vector3(x, y + r * 0.45, z), oc[_rng.randi() % oc.size()], _rng.randf_range(1.2, 2.0))


# ── 바다 생물: 바다거북 · 쥐가오리 (판 위를 크게 돌며 헤엄) ─────
func _sea_life() -> void:
	var span := Vector2(half_w, half_d)
	if tidy:
		# 깔끔한 판: 판 위를 가로지르며 칸을 가리지 않게 판 바깥을 크게 돌며 헤엄침
		_turtle(Vector3(0, 14.0, 0), span * 1.4, 0.05, 0.0)
		_manta(Vector3(0, 18.0, 0), span * 1.55, -0.045, 2.5)
		return
	_turtle(Vector3(0, 13.0, 0), span * 0.7, 0.07, 0.0)
	if half_w > 30.0:
		_turtle(Vector3(-10, 16.0, 6), span * 0.45, -0.09, 2.0)
		_manta(Vector3(6, 19.0, -4), span * 0.85, 0.05, 4.0)
	else:
		_manta(Vector3(0, 15.0, 0), span * 0.9, -0.08, 1.0)


func _turtle(center: Vector3, radius: Vector2, speed: float, phase: float) -> void:
	var root := Node3D.new()
	add_child(root)
	var body := Node3D.new()
	body.scale = Vector3.ONE * 1.5
	root.add_child(body)
	var shell := SphereMesh.new()
	shell.radius = 0.9
	shell.height = 0.8
	var shell_m := _mat(Color(0.36, 0.42, 0.22), 0.55)
	var sm := _mi(shell, shell_m, Vector3(0, 0.1, 0), Basis(), body)
	sm.scale = Vector3(1.0, 0.75, 1.25)
	# 등껍질 무늬 (육각 판)
	var plate_m := _mat(Color(0.52, 0.5, 0.26), 0.5)
	for k in 7:
		var a := TAU * k / 6.0
		var pp := Vector3(0, 0.38, 0) if k == 6 else Vector3(sin(a) * 0.48, 0.26, cos(a) * 0.6)
		var pl := _mi(_cyl(0.24, 0.26, 0.06, 6), plate_m, pp, Basis(), body)
		pl.rotation = Vector3(-pp.z * 0.5, 0, pp.x * 0.5)
	var skin := _mat(Color(0.55, 0.62, 0.42), 0.7)
	var head := SphereMesh.new()
	head.radius = 0.28
	head.height = 0.5
	var hm := _mi(head, skin, Vector3(0, 0.08, 1.25), Basis(), body)
	hm.scale = Vector3(1.0, 0.85, 1.25)
	for sd: float in [-1.0, 1.0]:
		var eye := SphereMesh.new()
		eye.radius = 0.05
		eye.height = 0.1
		_mi(eye, _mat(Color(0.05, 0.05, 0.05), 0.2), Vector3(sd * 0.16, 0.16, 1.42), Basis(), body)
	var wings := []
	for fz: float in [0.45, -0.6]:
		for sd: float in [-1.0, 1.0]:
			var hinge := Node3D.new()
			hinge.position = Vector3(sd * 0.75, 0.05, fz)
			body.add_child(hinge)
			var fl := _mi(_rbox(Vector3(0.9 if fz > 0 else 0.5, 0.08, 0.38 if fz > 0 else 0.28), 0.04), skin, Vector3(sd * (0.45 if fz > 0 else 0.25), 0, 0), Basis(Vector3.UP, sd * (0.5 if fz > 0 else -0.4)), hinge)
			wings.append([hinge, sd, 0.6 if fz > 0 else 0.3])
	_critters.append({"node": root, "center": center, "radius": radius, "speed": speed, "phase": phase, "flap": 1.6, "wings": wings})


func _manta(center: Vector3, radius: Vector2, speed: float, phase: float) -> void:
	var root := Node3D.new()
	add_child(root)
	var body := Node3D.new()
	body.scale = Vector3.ONE * 1.6
	root.add_child(body)
	var top := _mat(Color(0.12, 0.16, 0.2), 0.5)
	var belly := _mat(Color(0.85, 0.88, 0.86), 0.6)
	var core := SphereMesh.new()
	core.radius = 0.6
	core.height = 0.4
	var cm := _mi(core, top, Vector3.ZERO, Basis(), body)
	cm.scale = Vector3(1.0, 1.0, 1.6)
	var wings := []
	for sd: float in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(sd * 0.45, 0, 0)
		body.add_child(hinge)
		# 삼각형 날개 (위 · 아래 색이 다름)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts := [Vector3(0, 0, 0.8), Vector3(sd * 2.6, 0, -0.2), Vector3(0, 0, -0.7)]
		for v in pts:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
		var wm := top.duplicate() as StandardMaterial3D
		wm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mi(st.commit(), wm, Vector3.ZERO, Basis(), hinge)
		_mi(st.commit(), belly, Vector3(0, -0.02, 0), Basis(), hinge)
		wings.append([hinge, sd, 0.45])
	# 꼬리 · 머리 지느러미
	_mi(_cyl(0.02, 0.06, 2.2, 6), top, Vector3(0, 0, -1.8), Basis(Vector3(1, 0, 0), PI / 2), body)
	for sd: float in [-1.0, 1.0]:
		_mi(_rbox(Vector3(0.12, 0.08, 0.5), 0.03), top, Vector3(sd * 0.3, 0, 1.0), Basis(Vector3.UP, sd * 0.3), body)
	_critters.append({"node": root, "center": center, "radius": radius, "speed": speed, "phase": phase, "flap": 1.1, "wings": wings})


# ── 다른 스크립트가 쓰는 것들 ─────────────────────────────────
## 트로피 칸이 될 수 있는 평범한 칸들 (갈림길·START·포탈·상점 제외)
func regular_tiles() -> Array:
	var out := []
	for i in spaces.size():
		if in_play(i) and String(spaces[i]["kind"]) in ["plain", "minigame", "chance"]:
			out.append(i)
	return out


## 칸 모양 바꾸기 (찬스 카드로 생기는 +5 / -5 동전 칸)
## 행운(금화) · 함정(녹슨 검은 동전) 칸: 칸 위에 큰 동전이 떠서 빙글빙글 → 멀리서도 어디인지 보임
func set_coin_badge(i: int, kind: String) -> void:
	clear_coin_badge(i)
	if kind != "coin_plus" and kind != "coin_minus":
		return
	var pivot := Node3D.new()
	# 칸 뒤쪽(북쪽) 위에 떠 있음 — 카메라(남쪽 위)에서 봐도 칸 숫자를 가리지 않게
	pivot.position = (spaces[i]["pos"] as Vector3) + Vector3(0, 1.7, -tile_size * 0.62)
	add_child(pivot)
	var c := ItemModels.coin(0.34, kind == "coin_minus")
	c.rotation.x = PI * 0.5
	pivot.add_child(c)
	var gl := OmniLight3D.new()
	gl.light_color = Color(1.0, 0.8, 0.35) if kind == "coin_plus" else Color(0.9, 0.25, 0.2)
	gl.light_energy = 0.8
	gl.omni_range = 2.2
	gl.shadow_enabled = false
	pivot.add_child(gl)
	pivot.scale = Vector3.ONE * 0.05
	create_tween().tween_property(pivot, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var sp := {"node": pivot, "base_y": pivot.position.y, "phase": float(i) * 0.37}
	_spinners.append(sp)
	coin_badges[i] = sp


func clear_coin_badge(i: int) -> void:
	if not coin_badges.has(i):
		return
	var sp: Dictionary = coin_badges[i]
	coin_badges.erase(i)
	_spinners.erase(sp)
	var n: Node3D = sp["node"]
	var t := create_tween()
	t.tween_property(n, "scale", Vector3.ONE * 0.05, 0.25)
	t.tween_callback(n.queue_free)


func set_tile_look(i: int, kind: String) -> void:
	set_coin_badge(i, kind)
	var sp: Dictionary = spaces[i]
	if not sp.has("top_mi"):
		return
	(sp["top_mi"] as MeshInstance3D).material_override = _tile_top_mat(kind, sp.get("ship", false))
	if sp.get("ship", false):
		(sp["body_mi"] as MeshInstance3D).material_override = _mat((TILE_COLORS[kind] as Color).darkened(0.2), 0.25)
	else:
		(sp["body_mi"] as MeshInstance3D).material_override = _smat(Color(0.6, 0.58, 0.53).lerp((TILE_COLORS[kind] as Color).darkened(0.15), 0.22), "stone", 0.0, 0.3)
	var body := sp["body_mi"] as Node3D
	var top := sp["top_mi"] as Node3D
	for n in [body, top]:
		var t := create_tween()
		t.tween_property(n, "scale", Vector3(1.15, 1.6, 1.15), 0.12)
		t.tween_property(n, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	bubbles_at(sp["pos"], 14, 0.6, true)


func spaces_of_kind(kind: String) -> Array:
	var out := []
	for i in spaces.size():
		if spaces[i]["kind"] == kind and in_play(i):
			out.append(i)
	return out


## 포탈 칸이면 짝 포탈 번호, 아니면 -1
func portal_partner(i: int) -> int:
	return int(spaces[i].get("partner", -1))


## p 에서 가장 가까운 그 종류 칸 번호
func nearest_of_kind(kind: String, p: Vector3) -> int:
	var best := -1
	var bd := INF
	for i in spaces_of_kind(kind):
		var d := (spaces[i]["pos"] as Vector3).distance_to(p)
		if d < bd:
			bd = d
			best = i
	return best


## 포탈 이동할 때 반짝 터지는 효과
## 바닷물 소용돌이 포탈 (발밑에 열림). 돌려받은 노드는 close_whirlpool 로 닫음
func open_whirlpool(at: Vector3, radius := 1.3, tint: Array = []) -> Node3D:
	var root := Node3D.new()
	root.position = at + Vector3(0, 0.04, 0)
	add_child(root)
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	pm.subdivide_width = 24
	pm.subdivide_depth = 24
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/whirlpool.gdshader")
	m.set_shader_parameter("open", 0.0)
	m.set_shader_parameter("depth", 0.0)      # 판 그대로 (칸 · 다리 안으로 파고들면 가려짐). 깊이는 색으로
	if tint.size() == 3:      # 석상 포탈: [깊은 색, 소용돌이 색, 빛 줄기 색]
		m.set_shader_parameter("deep", tint[0])
		m.set_shader_parameter("water", tint[1])
		m.set_shader_parameter("foam", tint[2])
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	root.set_meta("mat", m)
	# 물보라: 가장자리에서 튀어 오르는 물방울
	var c := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _mat(Color(0.82, 0.92, 0.94), 0.1)
	c.mesh = sm
	c.amount = 40
	c.lifetime = 0.9
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	c.emission_ring_axis = Vector3.UP
	c.emission_ring_radius = radius * 0.85
	c.emission_ring_inner_radius = radius * 0.6
	c.emission_ring_height = 0.05
	c.direction = Vector3.UP
	c.spread = 25.0
	c.gravity = Vector3(0, -6.0, 0)
	c.initial_velocity_min = 1.5
	c.initial_velocity_max = 3.0
	c.tangential_accel_min = 4.0
	c.tangential_accel_max = 6.0
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.3
	root.add_child(c)
	c.emitting = true
	root.set_meta("spray", c)
	var lt := OmniLight3D.new()
	lt.light_color = Color(0.5, 0.85, 0.9)
	lt.light_energy = 0.0
	lt.omni_range = radius * 3.0
	lt.position = Vector3(0, 0.4, 0)
	root.add_child(lt)
	var t := create_tween().set_parallel(true)
	t.tween_method(func(v: float) -> void: m.set_shader_parameter("open", v), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(lt, "light_energy", 1.2, 0.5)
	return root


func close_whirlpool(root: Node3D) -> void:
	if not is_instance_valid(root):
		return
	var m: ShaderMaterial = root.get_meta("mat")
	(root.get_meta("spray") as CPUParticles3D).emitting = false
	var t := create_tween()
	t.tween_method(func(v: float) -> void: m.set_shader_parameter("open", v), 1.0, 0.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(root.queue_free)


## 물에 빠질 때 물보라: 위로 튀는 물방울 + 퍼지는 흰 거품 고리
func water_splash(at: Vector3) -> void:
	var c := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.03
	sm.height = 0.06
	sm.radial_segments = 6
	sm.rings = 3
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.9, 0.96, 0.98, 0.75)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.roughness = 0.1
	sm.material = dm
	c.mesh = sm
	c.amount = 140
	c.lifetime = 1.1
	c.one_shot = true
	c.explosiveness = 0.9
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 0.35
	c.direction = Vector3.UP
	c.spread = 35.0
	c.gravity = Vector3(0, -9.0, 0)
	c.initial_velocity_min = 3.0
	c.initial_velocity_max = 6.5
	c.scale_amount_min = 0.4
	c.scale_amount_max = 1.2
	c.position = at
	add_child(c)
	c.emitting = true
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.3
	tm.outer_radius = 0.45
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.9, 0.96, 0.97, 0.85)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rm
	ring.position = at + Vector3(0, 0.02, 0)
	ring.scale = Vector3(1, 0.15, 1)
	add_child(ring)
	var t := create_tween().set_parallel(true)
	t.tween_property(ring, "scale", Vector3(3.2, 0.1, 3.2), 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(rm, "albedo_color:a", 0.0, 1.2)
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		c.queue_free()
		ring.queue_free())


func portal_burst(p: Vector3) -> void:
	var c := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _unshaded(Color(0.9, 0.75, 1.0), 3.0)
	c.mesh = sm
	c.amount = 60
	c.lifetime = 1.2
	c.one_shot = true
	c.explosiveness = 0.95
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 0.6
	c.direction = Vector3.UP
	c.spread = 70.0
	c.gravity = Vector3(0, -1.0, 0)
	c.initial_velocity_min = 2.0
	c.initial_velocity_max = 4.5
	c.scale_amount_min = 0.6
	c.scale_amount_max = 1.6
	c.position = p + Vector3(0, 1.0, 0)
	add_child(c)
	c.emitting = true
	get_tree().create_timer(2.0).timeout.connect(c.queue_free)


## START 광장 위 말 세울 자리
func start_spots(n: int) -> Array:
	var top: Vector3 = spaces[start_index]["pos"]
	var offs := [Vector3(-1.1, 0, -0.9), Vector3(1.1, 0, -0.9), Vector3(-1.1, 0, 1.1), Vector3(1.1, 0, 1.1)]
	if n == 1:
		return [top]
	var out := []
	for i in n:
		out.append(top + offs[i % 4])
	return out


# ── 크라켄의 배 ──────────────────────────────────────────────
## 지금 노는 곳의 칸인지 (섬 칸 / 배 칸)
func in_play(i: int) -> bool:
	return bool(spaces[i].get("ship", false)) == on_ship


func _build_ship() -> void:
	ship = SkyShip.new()
	ship.w = self
	add_child(ship)
	ship.build()
	ship.strip_caustics(ship)


## 섬 ↔ 배 바꾸기 (화면이 까맣게 가려진 사이에 부름)
func enter_ship() -> void:
	if ship == null or on_ship:
		return
	on_ship = true
	_island_view = {"overview": overview, "overview_zoom": overview_zoom, "zoom_max": zoom_max, "half_w": half_w, "half_d": half_d, "center": view_center}
	# 섬 쪽 것은 전부 숨김 (구름 틈으로 멀리 비치지 않게)
	_island_nodes.clear()
	for c in get_children():
		if c is Node3D and c != ship and not ship.lights.has(c) and (c as Node3D).visible:
			_island_nodes.append(c)
			(c as Node3D).visible = false
	ship.visible = true
	for l in ship.lights:
		(l as Node3D).visible = true
	_we.environment = ship.env
	# 2026-12-09: 배 전체 + 밑에 늘어진 촉수까지 보이던 먼 시점 대신, 갑판 칸 배치가 화면을 채우는 가까운 시점
	overview = ship.AT + Vector3(1.5, 0, -4.0)
	overview_zoom = 6.4
	zoom_max = 8.4
	half_w = 74.0
	half_d = 24.0
	view_center = ship.AT


func leave_ship() -> void:
	if not on_ship:
		return
	on_ship = false
	for n in _island_nodes:
		if is_instance_valid(n):
			(n as Node3D).visible = true
	_island_nodes.clear()
	ship.visible = false
	for l in ship.lights:
		(l as Node3D).visible = false
	_we.environment = world_env
	overview = _island_view["overview"]
	overview_zoom = _island_view["overview_zoom"]
	zoom_max = _island_view["zoom_max"]
	half_w = _island_view["half_w"]
	half_d = _island_view["half_d"]
	view_center = _island_view["center"]


## 배로 떨어지는 포탈 (칸 위 바닥 / 배 위 하늘에서 아래를 향함). open 0→1 로 열림
const DropPortalShader := preload("res://shaders/drop_portal.gdshader")
func drop_portal(p: Vector3, facing_down: bool = false) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = Vector2(3.8, 3.8)
	var m := ShaderMaterial.new()
	m.shader = DropPortalShader
	m.set_shader_parameter("open", 0.0)
	var mi := _mi(q, m, p, Basis(Vector3(1, 0, 0), PI) if facing_down else Basis())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.25, 0.25)
	l.light_energy = 0.0
	l.omni_range = 5.0
	l.position = Vector3(0, 0.6, 0) if not facing_down else Vector3(0, 0.6, 0)
	mi.add_child(l)
	var t := create_tween().set_parallel(true)
	t.tween_method(func(v: float) -> void: m.set_shader_parameter("open", v), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "light_energy", 2.2, 0.6)
	return mi


func close_portal(mi: MeshInstance3D) -> void:
	if not is_instance_valid(mi):
		return
	var m := mi.material_override as ShaderMaterial
	var t := create_tween()
	t.tween_method(func(v: float) -> void: m.set_shader_parameter("open", v), 1.0, 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(mi.queue_free)


# ── 물 위 섬 (해적 섬) ────────────────────────────────────────
func _environment_surface() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.2, 0.42, 0.74)
	sm.sky_horizon_color = Color(0.68, 0.79, 0.88)
	sm.sky_curve = 0.15
	sm.ground_bottom_color = Color(0.02, 0.1, 0.16)
	sm.ground_horizon_color = Color(0.68, 0.79, 0.88)      # 하늘 지평선 색과 같게 → 수평선에 가로줄이 안 보임
	sm.ground_curve = 0.35      # 수평선 바로 아래가 검은 띠로 보이지 않게 천천히 어두워짐
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.ambient_light_color = Color(0.72, 0.68, 0.6)      # 하늘빛만 쓰면 그늘이 새파래져서 모래 · 풀에 반사된 따뜻한 빛을 섞음
	env.ambient_light_sky_contribution = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.74, 0.84)
	env.fog_density = float(cfg.get("fog", 0.004))
	env.fog_sky_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.05
	we.environment = env
	add_child(we)
	_we = we
	world_env = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.1
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.25
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)


## 섬 둘레 바다: 섬 바깥 바닥(물속으로 깊어짐) + 넓은 바다 수면 + 먼 섬들
func _outer_sea() -> void:
	var m := ShaderMaterial.new()
	m.shader = IslandShader
	m.set_shader_parameter("board_rect", Vector4(-half_w, -half_d, half_w * 2.0, half_d * 2.0))
	var blank := Image.create(1, 1, false, Image.FORMAT_RG8)
	blank.fill(Color(0, 0, 0))
	m.set_shader_parameter("path_mask", ImageTexture.create_from_image(blank))
	m.set_shader_parameter("water_y", WATER_Y)
	_set_sand(m)
	_mi(_mesh_of(_prep.outer), m, Vector3.ZERO)
	# 바다 수면
	var pm := PlaneMesh.new()
	pm.size = Vector2(420, 420)
	pm.subdivide_width = 200
	pm.subdivide_depth = 200
	var om := ShaderMaterial.new()
	om.shader = OceanShader
	om.render_priority = -1
	om.set_shader_parameter("calm_radius", maxf(island.x, island.y) + 4.0)
	om.set_shader_parameter("normal_a", load("res://textures/ocean/water_normal_a.png"))
	om.set_shader_parameter("normal_b", load("res://textures/ocean/water_normal_b.png"))
	om.set_shader_parameter("foam_tex", load("res://textures/ocean/foam.png"))
	om.set_shader_parameter("deep", Color(0.0, 0.075, 0.13))
	om.set_shader_parameter("shallow", Color(0.03, 0.3, 0.32))
	om.set_shader_parameter("sss_col", Color(0.04, 0.48, 0.44))
	om.set_shader_parameter("amp", 0.3)
	var sea := _mi(pm, om, Vector3(0, WATER_Y, 0))
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.set_meta("no_batch", true)
	# 먼 섬 몇 개 (바위 + 야자수)
	var rr := RandomNumberGenerator.new()
	rr.seed = 23
	for k in 4:
		var a: float = [2.4, 0.9, 4.1, 5.4][k]
		var dist: float = [95.0, 120.0, 140.0, 110.0][k]
		var c := Vector3(cos(a) * dist, WATER_Y, sin(a) * dist)
		var r := rr.randf_range(6.0, 11.0)
		var hill := SphereMesh.new()
		hill.radius = r
		hill.height = r * 0.9
		var hm := _mi(hill, _rock_mat(1), c + Vector3(0, -r * 0.18, 0))
		hm.scale = Vector3(1.0, 0.7, rr.randf_range(0.7, 1.0))
		var sand := _mat(Color(0.82, 0.74, 0.58), 0.95)
		var beach := CylinderMesh.new()
		beach.top_radius = r * 1.05
		beach.bottom_radius = r * 1.25
		beach.height = 0.6
		_mi(beach, sand, c + Vector3(0, 0.05, 0))
		for q in rr.randi_range(2, 4):
			var pa := rr.randf() * TAU
			var pp := c + Vector3(cos(pa) * r * 0.5, r * 0.25, sin(pa) * r * 0.5)
			occluders.append([PalmKit.palm(self, pp, rr.randf_range(4.5, 6.5), Vector3(cos(pa), 0, sin(pa)), rr), pp])


## 야자수 숲 (cfg palms: [가운데, 퍼짐, 그루 수]) — 길 · 칸 · 볼거리를 피해서
func _palms() -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 41
	for z in cfg.get("palms", []):
		var c: Vector2 = z[0]
		for k in int(z[2]):
			for t in 24:
				var x: float = c.x + rr.randfn(0.0, z[1])
				var zz: float = c.y + rr.randfn(0.0, z[1])
				if coast_dist(x, zz) > -1.0 or not _free_spot(x, zz, 1.4) or _path_dist(x, zz) < float(cfg.get("palm_clear", 3.2)):
					continue   # 길 · 칸 가까이엔 안 심음 (잎이 카메라를 가리지 않게)
				var base := Vector3(x, ground_height(x, zz) - 0.05, zz)
				var lean := Vector3(x, 0, zz).normalized() if Vector2(x, zz).length() > 1.0 else Vector3(1, 0, 0)
				lean = (lean + Vector3(rr.randf_range(-0.4, 0.4), 0, rr.randf_range(-0.4, 0.4))).normalized()
				occluders.append([PalmKit.palm(self, base, rr.randf_range(4.2, 6.4), lean, rr), base + lean * 1.2])
				_block(Vector2(x, zz), 1.2)
				if rr.randf() < 0.5:
					var bx := x + rr.randf_range(-1.2, 1.2)
					var bz := zz + rr.randf_range(-1.2, 1.2)
					if _free_spot(bx, bz, 0.8):
						occluders.append([PalmKit.bush(self, Vector3(bx, ground_height(bx, bz), bz), rr), Vector3(bx, ground_height(bx, bz), bz)])
				break
	_bushes(int(cfg.get("bushes", 0)), rr)
	if surface and int(cfg.get("bushes", 0)) > 0:
		_beach_grass()
		_sky_gulls()


## 풀밭에 진짜 풀잎을 심음 (심을 자리는 BoardPrep 이 미리 골라 둠)
func _beach_grass() -> void:
	var rr := RandomNumberGenerator.new()      # 게임 진행 난수와 따로
	rr.seed = 77
	var meshes := [_grass_tuft(rr, 0.3), _grass_tuft(rr, 0.22)]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/beach_grass.gdshader")
	for key: Vector3i in _prep.grass:
		var buf: PackedFloat32Array = _prep.grass[key][1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[key.z]
		mm.instance_count = buf.size() / 12
		mm.buffer = buf
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = m
		mmi.position = _prep.grass[key][0]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = [26.0, 38.0, 52.0][Settings.gfx_quality]
		add_child(mmi)


## 풀 한 포기: 가는 잎 7장 (잎마다 삼각형 3개)
func _grass_tuft(rr: RandomNumberGenerator, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 7:
		var yaw := rr.randf() * TAU
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		var side := Vector3(cos(yaw), 0, -sin(yaw)) * rr.randf_range(0.011, 0.018)
		var base := Vector3(rr.randf_range(-0.16, 0.16), 0, rr.randf_range(-0.16, 0.16))
		var hh := h * rr.randf_range(0.6, 1.25)
		var lean := hh * rr.randf_range(0.2, 0.7)
		var mid := base + Vector3(0, hh * 0.62, 0) + fwd * lean * 0.35
		var tip := base + Vector3(0, hh, 0) + fwd * lean
		for v in [[base - side, 0.0], [base + side, 0.0], [mid + side * 0.8, 0.6], [base - side, 0.0], [mid + side * 0.8, 0.6], [mid - side * 0.8, 0.6], [mid - side * 0.8, 0.6], [mid + side * 0.8, 0.6], [tip, 1.0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0, v[1]))
			st.add_vertex(v[0])
	return st.commit()


## 등대 둘레 하늘을 천천히 도는 갈매기 몇 마리
var _sky_gull_list: Array = []


func _sky_gulls() -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 5
	for k in 6:
		var g := Gull.make(0.0, rr.randf_range(6.5, 8.5), rr.randf() * TAU)
		g.scale = Vector3.ONE * rr.randf_range(1.3, 1.7)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		_sky_gull_list.append([g, rr.randf_range(16.0, 38.0), rr.randf_range(15.0, 27.0), rr.randf_range(0.1, 0.17) * (1.0 if k % 3 else -1.0), rr.randf() * TAU])


## 풀밭 덤불: 섬 곳곳 평평한 풀밭에 덤불을 흩뿌림 (길 · 개울 · 절벽 · 모래사장은 피함)
func _bushes(count: int, rr: RandomNumberGenerator) -> void:
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 30:
		tries += 1
		var x := rr.randf_range(-half_w, half_w)
		var z := rr.randf_range(-half_d, half_d)
		if grass_weight(x, z) < 0.8 or _in_chasm(x, z) or over_river(x, z):
			continue
		var h := _island_height(x, z)
		var slope := absf(_island_height(x + 1.0, z) - _island_height(x - 1.0, z)) + absf(_island_height(x, z + 1.0) - _island_height(x, z - 1.0))
		if slope > 0.5 or _path_dist(x, z) < 2.4 or not _free_spot(x, z, 0.9):
			continue
		occluders.append([PalmKit.bush(self, Vector3(x, ground_height(x, z), z), rr), Vector3(x, ground_height(x, z), z)])
		_block(Vector2(x, z), 0.8)
		placed += 1
		# 둘레에 작은 덤불 한두 개 (무리 지어 자람)
		for k in rr.randi_range(0, 2):
			var bx := x + rr.randf_range(-1.6, 1.6)
			var bz := z + rr.randf_range(-1.6, 1.6)
			if _free_spot(bx, bz, 0.7) and _path_dist(bx, bz) > 2.2 and not over_river(bx, bz) and absf(_island_height(bx, bz) - h) < 0.3:
				occluders.append([PalmKit.bush(self, Vector3(bx, ground_height(bx, bz), bz), rr), Vector3(bx, ground_height(bx, bz), bz)])
				_block(Vector2(bx, bz), 0.7)
	if OS.is_debug_build():
		print("BUSHES placed=", placed, " tries=", tries)


## 가장 가까운 칸 · 길까지 거리
func _path_dist(x: float, z: float) -> float:
	var best := INF
	var q := Vector2(x, z)
	for i in spaces.size():
		var a: Vector3 = spaces[i]["base"]
		var a2 := Vector2(a.x, a.z)
		best = minf(best, q.distance_to(a2) - (PLAZA * 0.5 if spaces[i]["kind"] == "start" else 0.0))
		for j in spaces[i]["links"]:
			var b: Vector3 = spaces[j]["base"]
			best = minf(best, Geometry2D.get_closest_point_to_segment(q, a2, Vector2(b.x, b.z)).distance_to(q))
	return best


## 물 위: 거품 대신 하얀 물보라가 튀어 오름
func _spray_at(p: Vector3, amount: int, radius: float, one_shot: bool) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	var dm := SphereMesh.new()
	dm.radius = 0.06
	dm.height = 0.12
	dm.radial_segments = 6
	dm.rings = 3
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.9, 0.96, 1.0, 0.85)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.roughness = 0.1
	dm.material = mm
	c.mesh = dm
	c.amount = amount * 2
	c.lifetime = 1.2
	c.one_shot = one_shot
	c.explosiveness = 0.85 if one_shot else 0.0
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = radius
	c.direction = Vector3.UP
	c.spread = 25.0
	c.gravity = Vector3(0, -9.0, 0)
	c.initial_velocity_min = 3.0
	c.initial_velocity_max = 6.0
	c.scale_amount_min = 0.6
	c.scale_amount_max = 1.6
	c.position = Vector3(p.x, maxf(p.y, WATER_Y), p.z)
	add_child(c)
	c.emitting = true
	return c


## 물속 빛 무늬(코스틱) 끄기 — 물 위 섬은 햇빛만
func _strip_caustics(n: Node, cache := {}) -> void:
	for c in n.get_children():
		if c == ship:
			continue
		_strip_caustics(c, cache)
	var gi := n as GeometryInstance3D
	if gi == null:
		return
	if gi.material_override is ShaderMaterial:
		gi.material_override = _no_caustic(gi.material_override, cache)
	var mi := n as MeshInstance3D
	if mi and mi.mesh:
		for i in mi.mesh.get_surface_count():
			var sm := mi.get_surface_override_material(i)
			if sm is ShaderMaterial:
				mi.set_surface_override_material(i, _no_caustic(sm, cache))


func _no_caustic(m: Material, cache: Dictionary) -> Material:
	var sm := m as ShaderMaterial
	if sm == null or sm.shader == null or sm.get_shader_parameter("caustics") == null or float(sm.get_shader_parameter("caustics")) <= 0.0:
		return m
	if not cache.has(sm):
		var d := sm.duplicate() as ShaderMaterial
		d.set_shader_parameter("caustics", 0.0)
		cache[sm] = d
	return cache[sm]
