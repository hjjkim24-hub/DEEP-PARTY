extends RefCounted
## DEEP PARTY 보드 규칙 숫자 모음. 여기만 바꾸면 게임 전체에 적용돼요.
##
## 목표: 트로피를 TROPHIES_TO_WIN 개 먼저 모으면 바로 우승 (2대2는 팀원 둘 합계)
## 돈: 동전

const START_COINS := 10
const TROPHIES_TO_WIN := 5
const TURN_GAP := 1.1          ## 한 사람 차례가 끝나고 다음 사람 차례까지 쉬는 시간 (초)
const CPU_TURN_SPEED := 1.0      ## CPU 차례 배속 (1 = 사람과 같은 속도 · 2026-12-08 빨라 보여서 끔)
const ROUND_LIMIT := 20            ## 이때까지 아무도 못 모으면 트로피 → 동전 순으로 우승

const START_BONUS := 3             ## START 광장을 지나가거나 멈추면

## 트로피 칸: TROPHY_FIRST_ROUND 라운드 시작 때 랜덤 칸에 처음 생김.
## 지나가기만 해도 살 수 있음 (멈춰서 물어본 뒤 남은 칸 이동). 누가 사면 TROPHY_RESPAWN_ROUNDS 라운드 뒤 다른 칸에 다시 생김.
const TROPHY_PRICE := 20
const TROPHY_FIRST_ROUND := 4      ## = 3라운드가 끝난 뒤
const TROPHY_RESPAWN_ROUNDS := 2

## 상점: 들를 때마다 이 확률로 트로피가 진열됨
const SHOP_TROPHY_CHANCE := 0.10
const SHOP_TROPHY_PRICE := 40

## 미니게임: 순위별 동전, 칸을 밟은 사람은 보너스
const MINIGAME_REWARDS := [7, 5, 3, 1]
const MINIGAME_LANDER_BONUS := 0     ## 모든 미니게임 보상 통일 (1~4등 7·5·3·1)

## 찬스 카드로 생기는 동전 칸
const COIN_SPACE_AMOUNT := 5
const COIN_SPACES_PER_CARD := 3     ## (예전 값 · 안 씀)
const COIN_SPACES_FRACTION := 0.3   ## 행운 · 함정 칸 카드: 판의 약 30% 를 한꺼번에 바꿈 (다른 칸 위에도 덮어씀)
const COIN_SPACES_ROUNDS := 3       ## 그만큼 라운드가 지나면 원래 칸으로 돌아옴
const STEAL_COINS := 5

## ── 크라켄 생존전 (개인전 · 2대2) ───────────────────────────
## 각자 하트 5개. 라운드가 끝날 때마다 크라켄이 움직여요:
##   1) 지난 라운드에 노려 둔 칸을 촉수로 내려침 → 그 칸에 서 있으면 하트 -1 (방패가 막아 줌)
##      내려친 칸은 성게 가시가 박힌 함정 칸이 됨 (멈추면 하트 -1)
##   2) 탈락한 사람(크라켄의 부하)이 노릴 칸을 하나씩 고름
##   3) 크라켄이 다음에 내려칠 칸을 새로 노림 (붉게 빛남 → 한 라운드 안에 피해야 함). 라운드가 갈수록 많아짐
## 마지막까지 살아남은 사람(팀)이 승리. ROUND_LIMIT 까지 가면 하트 → 동전 순.
const HEARTS_START := 3
const HEARTS_MAX := 3               ## 최대 체력 3 (물약으로도 3 을 넘지 않음) · 2026-12-03: 5 → 3 (30 라운드 동안 아무도 안 떨어져서)
## 크라켄 차례: KRAKEN_ATTACK_EVERY 라운드마다 라운드 끝에 아래 행동 중 하나를 무작위로
##   barrage: 많은 칸을 붉게 표시 → 다음 라운드 끝에 내려침
##   spines : 적은 칸을 2 라운드 동안 독가시 칸으로 (멈추면 하트 -1, 상점 · 포털 등도 바뀔 수 있음)
##   surge  : 3 라운드 동안 상점 가격 2 배
##   ship   : 모두의 발밑에 포탈이 열려 하늘을 나는 '크라켄의 배'로 4 라운드 (배에선 크라켄 공격 없음).
##            섬으로 돌아온 뒤부터 다음 크라켄 차례까지 다시 셈
const EEL_RANGE := 2                ## 전기뱀장어 칸: 앞뒤로 이만큼(내 칸 포함 모두 5칸) 감전
const TRAP_SKIP := 1                ## 곰덫에 걸리면 쉬는 차례 수
const TRAP_COUNT := 3               ## 곰덫 카드 한 장으로 숨기는 덫 개수
const KRAKEN_ATTACK_EVERY := 3     ## 3 라운드마다 크라켄 차례 (초반)
## 크라켄이 점점 사나워짐: 이 라운드부터 차례 간격이 [2, 1] 라운드로 줄어듦 (20 라운드 판 기준)
const KRAKEN_RAGE_ROUNDS := [8, 15]
const KRAKEN_SHIP_LAST_ROUND := 12  ## 이 라운드 뒤로는 '크라켄의 배' 가 안 나옴 (후반엔 섬에서 버텨야)
## 처음 몇 라운드는 크라켄이 잠들어 있음: 모두 주사위를 이만큼 굴린 뒤(그 라운드 끝) 깨어나 바로 첫 차례
const KRAKEN_WAKE_ROUND := 2
const KRAKEN_ACTIONS := ["barrage", "spines", "surge", "ship"]
const SHIP_ROUNDS := 4              ## ship: 배 위에서 보내는 라운드 수 (모두 같은 칸에 떨어져 첫 주사위 때 방향을 고름)
const SURGEON_HEAL := 1              ## 선의실: 하트 회복
const SURGEON_FULL_COINS := 2        ## 선의실: 하트가 가득이면 대신 동전
## ── 해변 레이스 (팜 쇼어 · 개인전) ─────────────────────────
## 출발 → 도착 약 60칸. 도착점에 먼저 닿거나, 동전을 RACE_COIN_GOAL 만큼 먼저 모으면 바로 우승.
## RACE_ROUND_LIMIT 라운드가 끝나면 도착점에 가장 가까운 사람 → 동전 순. 하트 · 크라켄 없음
const RACE_COIN_GOAL := 50         ## 2026-12-09: 미니게임 보상이 탈것 주사위로 바뀌어 60 → 50 (조개 줍기 칸 +5 · 갈매기 도둑 -5)
const RACE_ROUND_LIMIT := 20
const RACE_WAVE_BACK := 3           ## 큰 파도 칸 · 카드: 고른 상대가 뒤로 밀리는 칸 수
const RACE_CURRENT := 3             ## 해류 칸 · 순풍 카드: 바로 앞으로 가는 칸 수
const RACE_ITEMS := ["dice", "net", "golden_dice", "pirate_hook"]   ## 레이스 상점 진열 (하트 · 덫 아이템 없음)
const KEG_MULT := 2                  ## 화약고 화약통: 들고 있는 동안 내 대포 · 작살 피해 ×2, 내가 받는 피해도 ×2 (한 번 쓰거나 맞으면 터져 없어짐)
const KRAKEN_CHEST_WIN := 0.5       ## 크라켄의 보물상자 룰렛: 보물상자가 나올 확률
const CARGO_COINS_BIG := 8         ## 화물칸: 큰 동전 주머니
const CARGO_COINS_SMALL := 3       ## 화물칸: 작은 동전 주머니
const HELM_SPILL := 3              ## 조타륜 급회전: 다른 사람들이 흘리는 동전
const CANNON_COINS := 5             ## 대포 칸: 맞은 상대가 잃는 동전
const KRAKEN_TARGETS_BASE := 15     ## barrage: 촉수가 노리는 칸 수 (판은 약 70칸)
const KRAKEN_TARGETS_GROW := 0.0    ## 크라켄 차례마다 늘어나는 수 (늘지 않음 · 늘 15)
const KRAKEN_TARGETS_MAX := 15
const KRAKEN_AIM_PER_PAWN := 2      ## barrage: 사람마다 앞 1~6 칸 안에서 반드시 노리는 칸 수
const KRAKEN_SPREAD_GAP := 5.0      ## barrage: 노린 칸끼리 최소 간격 (m, 칸 한 변 2.2 m · 칸 사이 약 3 m)
const KRAKEN_MASS_STRIKE := 5       ## 이보다 많이 내려칠 때는 한꺼번에 쾅 (하나씩 보여 주면 너무 길어서)
const KRAKEN_AIM_AT_PAWN := 0.6     ## 이 확률로 누군가 서 있는 칸 근처를 노림
const KRAKEN_SPINES_BASE := 15      ## spines: 독가시 칸 수
const KRAKEN_SPINES_MAX := 15
const KRAKEN_EFFECT_ROUNDS := 2     ## spines · surge 가 이어지는 라운드 수
const KRAKEN_SURGE_MULT := 2        ## surge: 상점 가격 배수
const KRAKEN_SURGE_ROUNDS := 3      ## surge: 상점 대혼란이 이어지는 라운드 수 (이어지는 동안은 다시 안 나옴)
const POTION_PRICE := 10            ## 상점: 하트 +1
const SHIELD_PRICE := 5             ## 상점: 다음 피해 한 번 막기

## 상점 아이템: 사서 가방(최대 BAG_SIZE 개)에 넣어 두고, 내 차례에 주사위 굴리기 전 [아이템 사용] 으로 씀
const BAG_SIZE := 3
const ITEM_ORDER := ["potion", "shield", "dice", "bear_trap", "conch", "oxygen", "net"]   ## 순간이동 두루마리는 뺌 (2026-12-03)
const ITEMS := {
	"potion": {"short": "Heal +1 heart", "when": "Before your roll", "price": 10, "title": "POTION", "text": "Use it to get back 1 heart (up to the max of 3). Handy right before a kraken strike."},
	"shield": {"short": "Blocks the next hit", "when": "Before your roll", "price": 5, "title": "BARNACLE SHIELD", "text": "Raise a barnacle shield that blocks the next hit of any kind (tentacles, harpoons, cannons, traps). Breaks after one block."},
	"dice": {"short": "Roll an extra 1-3", "when": "Before your roll", "price": 7, "title": "EXTRA DIE", "text": "Roll an extra 1-3 die this turn and add it to your move. Good for reaching a shop, pearl clam or safe space."},
	"scroll": {"short": "Warp to any space", "when": "Before your roll", "price": 20, "title": "TELEPORT SCROLL", "text": "Use it to jump to any space right away. You can't roll the dice that turn."},
	"conch": {"short": "Find & disarm a trap", "when": "Before your roll", "price": 3, "title": "TRAP-FINDER CONCH", "text": "Blow the conch to reveal every hidden bear trap for a moment, then disarm one of your choice."},
	"oxygen": {"short": "Survive one fatal hit", "when": "Automatic (keep in bag)", "price": 15, "title": "OXYGEN TANK", "text": "Works on its own while it sits in your bag. When you would lose your last heart, you stay at 1 heart instead and the tank is used up."},
	"bear_trap": {"short": "Hidden trap: -1 heart & skip", "when": "Before your roll", "price": 8, "title": "BEAR TRAP", "text": "Secretly hide a trap on any space (only you can see it). Whoever stops on it loses 1 heart and misses a turn. In 2v2 it never catches your teammate."},
	"net": {"short": "Target rolls only 1-3", "when": "Before your roll", "price": 8, "title": "FISHING NET", "text": "Throw a net over a rival. Their next roll is only 1-3, so they can't run far from danger."},
	# ── 경매에서만 나오는 특수 아이템 (price = CPU 가 매기는 값어치) ──
	"golden_dice": {"short": "Pick your own roll", "when": "Before your roll", "price": 12, "auction": true, "title": "GOLDEN DIE", "text": "Use it to pick your own roll (1-6) this turn."},
	"diving_bell": {"short": "Untouchable for a turn", "when": "Before your roll", "price": 18, "auction": true, "title": "DIVING BELL", "text": "Use it to hide in a diving bell. Nothing can hurt you until your next turn."},
	"kraken_horn": {"short": "Tentacle strike on a player", "when": "Before your roll", "price": 15, "auction": true, "title": "KRAKEN HORN", "text": "Use it to call a tentacle down on a player's space right now. Everyone standing there loses 1 heart."},
	"mermaid_tear": {"short": "Heal +2 hearts", "when": "Before your roll", "price": 16, "auction": true, "title": "MERMAID'S TEAR", "text": "Use it to get back 2 hearts."},
	"pirate_hook": {"short": "Steal an item (or 8 coins)", "when": "Before your roll", "price": 10, "auction": true, "title": "PIRATE HOOK", "text": "Use it to steal a random item from a player's bag. If their bag is empty, steal 8 coins instead."},
}
## 경매 칸: 올라오는 특수 아이템 (무작위 하나)
const AUCTION_ITEMS := ["golden_dice", "diving_bell", "kraken_horn", "mermaid_tear", "pirate_hook"]
## 진주 조개 칸: 처음 · 열린 뒤 다시 쌓이는 진주 값, 라운드마다 늘어나는 값, 최대
const PEARL_START := 4
const PEARL_GROW := 2
const PEARL_MAX := 40
const HOOK_COINS := 8
const MINIGAME_WIN_HEAL := 0        ## 미니게임 1등 하트 회복 없음

## 찬스 카드 (weight 가 클수록 자주 나옴)
const CARDS := [
	{"id": "coins5", "weight": 22, "title": "+5 COINS", "text": "Get 5 coins."},
	{"id": "coins10", "weight": 12, "title": "+10 COINS", "text": "Get 10 coins."},
	{"id": "roll_again", "weight": 12, "title": "ROLL AGAIN", "text": "Roll the dice one more time, right now!"},
	{"id": "lucky_spaces", "weight": 10, "title": "LUCKY SPACES", "text": "Lucky spaces (+5 coins) cover about a third of the board for 3 rounds!"},
	{"id": "trap_spaces", "weight": 10, "title": "COIN TRAPS", "text": "Trap spaces (-5 coins) cover about a third of the board for 3 rounds!"},
	{"id": "pickpocket", "weight": 12, "title": "PICKPOCKET", "text": "Take 5 coins from a player of your choice."},
	{"id": "warp", "weight": 4, "title": "WARP", "text": "Warp to any space you like!"},
	{"id": "heal", "weight": 8, "survival": true, "title": "SEA MEDIC", "text": "Get back 1 heart."},
	{"id": "shield", "weight": 8, "survival": true, "title": "BARNACLE SHIELD", "text": "Blocks the next hit you take."},
	{"id": "harpoon", "weight": 3, "survival": true, "title": "HARPOON", "text": "Throw a harpoon at a player of your choice. A hit costs them 1 heart."},
	{"id": "trap", "weight": 7, "survival": true, "title": "BEAR TRAP", "text": "Secretly hide 3 traps on any spaces. Whoever stops on one loses 1 heart and misses a turn."},
	{"id": "vampire", "weight": 6, "survival": true, "title": "VAMPIRE JELLY", "text": "Steal 1 heart from a player of your choice. Useless if your hearts are full."},
	{"id": "bait", "weight": 6, "survival": true, "title": "KRAKEN BAIT", "text": "The kraken will strike next to a player of your choice!"},
	# ── 해변 레이스 전용 (race) ──
	{"id": "big_wave", "weight": 12, "race": true, "title": "BIG WAVE", "text": "Send a wave at a player of your choice. They get washed 3 spaces back."},
	{"id": "snare", "weight": 9, "race": true, "title": "ROPE SNARE", "text": "Tie up a player of your choice. Their next roll is only 1-3."},
	{"id": "tailwind", "weight": 10, "race": true, "title": "TAILWIND", "text": "A strong wind at your back. Move 3 spaces forward right now!"},
	{"id": "swap", "weight": 4, "race": true, "title": "TIDE SWAP", "text": "Swap places with the player of your choice."},
	{"id": "treasure", "weight": 3, "race": true, "title": "TREASURE CHEST", "text": "You dig up a buried chest. Get 15 coins!"},
	{"id": "gull_ride", "weight": 5, "race": true, "title": "GULL RIDE", "text": "If you're in last place, a gull flies you to right behind the leader. Otherwise it drops you 3 coins."},
	{"id": "ebb", "weight": 6, "race": true, "title": "EBB TIDE", "text": "The tide pulls you out. Go 3 spaces back."},
	{"id": "typhoon", "weight": 2, "race": true, "title": "TYPHOON", "text": "Everyone still racing gets blown to someone else's spot!"},
]
## 해변 레이스 찬스 카드 덱: 카드 → 나오는 비율 (합 100). 내게 좋은 카드 · 상대를 방해하는 카드 · 나쁜 카드를 섞음
const RACE_DECK := {
	"coins5": 15, "coins10": 8, "treasure": 3,          # 동전
	"roll_again": 10, "tailwind": 10, "gull_ride": 5,   # 앞으로
	"big_wave": 10, "snare": 7, "pickpocket": 9, "swap": 3,   # 상대 방해
	"ebb": 6, "typhoon": 2,                             # 나쁜 카드 · 난장판
	"lucky_spaces": 6, "trap_spaces": 6,                # 판 바꾸기 (3 라운드)
}
## 해변 레이스에서 쓰는 보통 카드 (나머지는 하트 · 크라켄 · 순간이동이라 빠짐)
const RACE_COMMON_CARDS := ["coins5", "coins10", "roll_again", "lucky_spaces", "trap_spaces", "pickpocket"]
## 생존전에서 빠지는 카드 (트로피용)
const TROPHY_CARDS := ["trophy_minigame", "trophy_thief"]


static func card(id: String) -> Dictionary:
	for c in CARDS:
		if c["id"] == id:
			return c
	return CARDS[0]


static func random_card(rng: RandomNumberGenerator, survival: bool = false, race: bool = false) -> Dictionary:
	var deck := []
	if race:
		var tot := 0
		for id in RACE_DECK:
			tot += int(RACE_DECK[id])
		var pick := rng.randi_range(1, tot)
		for id in RACE_DECK:
			pick -= int(RACE_DECK[id])
			if pick <= 0:
				return card(id)
	for c in CARDS:
		if c.get("race", false):
			continue
		if survival and c["id"] in TROPHY_CARDS:
			continue
		if not survival and c.get("survival", false):
			continue
		deck.append(c)
	var total := 0
	for c in deck:
		total += int(c["weight"])
	var r := rng.randi_range(1, total)
	for c in deck:
		r -= int(c["weight"])
		if r <= 0:
			return c
	return deck[0]


## r 라운드 기준 크라켄 차례 간격 (8 라운드부터 2, 15 라운드부터 1)
static func kraken_every(r: int) -> int:
	if r >= int(KRAKEN_RAGE_ROUNDS[1]):
		return 1
	if r >= int(KRAKEN_RAGE_ROUNDS[0]):
		return 2
	return KRAKEN_ATTACK_EVERY
