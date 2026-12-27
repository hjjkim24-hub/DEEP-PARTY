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


# ── 팜 쇼어 (해변 레이스 · 2026-12-10 다시 지음) ─────────────────────────
## 자연스러운 모양의 길쭉한 섬 (남서 낮은 들판 + 북동 높은 산). 산은 5 m 씩 네 단 (꼭대기 20 m), 단 가장자리는 바위 절벽.
## 남서쪽 끝 해변 START → 들판을 굽이굽이 → 남쪽 해변 갈림길 ① (바다 위 긴 잔교 / 모래사장) → 동쪽 해변 '썰물 바위다리' 관문
## → 큰 돌계단 → 1단: 동쪽 끝을 돌아 북쪽 둘레를 서쪽으로 (산에서 흘러내리는 개울을 나무다리로 건넘)
## → 갈림길 ② (서쪽으로 크게 돌기 / 돌계단 → 협곡 흔들다리 지름길) → 2단 남쪽을 동쪽으로 → 돌계단 → 3단 북쪽을 서쪽으로
## → '등대 계단' 관문 → 마지막 돌계단 → 꼭대기 등대 앞 GOAL.
## 개울은 2단 북쪽 샘에서 시작해 1단 · 들판으로 폭포 두 번 떨어져 북쪽 바다로.
## (설계 도구: 위에서 본 높이 지도로 칸이 모두 단 위 · 해안 안쪽에 놓였는지 확인함)
static func _palm_shore() -> Dictionary:
	return {
		"surface": true,
		"island": Vector2(58, 34),
		"half": Vector2(66, 46),
		"spacing": 3.85, "tile": 2.8,
		"link_w": 0.8,
		"start": Vector3(-50, 0, 8),
		"blobs": [
			{"c": Vector2(16, -2), "r": Vector2(41, 29), "rot": -0.4},
			{"c": Vector2(-34, 12), "r": Vector2(22, 14), "rot": -0.3},
			{"c": Vector2(-54, 6), "r": Vector2(8, 6), "rot": 0.5},
		],
		# 남쪽 들판과 산 사이를 파고든 작은 만 (모래길이 만 안쪽 둘레를 돎)
		"bays": [{"c": Vector2(-9, 32), "r": Vector2(14, 9.5), "rot": 0.12}],
		"routes": [
			{"pts": [Vector3(-50, 0, 8), Vector3(-43, 0, 14), Vector3(-36, 0, 10), Vector3(-30, 0, 15), Vector3(-26, 0, 19.3)]},
			{"pts": [Vector3(-26, 0, 19.3), Vector3(-19.5, 0, 17.2), Vector3(-13, 0, 19.4), Vector3(-7, 0, 18.6), Vector3(-1, 0, 20.6), Vector3(5, 0, 21.4), Vector3(12, 0, 22.2)]},
			{"pts": [Vector3(12, 0, 22.2), Vector3(21, 0, 20.6), Vector3(30, 0, 17.2), Vector3(37.7, 0, 13.3), Vector3(43.1, 0, 8.2), Vector3(47.63, 0, 0.91)]},
			{"pts": [Vector3(47.63, 0, 0.91), Vector3(37.06, 5, 1.58)], "spacing": 99.0},
			{"pts": [Vector3(37.06, 5, 1.58), Vector3(41.75, 5, -5.29), Vector3(41.79, 5, -12.9), Vector3(36.69, 5, -17.26), Vector3(27.18, 5, -19.21), Vector3(19.06, 5, -19.15)]},
			{"pts": [Vector3(19.06, 5, -19.15), Vector3(10.7, 5, -15.83)], "spacing": 99.0},
			{"pts": [Vector3(10.7, 5, -15.83), Vector3(4.71, 5, -13.3), Vector3(-4.14, 5, -5.97), Vector3(-9.22, 5, -0.02)]},
			{"pts": [Vector3(-9.22, 5, -0.02), Vector3(-9.33, 5, 8.71), Vector3(-3.84, 5, 13.99), Vector3(2.98, 5, 15.99), Vector3(12.24, 5, 14.79)]},
			{"pts": [Vector3(12.24, 5, 14.79), Vector3(17.01, 10, 8.1)], "spacing": 99.0},
			{"pts": [Vector3(-9.22, 5, -0.02), Vector3(0.09, 10, 1.47)], "spacing": 99.0},
			{"pts": [Vector3(0.09, 10, 1.47), Vector3(3.74, 10, 7.53)], "spacing": 99.0},
			{"pts": [Vector3(3.74, 10, 7.53), Vector3(17.01, 10, 8.1)], "bridge": true, "spacing": 99.0},
			{"pts": [Vector3(17.01, 10, 8.1), Vector3(25.26, 10, 4.51), Vector3(31.62, 10, -1), Vector3(35.01, 10, -8.41)]},
			{"pts": [Vector3(35.01, 10, -8.41), Vector3(26.91, 15, -4.44)], "spacing": 99.0},
			{"pts": [Vector3(26.91, 15, -4.44), Vector3(21.89, 15, -8.62), Vector3(15.78, 15, -7.66), Vector3(9.64, 15, -4.2), Vector3(6.33, 15, 2.09)]},
			{"pts": [Vector3(6.33, 15, 2.09), Vector3(13.24, 20, -0.83)], "spacing": 99.0},
			{"pts": [Vector3(13.24, 20, -0.83), Vector3(16.92, 20, -2.39)], "spacing": 99.0, "end": "goal"},
		],
		# 칸 효과는 새로 짜는 중: 빈칸 사이사이에 미니게임 발판
		# 2026-12-27: 라운드마다 미니게임을 하므로 칸 미니게임은 13 → 5 로 줄임
		# 2026-12-28: 채우기로 넣으니 초반 23칸에 4개가 몰려 있어서 자리를 직접 정함 (specials)
		"fill": ["plain"],
		"extra_shops": 0,
		"specials": [
			{"at": Vector2(3.74, 7.53), "kind": "gate_cliff"},     # 흔들다리 앞 (건너기 직전 판정 주사위 · 안내창)
			# 초반 들판: 딱 붙은 두 석상 칸 (옆에 파란 · 빨간 석상이 서 있음)
			{"at": Vector2(-18.52, 17.33), "kind": "statue_blue"},   # 6 칸 앞으로
			{"at": Vector2(-14.9, 18.83), "kind": "statue_red"},     # 6 칸 뒤로
			# 찬스 카드 칸 (들판 · 만 둘레 · 1단 북쪽 · 서쪽 돌기 · 2단 · 3단)
			{"at": Vector2(-43, 14), "kind": "chance"},
			{"at": Vector2(-1, 20.6), "kind": "chance"},
			{"at": Vector2(27.18, -19.21), "kind": "chance"},
			{"at": Vector2(-3.84, 13.99), "kind": "chance"},
			{"at": Vector2(25.26, 4.51), "kind": "chance"},
			{"at": Vector2(15.78, -7.66), "kind": "chance"},
			# 2026-12-17 새 칸: 코코넛 나무 · 순풍 깃발 · 갈매기 도둑 (각 2칸, 길 곳곳에 흩어서)
			{"at": Vector2(-31.36, 13.56), "kind": "tailwind"},     # 출발 들판
			{"at": Vector2(12.0, 22.2), "kind": "coconut"},         # 남쪽 해변
			{"at": Vector2(43.52, 7.65), "kind": "gull_thief"},     # 동쪽 해변
			{"at": Vector2(42.31, -8.01), "kind": "tailwind"},      # 1단 동쪽 모퉁이
			{"at": Vector2(1.08, -10.55), "kind": "coconut"},       # 1단 북쪽
			{"at": Vector2(4.98, 15.92), "kind": "gull_thief"},     # 1단 남쪽
			# 미니게임 발판 5칸 (길 전체에 고르게)
			{"at": Vector2(-7.21, 18.59), "kind": "minigame"},
			{"at": Vector2(34.49, 15.15), "kind": "minigame"},
			{"at": Vector2(37.33, -16.97), "kind": "minigame"},
			{"at": Vector2(-9.64, 7.31), "kind": "minigame"},
			{"at": Vector2(24.16, -7.17), "kind": "minigame"},
			# 2026-12-28 새 칸: 바나나 껍질 3칸 · 눈치 게임 2칸
			{"at": Vector2(23.58, 19.78), "kind": "banana"},        # 남쪽 해변
			{"at": Vector2(19.06, -19.15), "kind": "banana"},       # 1단 북쪽
			{"at": Vector2(26.91, 3.41), "kind": "banana"},         # 2단
			{"at": Vector2(39.37, -1.33), "kind": "bluff"},         # 1단 동쪽
			{"at": Vector2(33.69, -4.99), "kind": "bluff"},         # 2단 끝
			# 해적 가위바위보 2칸 · 해적의 맹세 2칸
			{"at": Vector2(8.09, 21.76), "kind": "rps"},            # 남쪽 해변
			{"at": Vector2(-4.46, -5.66), "kind": "rps"},           # 1단 갈림길 앞
			{"at": Vector2(47.63, 0.91), "kind": "pact"},           # 동쪽 해변 계단 앞
			{"at": Vector2(20.42, 6.77), "kind": "pact"},           # 2단 들머리
		],
		# 산: 같은 가운데 · 같은 기울기로 점점 작은 단을 겹쳐 쌓음 (각 5 m, 가장자리 바위 절벽)
		"plateaus": [
			{"c": Vector2(16, -2), "r": Vector2(31, 18), "rot": -0.4, "h": 5.0, "edge": 0.03},
			{"c": Vector2(16, -2), "r": Vector2(22, 12.5), "rot": -0.4, "h": 5.0, "edge": 0.045},
			{"c": Vector2(16, -2), "r": Vector2(14, 7.5), "rot": -0.4, "h": 5.0, "edge": 0.07},
			{"c": Vector2(16, -2), "r": Vector2(5.5, 3.5), "rot": -0.4, "h": 5.0, "edge": 0.12},
		],
		"chasms": [{"c": Vector2(10.375, 7.815), "r": Vector2(4.5, 4.0), "depth": 12.0}],     # 흔들다리 밑 협곡 (바닥엔 바닷물)
		"rivers": [{"pts": [Vector2(16.79, -12.97), Vector2(16.13, -14.54), Vector2(15.35, -16.38), Vector2(14.3, -18.87), Vector2(13.67, -21.64), Vector2(13.03, -25.72), Vector2(12.85, -29.98), Vector2(11.44, -35.9)], "w": 2.4, "mouth": 1.6}],
		"volcanoes": [],
		"arches": [],
		"landmarks": [
			{"type": "lighthouse", "at": Vector2(20.5, -2.2)},
			{"type": "village", "at": Vector2(-39, 20)},
			{"type": "shipwreck", "at": Vector2(-44, 30.0), "len": 13.0, "deck": 1.2},
			{"type": "cargo", "at": Vector2(30, -13), "spread": 1.1},
			{"type": "anchor", "at": Vector2(52, 20)},
		],
		"palm_clear": 4.6,
		"bushes": 70,
		"palms": [[Vector2(-46, 2), 4.0, 6], [Vector2(-38, 22), 3.0, 4], [Vector2(-24, 4), 3.5, 4], [Vector2(-14, 26), 2.5, 3],
			[Vector2(48, 10), 3.0, 4], [Vector2(44, -22), 3.0, 4], [Vector2(-2, -22), 3.5, 5], [Vector2(28, -27), 3.0, 4],
			[Vector2(-12, 4), 2.5, 3], [Vector2(32, 12), 2.5, 3], [Vector2(-56, 8), 2.0, 2], [Vector2(20, 24), 2.5, 3],
			[Vector2(-28, 24), 2.0, 3], [Vector2(-14, 23), 2.0, 2], [Vector2(10, 1), 2.5, 2], [Vector2(30, 6), 2.0, 2], [Vector2(26, -10), 1.5, 1]],
		"inner_garden": false,
		"decor_zones": [],
		"garden_beds": [],
		"kelp_forests": [],
		"kelp_edge": 0,
		"seagrass": 0,
		"tidy": true,
		"tile_saturation": 0.55,     # 칸 색은 차분하게 (돌판에 바랜 안료 느낌)
		"scatter": {"shell": 34, "pebble": 22, "star": 12},
		"rocks": 5,
		"rock_moss": 0.0,
		"fish": [],
		"jellies": [],
		"treasures": [],
		"amphoras": [],
		"rays": 0,
		"zoom_max": 9.5,
		"overview": Vector3(4, 8, 2),
		"overview_zoom": 8.2,
		"fog": 0.0011,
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
			{"pts": [S, W], "tiles": ["plain", "chance"]},
			{"pts": [S, E], "tiles": ["chance", "plain"]},     # 튜토리얼: 동쪽 둘째 칸이 일반 칸
			{"pts": [N, Vector3(-4, 0, -14), Vector3(-8, 2.0, -16.5), Vector3(-12.5, 4.0, -16), Vector3(-16.5, 4.0, -12),
					Vector3(-18, 4.0, -7.5), Vector3(-17.5, 2.0, -3.5), W]},
			{"pts": [W, Vector3(-16.5, 0, 5), Vector3(-12.5, 0, 9.5), Vector3(-6.5, 0, 12.5), SO], "end": "minigame"},
			{"pts": [SO, Vector3(5, 0, 13.5), Vector3(8.8, 1.3, 11.2), Vector3(12, 1.3, 8.2), Vector3(15, 0, 5), E], "bridge": true},
			{"pts": [E, Vector3(16.5, 0, -4), Vector3(14.2, 0.9, -8), Vector3(10.2, 0.9, -11.2), Vector3(5, 0, -13.5), N], "spacing": 4.4},
			# 우하단 바깥길: 남쪽 고리에서 갈라져 판 모서리를 크게 돌아 동쪽 갈림길로 (협곡 다리 대신 돌아가는 길)
			# 갈림길에서 먼저 남쪽으로 꺾여 내려간 뒤 오른쪽으로 (기존 고리 첫 칸과 안 겹치게) · 동쪽 갈림길엔 정면(동쪽)에서 들어감
			{"pts": [SO, Vector3(0.3, 0, 16.4), Vector3(4.6, 0, 19.6), Vector3(11, 0, 20.0), Vector3(17.2, 0, 18.2), Vector3(21.2, 0, 13.0),
					Vector3(22.0, 0, 6.6), Vector3(20.6, 0, 1.8), Vector3(19.2, 0, 0), E],
				"tiles": ["chance", "plain", "minigame", "plain", "eel", "shop", "chance", "plain", "auction", "minigame", "plain"]},
		],
		# 2026-12-27: 미니게임 칸 13 → 7 (너무 자주 열려서) · 대신 상점 · 경매 칸을 늘려 돈 쓸 곳을 만듦
		"fill": ["minigame", "plain", "chance", "plain", "minigame", "plain", "chance", "plain"],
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

