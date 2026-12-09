extends RefCounted
## 보드 맵 정의. board_world.gd 가 이걸 읽어서 세상을 만들어요.
##   routes:   길 (지나가는 점들 x,높이,z). tiles = 칸 종류 (없으면 fill 패턴), bridge/spacing/deck 옵션
##   specials: 그 좌표에서 가장 가까운 칸을 이 종류로 (포탈은 pair 번호끼리 짝)
##   plateaus / chasms / volcanoes / arches: 지형
##   landmarks: 맵마다 특별한 볼거리 (신전, 난파선, 고래 뼈, 거대 조개 …)
##   나머지: 꾸미기 · 물고기 · 해파리 · 카메라

const TUT_S := Vector3(0, 0, 0)
const TUT_N := Vector3(0, 0, -11)
const TUT_W := Vector3(-15, 0, 0)
const TUT_E := Vector3(15, 0, 0)
const TUT_SO := Vector3(0, 0, 12)


static func get_map(id: String) -> Dictionary:
	if id == "palm_shore":
		return _palm_shore()
	# 튜토리얼도 본 게임과 같은 판 (예전 튜토리얼 판: _tutorial)
	return _sunken_island()


# ── 팜 쇼어 (해변 레이스 · 2026-12-09) ─────────────────────────
## 물 위 열대 섬. 남쪽 해변 START 에서 섬 산을 빙글빙글 감아 오르며 꼭대기 등대 아래 GOAL 까지 (계단식 산 4 단).
##   1층 해변(0) → 돌계단 → 2층(3) 북쪽 둘레 → 3층(6) 남쪽 테라스 → 4층(9) → 꼭대기(12) 나선 계단 → 등대
## 갈래길: ① 바다 위 나무 잔교 / 모래사장 안쪽 길  ② 섬을 크게 도는 길 / 협곡 흔들다리 지름길
##         ③ 남쪽 테라스를 도는 긴 길(상점 · 진주) / 가파른 바위 계단 지름길
## 섬 파티 방식: 매 라운드 미니게임 → 등수대로 탈것 주사위, 관문 셋, 모래성 대결 · 갈매기 택시 · 태풍 · 이안류,
##   조개 줍기(+5) · 갈매기 도둑(-5). 크라켄 없음.
const PS_MC := Vector2(8, -4)          # 산 가운데
const PS_S := Vector3(-44, 0, 22)      # START (남서 해변)
const PS_B1 := Vector3(6, 0, 27)       # 갈래 ① (해변)
const PS_C1 := Vector3(42, 0, 21)      # 합류 ① → 돌계단
const PS_D1 := Vector3(40, 3, 0)       # 2층 시작
const PS_E1 := Vector3(-4, 3, -25)     # 갈래 ② (2층 북쪽)
const PS_F := Vector3(-10, 6, 2)       # 합류 ② · 갈래 ③ (3층)
const PS_M5 := Vector3(6, 9, -11)      # 합류 ③ (4층)
const PS_H := Vector3(-4, 9, -6)       # 4층 → 꼭대기 나선 계단
const PS_G := Vector3(8, 12, -3)       # GOAL (꼭대기 등대 아래)


static func _palm_shore() -> Dictionary:
	return {
		"surface": true,
		"island": Vector2(56, 31),
		"half": Vector2(62, 38),
		"spacing": 3.85, "tile": 2.8,
		"link_w": 0.8,
		"start": PS_S,
		"routes": [
			# 1층 해변 (모래사장을 따라 동쪽)
			{"pts": [PS_S, Vector3(-34, 0, 27), Vector3(-20, 0, 28.2), Vector3(-6, 0, 28.2), PS_B1], "wiggle": 0.5,
				"tiles": ["plain", "coin_plus", "chance", "plain", "coin_plus", "plain", "coin_minus", "plain", "chance", "coin_plus", "plain", "plain"]},
			# ① 바다 위 나무 잔교 (섬 밖 얕은 바다 위로 크게 휘어 돎)
			{"pts": [PS_B1, Vector3(16, 0.9, 33.5), Vector3(28, 0.9, 35.0), Vector3(38, 0.9, 30.5), PS_C1], "bridge": true,
				"tiles": ["plain", "coin_plus", "plain", "chance", "plain", "coin_plus", "plain", "plain", "coin_plus", "plain", "plain"]},
			# ① 모래사장 안쪽 길
			{"pts": [PS_B1, Vector3(20, 0, 24.5), Vector3(32, 0, 24.0), PS_C1],
				"tiles": ["coin_minus", "plain", "chance", "plain", "coin_plus", "plain", "coin_minus", "plain", "plain"]},
			# 돌계단 (해변 → 2층)
			{"pts": [PS_C1, Vector3(45, 1.2, 13), Vector3(43, 2.4, 6), PS_D1], "style": "rough", "spacing": 3.6,
				"tiles": ["plain", "plain", "coin_plus", "plain", "plain"]},
			# 2층: 섬 북쪽 둘레를 서쪽으로
			{"pts": [PS_D1, Vector3(35, 3, -12), Vector3(22, 3, -21.5), Vector3(8, 3, -25.5), PS_E1], "wiggle": 0.4,
				"tiles": ["coin_plus", "plain", "chance", "plain", "coin_plus", "plain", "coin_minus", "plain", "chance", "plain", "coin_plus", "plain", "plain", "plain"]},
			# ② 섬 서쪽을 크게 도는 길 (2층 → 비탈 → 3층)
			{"pts": [PS_E1, Vector3(-18, 3, -23), Vector3(-29, 3, -12), Vector3(-27, 3, -1), Vector3(-21, 4.5, 4), PS_F],
				"tiles": ["coin_plus", "plain", "chance", "plain", "coin_plus", "plain", "plain", "coin_minus", "plain", "chance", "plain", "plain"]},
			# ② 협곡 위 흔들다리 지름길 (2층에서 3층으로 바로)
			{"pts": [PS_E1, Vector3(-6, 4.6, -16.5), Vector3(-8, 6, -8), PS_F], "bridge": true, "spacing": 4.0,
				"tiles": ["plain", "plain", "plain", "plain", "plain", "plain"]},
			# ③ 3층 남쪽 테라스를 동쪽으로 도는 긴 길 → 비탈 → 4층
			{"pts": [PS_F, Vector3(-2, 6, 8.5), Vector3(10, 6, 9.5), Vector3(20, 6, 4), Vector3(21, 7.6, -3), Vector3(15, 9, -10.5), PS_M5],
				"tiles": ["plain", "coin_plus", "chance", "plain", "coin_plus", "plain", "plain", "coin_minus", "plain", "chance", "plain", "coin_plus", "plain", "plain", "plain"]},
			# ③ 가파른 바위 계단 지름길 (3층 → 4층)
			{"pts": [PS_F, Vector3(-6, 7, -3), Vector3(0, 8, -7.5), PS_M5], "style": "rough", "spacing": 3.6,
				"tiles": ["plain", "plain", "plain", "plain", "plain"]},
			# 4층 → 꼭대기 나선 계단 → 등대
			{"pts": [PS_M5, PS_H], "tiles": ["plain", "plain"]},
			{"pts": [PS_H, Vector3(-5.5, 10.3, 1.5), Vector3(1, 11.4, 4), PS_G], "end": "goal", "spacing": 3.6,
				"tiles": ["chance", "plain", "plain", "plain", "plain"]},
		],
		"fill": ["plain", "coin_plus", "plain", "chance", "coin_minus", "plain"],
		"extra_shops": 0,
		"specials": [
			# 1층 해변
			{"at": Vector2(-30, 27.5), "kind": "duel"},
			{"at": Vector2(-20, 28.2), "kind": "shop"},
			{"at": Vector2(-8, 28.2), "kind": "gull"},
			# ① 잔교
			{"at": Vector2(16, 33.5), "kind": "undertow"},
			{"at": Vector2(28, 35), "kind": "pearl"},
			{"at": Vector2(38, 30.5), "kind": "rope"},
			# ① 안쪽 길
			{"at": Vector2(20, 24.5), "kind": "wave"},
			{"at": Vector2(30, 24.0), "kind": "current"},
			# 돌계단 입구: 관문 썰물 바위다리 (4 이상)
			{"at": Vector2(44.5, 16.5), "kind": "gate_tide"},
			# 2층 북쪽
			{"at": Vector2(35, -12), "kind": "wave"},
			{"at": Vector2(22, -21.5), "kind": "shop"},
			{"at": Vector2(8, -25.5), "kind": "current"},
			# ② 둘레길
			{"at": Vector2(-18, -23), "kind": "storm"},
			{"at": Vector2(-29, -12), "kind": "current"},
			{"at": Vector2(-27, -1), "kind": "gull"},
			{"at": Vector2(-21, 4), "kind": "undertow"},
			# ② 흔들다리
			{"at": Vector2(-6, -16.5), "kind": "wave"},
			# ③ 남쪽 테라스
			{"at": Vector2(-2, 8.5), "kind": "duel"},
			{"at": Vector2(10, 9.5), "kind": "shop"},
			{"at": Vector2(20, 4), "kind": "pearl"},
			# ③ 바위 계단
			{"at": Vector2(-6, -3), "kind": "rope"},
			{"at": Vector2(0, -7.5), "kind": "wave"},
			# 4층: 관문 갈매기 절벽 (짝수) · 꼭대기 앞: 관문 등대 계단 (6 이상)
			{"at": Vector2(1, -8.5), "kind": "gate_cliff"},
			{"at": Vector2(1, 4), "kind": "gate_stairs"},
		],
		# 계단식 산: 같은 가운데에 점점 작은 단을 겹쳐 쌓음 (높이가 더해짐)
		"plateaus": [
			{"c": PS_MC, "r": Vector2(40, 28), "h": 3.0},
			{"c": PS_MC, "r": Vector2(26, 16), "h": 3.0},
			{"c": PS_MC, "r": Vector2(16, 10), "h": 3.0},
			{"c": PS_MC, "r": Vector2(8, 7), "h": 3.0},
		],
		"chasms": [{"c": Vector2(-5, -17.5), "r": Vector2(5.5, 3.0), "depth": 3.5}],     # 흔들다리 밑 협곡
		"volcanoes": [],
		"arches": [],
		"landmarks": [
			{"type": "lighthouse", "at": Vector2(13.5, -6.5)},
			{"type": "village", "at": Vector2(-18, 14)},
			{"type": "shipwreck", "at": Vector2(-46, 31.0), "len": 13.0, "deck": 1.2},
			{"type": "cargo", "at": Vector2(14, 21), "spread": 1.1},
			{"type": "anchor", "at": Vector2(52, 27)},
		],
		"palm_clear": 4.6,
		"palms": [[Vector2(-40, 8), 5.0, 8], [Vector2(-32, 16), 4.0, 6], [Vector2(28, 14), 5.0, 8], [Vector2(48, 2), 3.0, 4],
			[Vector2(42, -18), 4.0, 6], [Vector2(-22, -10), 4.0, 6], [Vector2(-36, -20), 4.0, 6], [Vector2(26, -12), 3.5, 5],
			[Vector2(-4, 16), 3.0, 4], [Vector2(-48, -4), 4.0, 5], [Vector2(18, -26), 3.0, 3]],
		"inner_garden": false,
		"decor_zones": [],
		"garden_beds": [],
		"kelp_forests": [],
		"kelp_edge": 0,
		"seagrass": 0,
		"tidy": true,
		"scatter": {"shell": 30, "pebble": 20, "star": 10},
		"rocks": 4,                       ## 흰 바위가 산비탈에 너무 흩어져 지저분해 보여서 줄임
		"rock_moss": 0.0,
		"fish": [],
		"jellies": [],
		"treasures": [],
		"amphoras": [],
		"rays": 0,
		"zoom_max": 8.2,
		"overview": Vector3(2, 4, 2),
		"overview_zoom": 7.0,
		"fog": 0.0012,
	}


# ── 튜토리얼 보드 (작음) ─────────────────────────────────────
static func _tutorial() -> Dictionary:
	var S := TUT_S
	var N := TUT_N
	var W := TUT_W
	var E := TUT_E
	var SO := TUT_SO
	return {
		"half": Vector2(28, 24),
		"spacing": 3.4,
		"start": S,
		"routes": [
			{"pts": [S, N], "tiles": ["minigame"]},
			{"pts": [S, W], "tiles": ["minigame", "chance"]},
			{"pts": [S, E], "tiles": ["minigame", "plain"]},
			{"pts": [N, Vector3(-4, 0, -14), Vector3(-8, 2.0, -16.5), Vector3(-12.5, 4.0, -16), Vector3(-16.5, 4.0, -12),
					Vector3(-18, 4.0, -7.5), Vector3(-17.5, 2.0, -3.5), W],
				"tiles": ["plain", "minigame", "chance", "minigame", "shop", "minigame", "plain", "chance", "minigame"]},
			{"pts": [W, Vector3(-16.5, 0, 5), Vector3(-12.5, 0, 9.5), Vector3(-6.5, 0, 12.5), SO],
				"tiles": ["plain", "portal", "minigame", "chance", "minigame", "plain"], "end": "minigame"},
			{"pts": [SO, Vector3(5, 0, 13.5), Vector3(8.8, 1.3, 11.2), Vector3(12, 1.3, 8.2), Vector3(15, 0, 5), E], "bridge": true,
				"tiles": ["plain", "shop", "minigame", "chance", "minigame", "plain"]},
			{"pts": [E, Vector3(16.5, 0, -4), Vector3(14.2, 0.9, -8), Vector3(10.2, 0.9, -11.2), Vector3(5, 0, -13.5), N], "spacing": 4.6,
				"tiles": ["minigame", "portal", "minigame", "chance", "minigame"]},
		],
		"fill": ["minigame", "plain", "minigame", "chance"],
		"specials": [],
		"plateaus": [{"c": Vector2(-15.5, -12.0), "r": Vector2(5.8, 6.2), "h": 4.0}],
		"chasms": [
			{"c": Vector2(12.2, -9.6), "r": Vector2(3.4, 3.9), "depth": 6.5},
			{"c": Vector2(10.4, 9.7), "r": Vector2(3.6, 3.2), "depth": 6.5},
		],
		"volcanoes": [{"at": Vector2(21.0, -16.0), "r": 7.5, "h": 5.0}],
		"arches": [{"at": Vector2(-12.5, 9.5), "dir": Vector2(10.0, 7.5).normalized()}],
		"landmarks": [],
		"decor_zones": [[Vector2(-15.5, -12.0), 6.0, 20], [Vector2(-22, -18), 4.0, 8], [Vector2(20, 17), 5.0, 10], [Vector2(-6, 18), 4.0, 7],
			[Vector2(22, 4), 3.0, 5], [Vector2(-4, -20), 4.0, 7], [Vector2(6, 4), 3.0, 4], [Vector2(-7, -5), 3.0, 4],
			[Vector2(8, -18), 3.5, 6], [Vector2(-24, 6), 3.0, 5], [Vector2(24, -10), 3.0, 5]],
		"kelp_forests": [[Vector2(-21, 15), Vector2(3.5, 4.0), 46]],
		"kelp_edge": 40,
		"seagrass": 22,
		"scatter": {"star": 34, "shell": 40, "pebble": 420},
		"rocks": 40,
		"fish": [
			[Vector3(-15.5, 7.5, -12.0), 6.5, 24, 0.22, 0.45, Color(1.0, 0.82, 0.25), Color(0.3, 0.62, 1.0)],
			[Vector3(19.0, 3.2, 13.0), 4.5, 16, -0.3, 0.42, Color(1.0, 0.55, 0.2), Color(0.98, 0.96, 0.92)],
			[Vector3(-20.0, 3.8, 14.0), 4.5, 18, 0.26, 0.4, Color(0.7, 0.85, 0.95), Color(0.35, 0.85, 0.78)],
			[Vector3(0.0, 9.0, 0.0), 19.0, 32, -0.07, 0.6, Color(0.98, 0.5, 0.7), Color(0.6, 0.5, 0.98)],
		],
		"jellies": [Vector3(-24, 6.5, -10), Vector3(24, 7.5, -4), Vector3(-10, 8.5, 21), Vector3(14, 6.0, 20), Vector3(4, 9.0, -21), Vector3(-25, 7.0, 20)],
		"treasures": [Vector2(22.0, 3.0)],
		"amphoras": [Vector2(-6.0, 5.5), Vector2(5.5, -5.5), Vector2(-21.0, -2.0)],
		"rays": 9,
		"zoom_max": 4.5,
		"overview": Vector3(0, 0, 1.5),
		"overview_zoom": 3.4,
		"fog": 0.012,
	}


# ── 가라앉은 섬 (2026-12-02: 튜토리얼 판 구성으로 바꿈 · 튜토리얼도 같은 판) ──────────
## 가운데 START 광장에서 북 · 서 · 동 세 갈래 길, 바깥을 도는 큰 고리. 북서쪽은 언덕 위로 올라가는 계단길,
## 남동 · 북동은 협곡을 건너는 다리 (칸이 위로 올라감). 칸 크기 · 깔끔한 꾸밈 · 크라켄 굴은 본 게임 그대로.
static func _sunken_island() -> Dictionary:
	var S := TUT_S
	var N := TUT_N
	var W := TUT_W
	var E := TUT_E
	var SO := TUT_SO
	return {
		"half": Vector2(27, 23),
		"spacing": 3.85, "tile": 2.8,   ## 칸을 크게, 사이 돌길이 보이게 간격도 조금
		"link_w": 0.8,                  ## 칸 사이 길은 조금 가늘게
		"start": S,
		"routes": [
			{"pts": [S, N], "tiles": ["minigame"]},
			{"pts": [S, W], "tiles": ["minigame", "chance"]},
			{"pts": [S, E], "tiles": ["minigame", "plain"]},     # 튜토리얼: 동쪽 둘째 칸이 일반 칸
			{"pts": [N, Vector3(-4, 0, -14), Vector3(-8, 2.0, -16.5), Vector3(-12.5, 4.0, -16), Vector3(-16.5, 4.0, -12),
					Vector3(-18, 4.0, -7.5), Vector3(-17.5, 2.0, -3.5), W]},
			{"pts": [W, Vector3(-16.5, 0, 5), Vector3(-12.5, 0, 9.5), Vector3(-6.5, 0, 12.5), SO], "end": "minigame"},
			{"pts": [SO, Vector3(5, 0, 13.5), Vector3(8.8, 1.3, 11.2), Vector3(12, 1.3, 8.2), Vector3(15, 0, 5), E], "bridge": true},
			{"pts": [E, Vector3(16.5, 0, -4), Vector3(14.2, 0.9, -8), Vector3(10.2, 0.9, -11.2), Vector3(5, 0, -13.5), N], "spacing": 4.4},
			# 우하단 바깥길: 남쪽 고리에서 갈라져 판 모서리를 크게 돌아 동쪽 갈림길로 (협곡 다리 대신 돌아가는 길)
			# 갈림길에서 먼저 남쪽으로 꺾여 내려간 뒤 오른쪽으로 (기존 고리 첫 칸과 안 겹치게) · 동쪽 갈림길엔 정면(동쪽)에서 들어감
			{"pts": [SO, Vector3(0.3, 0, 16.4), Vector3(4.6, 0, 19.6), Vector3(11, 0, 20.0), Vector3(17.2, 0, 18.2), Vector3(21.2, 0, 13.0),
					Vector3(22.0, 0, 6.6), Vector3(20.6, 0, 1.8), Vector3(19.2, 0, 0), E],
				"tiles": ["chance", "minigame", "plain", "minigame", "eel", "minigame", "chance", "plain", "minigame", "minigame", "plain"]},
		],
		"fill": ["minigame", "plain", "minigame", "chance", "minigame", "plain", "chance", "minigame"],
		"extra_shops": 0,
		"specials": [
			{"at": Vector2(-16.5, 5), "kind": "portal", "pair": 0},
			{"at": Vector2(14.2, -8), "kind": "portal", "pair": 0},
			{"at": Vector2(-12.5, -16), "kind": "shop"},          # 언덕 꼭대기
			{"at": Vector2(8.8, 11.2), "kind": "shop"},           # 남동 다리 위
			{"at": Vector2(-6.5, 12.5), "kind": "shop"},
			{"at": Vector2(5, -13.5), "kind": "eel"},
			{"at": Vector2(-4.0, -14.0), "kind": "pearl"},      # 진주 조개: 북쪽 고리
			{"at": Vector2(11.0, 20.0), "kind": "pearl"},       # 진주 조개: 우하단 새 길
			{"at": Vector2(16.5, -4.0), "kind": "auction"},     # 경매: 동쪽
			{"at": Vector2(-8.0, -16.5), "kind": "auction"},    # 경매: 북서 언덕 계단
			{"at": Vector2(-17.8, -2.5), "kind": "eel"},
		],
		"plateaus": [{"c": Vector2(-15.5, -12.0), "r": Vector2(5.8, 6.2), "h": 4.0}],
		"chasms": [
			{"c": Vector2(12.2, -9.6), "r": Vector2(3.4, 3.9), "depth": 6.5},
			{"c": Vector2(10.4, 9.7), "r": Vector2(3.6, 3.2), "depth": 6.5},
			{"c": Vector2(0, -20.6), "r": Vector2(6.0, 1.2), "depth": 8.0},     # 크라켄 굴
		],
		"volcanoes": [],
		"arches": [],                     ## 길을 덮는 바위 아치는 뺌 (말이 가려져서)
		# 큰 볼거리는 고리 바깥에만: 판 안 여백 (마을 · 조개 · 짐 · 오벨리스크) + 테두리 너머 해저 (등대 · 석상 · 신전 · 난파선 · 고래 뼈 · 닻)
		"landmarks": [
			{"type": "village", "at": Vector2(-23.6, 1.0)},
			{"type": "clam", "at": Vector2(23.6, -6.5)},
			{"type": "temple", "at": Vector2(21.4, -15.6), "r": 3.1},       # 우상단: 바다 신전 기둥
			{"type": "kraken_lair", "at": Vector2(0, -20.5)},
			{"type": "cargo", "at": Vector2(16.2, 12.3), "spread": 1.1},     # 우하단 길 사이에 촘촘히
			{"type": "obelisk", "at": Vector2(-23.4, -14.5)},
			{"type": "coral_spire", "at": Vector2(-34.5, -6.0)},              # (등대 대신) 거대 산호 첨탑
			{"type": "colossus", "at": Vector2(37.0, -4.0)},
			{"type": "temple", "at": Vector2(-22.0, -33.0), "r": 4.0},
			{"type": "shipwreck", "at": Vector2(24.0, -33.0), "len": 15.0, "deck": 1.6},
			{"type": "whale", "at": Vector2(-24.0, 31.0), "dir": Vector2(1.0, 0.25).normalized()},
			{"type": "anchor", "at": Vector2(20.0, 30.0)},
		],
		"inner_garden": true,             ## 고리 안쪽: 짧은 해초 · 작은 산호 · 조개 · 돌 (말보다 낮게)
		"decor_zones": [[Vector2(-15.5, -11.0), 1.4, 6], [Vector2(-24.0, 14.0), 1.2, 4], [Vector2(-23.5, -15.0), 1.2, 4]],
		# 아래쪽 빈 바닥: 짧은 해초 · 조개 · 불가사리 · 작은 산호 화단
		"garden_beds": [[Vector2(-15.0, 18.6), 1.7, 8], [Vector2(-6.0, 19.6), 1.7, 8],
			[Vector2(-21.0, 12.5), 1.3, 6], [Vector2(23.4, 20.4), 1.0, 4], [Vector2(8.6, 15.8), 1.0, 4]],
		"kelp_forests": [[Vector2(-24.0, 9.0), Vector2(1.3, 2.4), 10], [Vector2(24.0, -6.5), Vector2(1.3, 2.4), 10]],
		"kelp_edge": 10,
		"seagrass": 6,
		"tidy": true,
		"scatter": {"pebble": 70, "shell": 10},
		"rocks": 6,
		"rock_moss": 0.25,
		"fish": [
			[Vector3(0, 8.0, 0), 15.0, 26, -0.08, 0.55, Color(0.98, 0.5, 0.7), Color(0.6, 0.5, 0.98)],
			[Vector3(-15.5, 7.5, -12.0), 5.0, 16, 0.22, 0.45, Color(1.0, 0.82, 0.25), Color(0.3, 0.62, 1.0)],
			[Vector3(19.0, 3.5, 13.0), 4.0, 12, -0.3, 0.42, Color(1.0, 0.55, 0.2), Color(0.98, 0.96, 0.92)],
		],
		"jellies": [Vector3(-25, 6.5, -10), Vector3(25, 7.5, 10), Vector3(-12, 8.5, 21)],
		"treasures": [Vector2(-24.0, 19.8)],
		"amphoras": [Vector2(-23.0, 17.5), Vector2(6.0, -5.0)],
		"rays": 0,                        ## 빛줄기 판은 바닥에 날카로운 삼각형으로 찍혀서 뺌
		"kraken_scale": 3.8, "kraken_awake_y": 3.2,
		"kraken_back": 34.0,
		"zoom_max": 4.4,
		"overview": Vector3(0, 0, 0.5),
		"overview_zoom": 3.0,
		"fog": 0.008,
	}


# ── (예전) 가라앉은 섬 ─────────────────────────────────────────
static func _sunken_island_old() -> Dictionary:
	var S := Vector3(0, 0, 34)          # 남쪽 해변 START
	var J2 := Vector3(0, 0, 22)         # 큰 계단 아래 갈림길
	var T := Vector3(0, 6, -3)          # 섬 꼭대기 신전
	var JN := Vector3(0, 0, -27)        # 북쪽 갈림길
	var N := Vector3(0, 0, -40)
	var SW := Vector3(-30, 0, 26)
	var SE := Vector3(31, 0, 25)
	var W := Vector3(-44, 0, 0)
	var E := Vector3(44, 0, 2)
	var NW := Vector3(-30, 0, -32)
	var NE := Vector3(30, 0, -32)
	var JW := Vector3(-29, 0, -1)       # 서쪽 둑길 갈림길
	var V := Vector3(-23, 0, 12)        # 마을 어귀
	var M := Vector3(-11, 0, 24)        # 해초 들판
	var CV := Vector3(-19, 0, -22)      # 석상 골짜기
	var H := Vector3(17, 3.5, -21)      # 수정 언덕 꼭대기
	var L := Vector3(22, 0, 15)         # 등대 어귀
	var K := Vector3(27, 0, -4)         # 동쪽 바위 고개
	return {
		"half": Vector2(56, 48),
		"spacing": 3.5,
		"start": S,
		"routes": [
			{"pts": [S, J2], "style": "simple"},
			{"pts": [J2, Vector3(0, 0, 18), Vector3(0, 3, 13.5), Vector3(0, 6, 8.5), T], "style": "simple"},
			{"pts": [T, Vector3(0, 6, -10), Vector3(0, 3, -16), Vector3(0, 0, -21), JN], "style": "simple"},
			{"pts": [JN, Vector3(0, 0, -33), N], "style": "simple"},
			{"pts": [W, Vector3(-36, 0, -0.5), JW], "style": "simple"},
			{"pts": [JW, Vector3(-22, 0, -1.5), Vector3(-18, 3, -2), Vector3(-13, 6, -3), T]},
			{"pts": [T, Vector3(7, 6, -6), Vector3(12, 5.5, -9), Vector3(17, 3.5, -7), Vector3(21, 2, -9), K], "style": "rough"},
			{"pts": [K, Vector3(33, 0, -1), Vector3(38, 0, 3), E], "wiggle": 0.8},
			{"pts": [S, Vector3(-9, 0, 38.5), Vector3(-17, 0, 37), Vector3(-24, 0, 39.5), SW], "wiggle": 0.9},
			{"pts": [S, Vector3(8, 0, 39), Vector3(15, 0, 37), Vector3(21, 0, 40.5), Vector3(27, 0, 35), SE], "wiggle": 0.7},
			{"pts": [SW, Vector3(-37, 0, 22), Vector3(-44, 2.6, 16), Vector3(-46, 2.6, 10), Vector3(-46, 2.6, 4.5), W], "deck": true},
			{"pts": [W, Vector3(-47, 0, -8), Vector3(-45, 0, -16), Vector3(-38, 0, -25), NW]},
			{"pts": [NW, Vector3(-22, 1.0, -37), Vector3(-14, 1.0, -41), Vector3(-6, 1.0, -41.5), N], "spacing": 4.6},
			{"pts": [N, Vector3(7, 1.3, -42), Vector3(16, 1.3, -41.5), Vector3(23, 0, -37), NE], "bridge": true},
			{"pts": [NE, Vector3(37, 1, -28), Vector3(42, 2.5, -23), Vector3(45, 1.5, -17), Vector3(47, 2.5, -11), Vector3(46, 0, -5), E], "style": "rough"},
			{"pts": [E, Vector3(47, 0, 9), Vector3(43, 0, 18), Vector3(37, 0, 23), SE]},
			{"pts": [SW, Vector3(-27, 0, 21), Vector3(-25, 0, 16), V], "style": "simple"},
			{"pts": [V, Vector3(-24, 0, 6), Vector3(-27, 0, 3), JW], "style": "simple"},
			{"pts": [V, Vector3(-17, 0, 15), Vector3(-14, 0, 20), M], "wiggle": 1.0},
			{"pts": [M, Vector3(-5, 0, 29), S]},
			{"pts": [JW, Vector3(-27, 0, -6), Vector3(-22, 1.2, -11), Vector3(-25, 0, -16), Vector3(-20, 0.8, -19), CV], "style": "rough"},
			{"pts": [NW, Vector3(-25, 0, -27), CV], "style": "simple"},
			{"pts": [CV, Vector3(-13, 0, -24), Vector3(-8, 0, -28), Vector3(-4, 0, -26), JN], "wiggle": 0.8},
			{"pts": [SE, Vector3(28, 0, 20), L], "style": "simple"},
			{"pts": [L, Vector3(14, 0.8, 19), Vector3(7, 0.8, 22.5), J2], "bridge": true},
			{"pts": [L, Vector3(26, 0, 10), Vector3(22, 0, 6.5), Vector3(28, 0, 2.5), K], "style": "rough"},
			{"pts": [NE, Vector3(24, 1.5, -28), H]},
			{"pts": [H, Vector3(11, 2, -25), Vector3(6, 0, -29), JN], "wiggle": 0.6},
		],
		"fill": ["minigame", "plain", "minigame", "chance", "minigame", "plain", "chance", "minigame", "plain", "minigame"],
		"extra_shops": 12,                ## 상점 칸을 4 배로 (기본 4 + 12)
		"specials": [
			{"at": Vector2(-46, 8), "kind": "portal", "pair": 0},
			{"at": Vector2(46, -13), "kind": "portal", "pair": 0},
			{"at": Vector2(-16, 37.5), "kind": "portal", "pair": 1},
			{"at": Vector2(16, -41.5), "kind": "portal", "pair": 1},
			{"at": Vector2(-25, -27), "kind": "portal", "pair": 2},
			{"at": Vector2(23, 7), "kind": "portal", "pair": 2},
			{"at": Vector2(0, 3), "kind": "shop"},
			{"at": Vector2(-37, 22), "kind": "shop"},
			{"at": Vector2(38, -27), "kind": "shop"},
			{"at": Vector2(-12, 19.5), "kind": "shop"},
			# (아래 extra_shops 로 상점을 12 개 더: 모두 16 개 — 예전의 4 배)
			# 작살 칸: 섬 네 귀퉁이 쪽에 하나씩 (다른 사람을 골라 작살 → 하트 -1)
			# 전기뱀장어 칸: 멈추면 앞뒤 2칸씩(모두 5칸) 안의 다른 사람에게 감전 → 하트 -1
			{"at": Vector2(-25, 16), "kind": "eel"},
			{"at": Vector2(28, 20), "kind": "eel"},
			{"at": Vector2(-27, -6), "kind": "eel"},
			{"at": Vector2(24, -28), "kind": "eel"},
		],
		"plateaus": [{"c": Vector2(0, -3), "r": Vector2(17, 13), "h": 6.0}, {"c": Vector2(18, -22), "r": Vector2(6.5, 6.0), "h": 3.5}],
		"chasms": [
			{"c": Vector2(-14, -38.5), "r": Vector2(7.0, 4.6), "depth": 8.0},
			{"c": Vector2(12, -40.5), "r": Vector2(6.5, 4.2), "depth": 8.0},
			{"c": Vector2(10.5, 20.8), "r": Vector2(4.2, 3.2), "depth": 7.0},
			{"c": Vector2(0, -47.2), "r": Vector2(8.5, 1.9), "depth": 9.0},     # 크라켄 굴
		],
		"volcanoes": [{"at": Vector2(47, -38), "r": 10.0, "h": 8.0}],
		"arches": [
			{"at": Vector2(46, 12.5), "dir": Vector2(-0.35, 1.0).normalized()},
			{"at": Vector2(-24, -10.5), "dir": Vector2(0, 1)},
			{"at": Vector2(9, -26), "dir": Vector2(1, 0)},
		],
		"landmarks": [
			{"type": "temple", "at": Vector2(0, -3), "r": 8.5},
			{"type": "gate", "at": Vector2(0, 5.0)},
			{"type": "shipwreck", "at": Vector2(-46, 10), "len": 21.0, "deck": 2.6},
			{"type": "whale", "at": Vector2(-46, -12), "dir": Vector2(0.15, -1.0).normalized()},
			{"type": "village", "at": Vector2(-35, 10)},
			{"type": "lighthouse", "at": Vector2(35, 9)},
			{"type": "colossus", "at": Vector2(-33, -15)},
			{"type": "hand", "at": Vector2(-9, -18)},
			{"type": "crystals", "at": Vector2(34, -15)},
			{"type": "vents", "at": Vector2(8, -16)},
			{"type": "trident", "at": Vector2(-14, -31)},
			{"type": "anchor", "at": Vector2(-36, 42)},
			{"type": "cargo", "at": Vector2(40, 38)},
			{"type": "obelisk", "at": Vector2(-9, 12)},
			{"type": "obelisk", "at": Vector2(9, 11)},
			{"type": "clam", "at": Vector2(-18, 29.5)},
			{"type": "kraken_lair", "at": Vector2(0, -46.6)},
		],
		"decor_zones": [[Vector2(0, -3), 7.0, 22], [Vector2(-28, 10), 5.0, 8], [Vector2(28, 10), 5.0, 8],
			[Vector2(-24, -18), 5.0, 10], [Vector2(24, -18), 5.0, 10], [Vector2(-40, 40), 4.0, 10], [Vector2(40, 30), 4.0, 8],
			[Vector2(0, 45), 5.0, 10], [Vector2(-50, -40), 4.0, 8], [Vector2(52, 24), 4.0, 8], [Vector2(-14, 26), 4.0, 8],
			[Vector2(14, 28), 4.0, 8], [Vector2(0, -32), 4.0, 6], [Vector2(-38, -6), 4.0, 6], [Vector2(38, -8), 4.0, 6],
			[Vector2(-20, -30), 3.5, 6], [Vector2(22, -30), 3.5, 6], [Vector2(-8, 30), 3.0, 5], [Vector2(8, 32), 3.0, 5],
			[Vector2(-52, -26), 3.0, 5], [Vector2(52, -28), 3.0, 4], [Vector2(-12, 6), 3.0, 5], [Vector2(12, 6), 3.0, 5]],
		"kelp_forests": [[Vector2(-48, 36), Vector2(5, 5), 60], [Vector2(-50, -40), Vector2(4, 4), 36], [Vector2(50, 40), Vector2(4, 4), 36],
			[Vector2(-30, -20), Vector2(3, 3), 18]],
		"kelp_edge": 80,
		"seagrass": 80,
		"scatter": {"star": 120, "shell": 140, "pebble": 1400},
		"rocks": 90,
		"fish": [
			[Vector3(0, 13.0, -3), 15.0, 40, 0.12, 0.5, Color(1.0, 0.82, 0.25), Color(0.3, 0.62, 1.0)],
			[Vector3(-40, 5.0, 26), 8.0, 24, -0.22, 0.42, Color(1.0, 0.55, 0.2), Color(0.98, 0.96, 0.92)],
			[Vector3(40, 5.0, -20), 8.0, 24, 0.2, 0.42, Color(0.7, 0.85, 0.95), Color(0.35, 0.85, 0.78)],
			[Vector3(-30, 4.5, -30), 7.0, 20, 0.24, 0.4, Color(0.95, 0.4, 0.5), Color(1.0, 0.9, 0.4)],
			[Vector3(30, 4.0, 32), 6.0, 18, -0.26, 0.4, Color(0.6, 0.9, 0.5), Color(0.98, 0.98, 0.9)],
			[Vector3(35, 14.0, 9), 5.0, 18, 0.3, 0.38, Color(1.0, 0.95, 0.6), Color(0.4, 0.8, 1.0)],
			[Vector3(0, 16.0, 0), 40.0, 56, -0.04, 0.65, Color(0.98, 0.5, 0.7), Color(0.6, 0.5, 0.98)],
		],
		"jellies": [Vector3(-50, 7, -20), Vector3(50, 8, 4), Vector3(-20, 9, 44), Vector3(28, 7, 44), Vector3(8, 10, -46), Vector3(-52, 8, 24),
			Vector3(-28, 11, -10), Vector3(28, 11, 8), Vector3(-6, 12, 22), Vector3(52, 9, -24), Vector3(-40, 9, -44), Vector3(14, 10, -20),
			Vector3(34, 10, -15), Vector3(-35, 9, 10)],
		"treasures": [Vector2(-40, 32), Vector2(52, -2), Vector2(-4, 46), Vector2(11, 30)],
		"amphoras": [Vector2(-9, -12), Vector2(9, -12), Vector2(-40, 14), Vector2(-50, 2), Vector2(-6, 42), Vector2(24, 34), Vector2(-30, 6), Vector2(30, -18)],
		"rays": 26,
		"zoom_max": 9.0,
		"overview": Vector3(0, 0, 3),
		"overview_zoom": 7.2,
		"fog": 0.006,
	}

