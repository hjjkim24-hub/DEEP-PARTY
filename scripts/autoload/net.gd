extends Node
## 온라인 (방 코드). 방장 PC ↔ 친구 PC 가 메시지를 주고받음.
##   Net.host_room()            방 만들기 → hosted(code)
##   Net.join_room("KRK7Q")     방 참가 → joined(code, my_id) / failed("no_room" | "full" | "connect")
##   Net.send_to(id, d) · Net.broadcast(d) · Net.to_host(d)   꼭 · 보낸 순서대로 도착 → 받는 쪽 message(from, d)
##   Net.state_all(d) · Net.state_to_host(d)                  자주 보내는 위치 같은 것. 늦은 건 버리고 최신만 도착
##   Net.leave()
## 게임 진행은 방장 PC가 하고, 친구 PC는 조작을 보내고 결과를 받아 보여줘요.
##
## 길이 두 개:
##   1) 중계 서버(server/relay.js) — 방 코드로 만나는 곳. 멀리 돌아가서 느림 (늘 연결되어 있음)
##   2) 직접 연결 — 방에 들어오면 두 PC 가 서로의 주소를 중계 서버로 알려 주고 UDP 로 바로 이어짐. 훨씬 빠름
##      공유기가 막으면 이어지지 않는데, 그땐 알아서 1) 로만 보냄. 도중에 끊겨도 1) 로 이어서 보냄
##   꼭 가야 하는 소식엔 번호(q)가 붙어서 어느 길로 와도 순서대로 한 번씩만 전해짐.
##
## 서버 주소: 아래 SERVER_URL (서버를 올린 뒤 그 주소로 바꿔 주세요, wss://…)
##   테스트용으로 바꾸려면 환경변수 DEEP_PARTY_SERVER 또는 user://server_url.txt 한 줄

signal hosted(code: String)
signal joined(code: String, my_id: int)
signal peer_joined(id: int, pname: String)
signal peer_left(id: int)
signal message(from: int, d: Dictionary)
signal chatted(from: int, d: Dictionary)   ## 채팅 글 (화면을 바꾸는 중에도 바로 전함)
signal failed(reason: String)
signal waking                ## 서버가 자고 있거나 바빠서 다시 두드리는 중
signal room_closed
signal disconnected

const BUILD: String = preload("res://scripts/autoload/build_id.gd").ID
const SERVER_URL := "wss://deep-party.onrender.com"
const CONNECT_TIMEOUT := 25.0      ## 한 번 두드리고 기다리는 시간
const CONNECT_GIVE_UP := 80000    ## 이만큼(ms) 다시 시도해도 안 되면 포기. 무료 서버는 자고 있으면 깨는 데 1분쯤 걸림

var typing := false      ## 채팅을 쓰는 중 (눌린 키를 직접 읽는 곳은 이때 멈춤)
var menu_open := false   ## ESC 메뉴를 보는 중 (온라인에서는 게임이 안 멈추니, 그동안 조작만 막음)
var role := ""          ## "" 오프라인, "host" 방장, "guest" 손님
var code := ""
var my_id := -1
var last_code := ""      ## 마지막으로 들어갔던 방 (끊긴 뒤 다시 들어갈 때)
var peers := {}          ## 방장 쪽: 손님 id → 이름

var _ws: WebSocketPeer
var _first := {}         ## 연결되자마자 보낼 첫 글 (host / join)
var _open := false
var _connect_t := 0.0
var _try_t0 := 0         ## 처음 두드린 때
var _retry_at := 0       ## 다시 두드릴 때 (0 = 두드리는 중)
var _ping_t := 0.0

## 화면을 바꾸는 동안 받은 소식을 모아 뒀다가 새 화면이 준비되면 차례대로 전해 줌
## (다음 맵을 불러오는 몇 초 사이에 온 방장 소식이 사라지면 서로 어긋남)
var hold := false:
	set(v):
		hold = v
		while not hold and not _held.is_empty():      # 전해 주는 도중 또 화면을 바꾸면 남은 건 다시 모아 둠
			(_held.pop_front() as Callable).call()
var _held: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # 게임이 멈춰 있어도 소식은 계속 주고받음


func server_url() -> String:
	var env := OS.get_environment("DEEP_PARTY_SERVER")
	if env != "":
		return env
	if FileAccess.file_exists("user://server_url.txt"):
		var s := FileAccess.get_file_as_string("user://server_url.txt").strip_edges()
		if s != "":
			return s
	return SERVER_URL


func is_online() -> bool:
	return role != ""


func is_host() -> bool:
	return role == "host"


func is_guest() -> bool:
	return role == "guest"


func host_room(pname: String = "Host") -> void:
	_start({"t": "host", "name": pname})
	if _ws:
		role = "host"


func join_room(room_code: String, pname: String = "Player") -> void:
	_start({"t": "join", "code": room_code.strip_edges().to_upper(), "name": pname})
	if _ws:
		role = "guest"


func leave() -> void:
	if _ws and _open:
		_raw({"t": "leave"})
		_ws.close()
	_reset()


# ── 보내기 ───────────────────────────────────────────────────
func send_to(id: int, d: Dictionary) -> void:
	if _links.has(id):
		_rel(id, {"m": d})
	else:
		_raw({"t": "msg", "to": id, "d": d})


## 번호 없이 그대로 (옛 버전 게임도 알아듣게)
func send_plain(id: int, d: Dictionary) -> void:
	_raw({"t": "msg", "to": id, "d": d})


## 나 빼고 모두에게. 손님은 방장에게만 보내고, 방장이 다른 손님들에게 전해 줌
func broadcast(d: Dictionary) -> void:
	if role == "guest":
		_rel(0, {"m": d, "fw": 1})
		return
	for id in _links:
		_rel(int(id), {"m": d})


## 손님 → 방장
func to_host(d: Dictionary) -> void:
	send_to(0, d)


## 방장 → 손님 모두: 지금 상태 (잃어버려도 되는 것 · 최신만)
func state_all(d: Dictionary) -> void:
	for id in _links:
		_state(int(id), d)


## 손님 → 방장: 지금 상태
func state_to_host(d: Dictionary) -> void:
	_state(0, d)


## 지금 연결 상태 {direct: 직접 연결인지, ms: 왕복 시간 (-1 = 아직 모름)}. 손님이 여럿이면 가장 느린 쪽
func quality() -> Dictionary:
	var out := {"direct": true, "ms": -1}
	for id in _links:
		var L: Link = _links[id]
		if not L.up:
			out["direct"] = false
		out["ms"] = maxi(int(out["ms"]), int(L.rtt if L.up else L.relay_rtt))
	return out


## 맵을 불러오기 시작할 때: 느린 PC 는 몇십 초 대답이 없을 수 있음
func be_patient() -> void:
	_slow_until = Time.get_ticks_msec() + 90000


## 방장: 이 손님을 내보냄 (소리 없이 사라진 사람 · 다시 들어온 사람의 옛 연결). 서버에서도 자리를 비워 줌
func kick(id: int) -> void:
	_ghosts[id] = 0
	_raw({"t": "kick", "id": id})
	_links.erase(id)
	peers.erase(id)


## 그 상대에게서 소식이 끊긴 지 얼마나 됐는지 (ms)
func silent_ms(id: int) -> int:
	var L: Link = _links.get(id)
	return Time.get_ticks_msec() - L.heard if L else 0


func silent_limit() -> int:
	return SILENT_LOAD_MS if Time.get_ticks_msec() < _slow_until else SILENT_MS


func _check_silent(now: int) -> void:
	var gap := now - _seen_at if _seen_at > 0 else 0
	_seen_at = now
	if gap > 700:      # 내 PC 가 잠깐 멈췄음 → 그동안 못 들은 건 당연함
		for id in _links:
			(_links[id] as Link).heard += gap
	if hold:
		return
	for id in _links.keys():
		var L: Link = _links.get(id)
		if L == null or now - L.heard < silent_limit():
			continue
		if OS.is_debug_build():
			print("NETGONE %d silent for %d ms" % [int(id), now - L.heard])
		if role == "host":
			_ghosts[int(id)] = 0
			_raw({"t": "kick", "id": int(id)})
		_drop_peer(int(id))


# ── 상대 한 명과의 연결 ───────────────────────────────────────
class Link:
	var id := 0
	# 꼭 가야 하는 소식
	var out_q := 0                 ## 마지막으로 보낸 번호
	var in_q := 0                  ## 차례대로 전해 준 마지막 번호
	var in_buf := {}               ## 먼저 도착한 뒷번호들
	var gap_t := 0                 ## 빈 번호를 기다리기 시작한 때
	var unacked: Array = []        ## 직접 보냈는데 아직 받았다는 답이 없는 것 [번호, 자료, 처음 보낸 때, 마지막 보낸 때, env]
	# 상태 (최신만)
	var st_out := 0
	var st_in := {}                ## 종류 → 마지막 번호
	var st_wait := {}              ## 종류 → 아직 앞 소식이 안 와서 기다리는 상태
	var st_relay_t := {}           ## 종류 → 중계로 마지막에 보낸 때
	# 직접 연결
	var cands: Array = []          ## 두드려 볼 주소들 [ip, port]
	var cand_t := 0                ## 주소를 받은 때
	var addr: Array = []           ## 실제로 답이 온 주소
	var up := false
	var got_t := 0                 ## 마지막으로 직접 들은 때 (0 = 없음)
	var hb_t := 0                  ## 마지막으로 두드린 때
	var peer_ms := 0               ## 상대가 보낸 시각 (되돌려 줘서 왕복 시간을 잼)
	var peer_at := 0
	var rtt := 80.0
	var relay_rtt := -1.0
	var need_ack := false
	var parts := ""                ## 잘려 온 큰 소식을 이어 붙이는 중
	var heard := Time.get_ticks_msec()      ## 어느 길로든 마지막으로 소식을 들은 때


const MAGIC := 0xD7
const T_BEAT := 1
const T_REL := 2
const T_STATE := 3
const MAX_REL := 1150            ## 이보다 큰 소식은 중계로 (쪼개진 UDP 를 막는 공유기가 있음)
const PART := 1000               ## 큰 소식을 자르는 크기
const MAX_STATE := 3000
const RELAY_STATE_MS := 62       ## 중계로는 상태를 초당 15번쯤만
const DOWN_MS := 4000
const LOST_MS := 25000
## 이만큼(ms) 아무 소식도 없으면 사라진 것으로 봄. 와이파이가 뚝 끊기거나 노트북이 잠들면 서버도 한참(길면 15분) 모르고 있어서,
## 우리가 직접 알아채지 않으면 그 사람 차례에서 모두가 멈춤
const SILENT_MS := 30000
const SILENT_LOAD_MS := 75000    ## 맵을 불러오는 동안은 느린 PC 를 더 기다려 줌
const STUN := [["stun.l.google.com", 19302], ["stun.cloudflare.com", 3478], ["stun1.l.google.com", 19302]]

var _links := {}                 ## id → Link (방장: 손님마다 · 손님: 방장 0 하나)
var _udp: PacketPeerUDP
var _udp_port := 0
var _tok := 0                    ## 방마다 다른 암호 숫자 (모르는 곳에서 온 건 버림). 방장이 정함
var _pub: Array = []             ## 밖에서 보이는 내 주소 [ip, port]
var _stun_ids: Array = []
var _stun_ip := {}
var _stun_t := 0
var _stun_n := 0
var _stun_key := PackedByteArray()
var _told := ""                  ## 마지막으로 알려 준 내 주소들
var _relay_dead := false         ## 중계는 끊겼지만 직접 연결로 계속하는 중
var _hb_t := 0
var _seen_at := 0                ## 지난 프레임 때 (내 PC 가 멈췄던 시간은 상대 탓으로 치지 않게)
var _slow_until := 0             ## 이때까지는 더 오래 기다려 줌 (맵 불러오는 중)
var _ghosts := {}                ## 방장: 사라져서 내보낸 손님 id → 마지막으로 알려 준 때


func _new_link(id: int) -> void:
	var L := Link.new()
	L.id = id
	_links[id] = L


## 꼭 · 순서대로
func _rel(id: int, env: Dictionary) -> void:
	var L: Link = _links.get(id)
	if L == null:
		return
	if L.up and _udp and not env.has("pt"):
		# 큰 소식(차례 끝 상태 등)은 잘라서 직접 보냄. 전에는 서버로만 보내서, 서버가 꺼지면 사라지고 모두 멈췄음
		var whole := JSON.stringify(env)
		if whole.to_utf8_buffer().size() > MAX_REL - 24:
			var b64 := Marshalls.utf8_to_base64(whole)
			var n := ceili(b64.length() / float(PART))
			for i in n:
				_rel(id, {"pt": [i, n], "b": b64.substr(i * PART, PART)})
			return
	L.out_q += 1
	env["q"] = L.out_q
	if L.up and _udp:
		var raw := JSON.stringify(env).to_utf8_buffer()
		var now := Time.get_ticks_msec()
		var pk := _packet(T_REL)
		pk.append_array(raw)
		_udp_send(L, pk)
		L.unacked.append([L.out_q, pk, now, now, env, false])
		return
	_relay(id, env)


## 최신만
func _state(id: int, d: Dictionary) -> void:
	var L: Link = _links.get(id)
	if L == null:
		return
	var kind := String(d.get("k", ""))
	var now := Time.get_ticks_msec()
	if not (L.up and _udp) and now - int(L.st_relay_t.get(kind, -1000)) < RELAY_STATE_MS:
		return
	L.st_out += 1
	var raw := var_to_bytes([L.st_out, L.out_q, int(_clk), d])
	if L.up and _udp and raw.size() <= MAX_STATE:
		var pk := _packet(T_STATE)
		pk.append_array(raw)
		_udp_send(L, pk)
		return
	L.st_relay_t[kind] = now
	_relay(id, {"s": Marshalls.raw_to_base64(raw)})


func _relay(id: int, env: Dictionary) -> void:
	_raw({"t": "msg", "to": id, "d": env})


# ── 받기 ─────────────────────────────────────────────────────
func _got_rel(L: Link, env: Dictionary) -> void:
	var q := int(env.get("q", 0))
	L.need_ack = true
	if q <= L.in_q or L.in_buf.has(q):
		return
	L.in_buf[q] = env
	_drain(L)


func _drain(L: Link) -> void:
	while L.in_buf.has(L.in_q + 1):
		L.in_q += 1
		var env: Dictionary = L.in_buf[L.in_q]
		L.in_buf.erase(L.in_q)
		_deliver(L, env)
		if not _links.has(L.id):
			return       # 전해 주는 동안 방을 나감
		_flush_states(L)
	L.gap_t = 0 if L.in_buf.is_empty() else (L.gap_t if L.gap_t > 0 else Time.get_ticks_msec())


func _deliver(L: Link, env: Dictionary) -> void:
	if env.has("pt"):      # 잘려 온 소식: 차례대로 오니까 이어 붙이다가 마지막 조각에서 원래 소식으로
		var pt: Array = env["pt"]
		if int(pt[0]) == 0:
			L.parts = ""
		L.parts += String(env.get("b", ""))
		if int(pt[0]) == int(pt[1]) - 1:
			var back = JSON.parse_string(Marshalls.base64_to_utf8(L.parts))
			L.parts = ""
			if typeof(back) == TYPE_DICTIONARY:
				_deliver(L, back)
		return
	var d = env.get("m")
	if typeof(d) != TYPE_DICTIONARY:
		return
	if role == "host" and env.has("fw"):      # 손님이 모두에게 보낸 것 → 다른 손님들에게도
		for id in _links:
			if int(id) != L.id:
				_rel(int(id), {"m": d, "o": L.id})
	_emit(int(env.get("o", L.id)), d)


func _emit(from: int, d: Dictionary) -> void:
	if String(d.get("k", "")) == "chat":
		chatted.emit(from, d)
	elif hold:
		_held.append(func() -> void: message.emit(from, d))
	else:
		message.emit(from, d)


func _got_state(L: Link, raw: PackedByteArray) -> void:
	var a = bytes_to_var(raw)
	if typeof(a) != TYPE_ARRAY or (a as Array).size() < 4 or typeof(a[3]) != TYPE_DICTIONARY:
		return
	var kind := String((a[3] as Dictionary).get("k", ""))
	if int(a[0]) <= int(L.st_in.get(kind, 0)):
		return
	L.st_in[kind] = int(a[0])
	L.st_wait[kind] = a
	_flush_states(L)


## 상태는 "이 소식까지 전해진 뒤"의 모습이라, 앞 소식이 아직이면 기다리고 이미 더 뒤 소식을 받았으면 버림
func _flush_states(L: Link) -> void:
	for kind in L.st_wait.keys():
		var a: Array = L.st_wait[kind]
		if int(a[1]) > L.in_q:
			continue
		L.st_wait.erase(kind)
		if int(a[1]) == L.in_q and not hold:
			var d: Dictionary = a[3]
			d["ts"] = int(a[2])
			message.emit(L.id, d)


# ── 직접 연결 (UDP) ───────────────────────────────────────────
func _direct_begin() -> void:
	if _udp or OS.get_environment("DEEP_PARTY_NODIRECT") != "":
		return
	for i in 8:
		var u := PacketPeerUDP.new()
		var port := randi_range(41000, 60000)
		if u.bind(port, "0.0.0.0") == OK:
			_udp = u
			_udp_port = port
			break
	if _udp == null:
		return
	_stun_key = PackedByteArray()
	for i in 12:
		_stun_key.append(randi() % 256)
	_stun_ids = []
	for s in STUN:
		_stun_ids.append(IP.resolve_hostname_queue_item(String(s[0]), IP.TYPE_IPV4))


func _packet(type: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(7)
	b[0] = MAGIC
	b[1] = type
	b.encode_u32(2, _tok)
	b[6] = my_id & 0xFF
	return b


func _udp_send(L: Link, pk: PackedByteArray) -> void:
	if L.addr.is_empty():
		return
	_udp_to(String(L.addr[0]), int(L.addr[1]), pk)


func _udp_to(ip: String, port: int, pk: PackedByteArray) -> void:
	if _test_drop > 0.0 and randf() < _test_drop:
		return
	if _udp.set_dest_address(ip, port) == OK:
		_udp.put_packet(pk)


var _test_drop := float(OS.get_environment("NET_DROP")) if OS.get_environment("NET_DROP") != "" else 0.0      ## 시험용: 이만큼 일부러 잃어버림


## 살아 있다는 신호 + 여기까지 받았다는 답 + 왕복 시간 재기
func _beat(L: Link) -> void:
	var now := Time.get_ticks_msec()
	var b := _packet(T_BEAT)
	b.resize(24)
	b[7] = 1 if L.got_t > 0 and now - L.got_t < 3000 else 0
	b.encode_u32(8, now & 0x7FFFFFFF)
	b.encode_u32(12, L.peer_ms)
	b.encode_u32(16, now - L.peer_at if L.peer_at > 0 else 0)
	b.encode_u32(20, L.in_q)
	L.hb_t = now
	L.need_ack = false
	if L.up:
		_udp_send(L, b)
		return
	var tried := {}
	for c in ([L.addr] if not L.addr.is_empty() else []) + L.cands:
		var key := "%s:%d" % [c[0], int(c[1])]
		if not tried.has(key):
			tried[key] = true
			_udp_to(String(c[0]), int(c[1]), b)


func _udp_poll() -> void:
	while _udp and _udp.get_available_packet_count() > 0:
		var pk := _udp.get_packet()
		var ip := _udp.get_packet_ip()
		var port := _udp.get_packet_port()
		if pk.size() >= 20 and pk[0] == 1 and pk[1] == 1:
			_stun_reply(pk)
			continue
		if pk.size() < 7 or pk[0] != MAGIC or _tok == 0 or pk.decode_u32(2) != _tok:
			continue
		var L: Link = _links.get(int(pk[6]))
		if L == null:
			continue
		var now := Time.get_ticks_msec()
		if L.addr.is_empty() or not L.up or now - L.got_t > 2000:
			L.addr = [ip, port]
		L.got_t = now
		L.heard = now
		match int(pk[1]):
			T_BEAT:
				if pk.size() < 24:
					continue
				L.peer_ms = pk.decode_u32(8)
				L.peer_at = now
				var echo := pk.decode_u32(12)
				if echo > 0:
					var r := float((now & 0x7FFFFFFF) - echo - pk.decode_u32(16))
					if r >= 0.0 and r < 5000.0:
						L.rtt = lerpf(L.rtt, r, 0.25)
				var ack := pk.decode_u32(20)
				while not L.unacked.is_empty() and int(L.unacked[0][0]) <= ack:
					L.unacked.pop_front()
				if pk[7] == 1 and not L.up:
					L.up = true
					if OS.is_debug_build():
						print("NET direct link up with %d via %s:%d" % [L.id, ip, port])
			T_REL:
				var env = JSON.parse_string(pk.slice(7).get_string_from_utf8())
				if typeof(env) == TYPE_DICTIONARY:
					_got_rel(L, env)
			T_STATE:
				_got_state(L, pk.slice(7))


func _direct_step(now: int) -> void:
	if _udp == null:
		return
	_stun_step(now)
	_udp_poll()
	if role == "":
		return       # 소식을 전해 주는 동안 방을 나감
	for id in _links.keys():
		var L: Link = _links.get(id)
		if L == null:
			continue
		if L.up and now - L.got_t > DOWN_MS:
			L.up = false
			if OS.is_debug_build():
				print("NET direct link down with %d" % L.id)
		# 답이 안 온 소식은 다시 보내고, 그래도 안 되면 중계로
		var rto := maxf(60.0, L.rtt * 1.6 + 25.0)
		var i := 0
		while i < L.unacked.size():
			var u: Array = L.unacked[i]
			if not _relay_dead and not L.up:
				_relay(L.id, u[4])
				L.unacked.remove_at(i)
				continue
			if not _relay_dead and now - int(u[2]) > 800 and not bool(u[5]):      # 오래 답이 없으면 서버로도 한 번 (직접 보내기는 답이 올 때까지 계속)
				u[5] = true
				_relay(L.id, u[4])
			if now - int(u[3]) > rto:
				u[3] = now
				_udp_send(L, u[1])
			i += 1
		var every := 300
		if not L.up:
			every = 150 if now - L.cand_t < 15000 else 1500
		if (L.need_ack and L.up) or (_tok != 0 and (not L.cands.is_empty() or not L.addr.is_empty()) and now - L.hb_t >= every):
			_beat(L)
		if _relay_dead and now - L.got_t > LOST_MS:
			_drop_peer(L.id)


## 밖에서 보이는 내 주소 알아내기 (STUN). 공유기가 길을 닫지 않게 방에 있는 동안 가끔 다시 물어봄
func _stun_step(now: int) -> void:
	var all_up := not _links.is_empty()
	for id in _links:
		if not (_links[id] as Link).up:
			all_up = false
	if now - _stun_t < (400 if _pub.is_empty() and _stun_n < 12 else (20000 if not all_up else 60000)):
		return
	_stun_t = now
	_stun_n += 1
	for i in _stun_ids.size():
		if not _stun_ip.has(i) and int(_stun_ids[i]) >= 0 and IP.get_resolve_item_status(_stun_ids[i]) == IP.RESOLVER_STATUS_DONE:
			_stun_ip[i] = IP.get_resolve_item_address(_stun_ids[i])
			IP.erase_resolve_item(_stun_ids[i])
			_stun_ids[i] = -1
	if not _stun_ip.is_empty():
		var i: int = _stun_ip.keys()[_stun_n % _stun_ip.size()]
		var b := PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42])
		b.append_array(_stun_key)
		if _udp.set_dest_address(String(_stun_ip[i]), int(STUN[i][1])) == OK:
			_udp.put_packet(b)
	_tell_addr()


func _stun_reply(pk: PackedByteArray) -> void:
	if pk.slice(8, 20) != _stun_key:
		return
	var at := 20
	while at + 4 <= pk.size():
		var type := pk[at] * 256 + pk[at + 1]
		var n := pk[at + 2] * 256 + pk[at + 3]
		if (type == 0x0020 or type == 0x0001) and n >= 8 and at + 12 <= pk.size() and pk[at + 5] == 1:
			var x := type == 0x0020
			var port := (pk[at + 6] * 256 + pk[at + 7]) ^ (0x2112 if x else 0)
			var key := [0x21, 0x12, 0xA4, 0x42] if x else [0, 0, 0, 0]
			_pub = ["%d.%d.%d.%d" % [pk[at + 8] ^ key[0], pk[at + 9] ^ key[1], pk[at + 10] ^ key[2], pk[at + 11] ^ key[3]], port]
			_tell_addr()
			return
		at += 4 + int(ceil(n / 4.0)) * 4


## 내 주소들을 상대에게 (중계 서버로)
func _tell_addr(to: int = -1) -> void:
	if _udp == null or _tok == 0 or _links.is_empty():
		return
	var a: Array = []
	if not _pub.is_empty():
		a.append(_pub)
	for ip: String in IP.get_local_addresses():
		if ip.count(".") != 3 or ip.begins_with("169.254.") or (ip.begins_with("127.") and not OS.is_debug_build()):
			continue
		if a.size() < 8:
			a.append([ip, _udp_port])
	var key := str(a)
	if to < 0 and key == _told:
		return
	_told = key
	for id in _links:
		if to < 0 or int(id) == to:
			_relay(int(id), {"x": a, "tok": _tok})


func _got_addr(L: Link, env: Dictionary) -> void:
	if role == "guest" and int(env.get("tok", 0)) != _tok:
		_tok = int(env.get("tok", 0))
		_told = ""
		_tell_addr()
	L.cands = []
	for c in env.get("x", []):
		if typeof(c) == TYPE_ARRAY and (c as Array).size() == 2 and String(c[0]).is_valid_ip_address() and int(c[1]) > 1023 and int(c[1]) < 65536:
			L.cands.append([String(c[0]), int(c[1])])
	L.cand_t = Time.get_ticks_msec()


# ── 연결 · 정리 ──────────────────────────────────────────────
func _start(first: Dictionary) -> void:
	_reset()
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	_ws.outbound_buffer_size = 1 << 20
	var err := _ws.connect_to_url(server_url())
	if err != OK:
		_fail("connect")
		return
	_first = first
	_connect_t = 0.0
	_try_t0 = Time.get_ticks_msec()


## 연결이 안 됨: 잠깐 쉬었다 다시 두드림. 오래 안 되면 포기
func _try_again() -> void:
	if Time.get_ticks_msec() - _try_t0 > CONNECT_GIVE_UP:
		_fail("connect")
		return
	_retry_at = Time.get_ticks_msec() + 4000
	waking.emit()


func _reset() -> void:
	_ws = null
	_open = false
	_first = {}
	_retry_at = 0
	role = ""
	code = ""
	my_id = -1
	peers.clear()
	_links.clear()
	if _udp:
		_udp.close()
	_udp = null
	_tok = 0
	_pub = []
	_told = ""
	for it in _stun_ids:
		if int(it) >= 0:
			IP.erase_resolve_item(int(it))
	_stun_ids = []
	_stun_ip = {}
	_stun_t = 0
	_stun_n = 0
	_relay_dead = false
	_seen_at = 0
	_slow_until = 0
	_ghosts = {}


func _fail(reason: String) -> void:
	_reset()
	failed.emit(reason)


## 직접 연결만 남은 상태에서 그 상대도 사라짐
func _drop_peer(id: int) -> void:
	_links.erase(id)
	if role == "guest":
		_reset()
		disconnected.emit()
		return
	peers.erase(id)
	peer_left.emit(id)
	if _links.is_empty() and _relay_dead:
		_reset()
		disconnected.emit()


func _raw(obj: Dictionary) -> void:
	if _ws and _open:
		_ws.send_text(JSON.stringify(obj))


## 상태에 붙여 보내는 시각. 말은 delta 만큼씩 움직이는데 진짜 시계는 프레임마다 몇 ms 씩 들쭉날쭉해서,
## 그대로 붙이면 받는 쪽에서 속도가 출렁여 보임 → delta 를 더해 가며 진짜 시계에 천천히 맞춤 (뒤로는 안 감)
var _clk := 0.0


func _step_clock(delta: float) -> void:
	var real := Time.get_ticks_usec() / 1000.0
	var next := _clk + delta * 1000.0
	var e := real - next
	next = real if e > 60.0 else next + e * 0.05
	_clk = maxf(next, _clk + 0.05)


func _process(delta: float) -> void:
	_step_clock(delta)
	if _ws == null:
		if _relay_dead:
			_direct_step(Time.get_ticks_msec())
			_check_silent(Time.get_ticks_msec())
		return
	if _retry_at > 0:
		if Time.get_ticks_msec() < _retry_at:
			return
		_retry_at = 0
		_connect_t = 0.0
		_ws = WebSocketPeer.new()
		_ws.inbound_buffer_size = 1 << 20
		_ws.outbound_buffer_size = 1 << 20
		if _ws.connect_to_url(server_url()) != OK:
			_try_again()
			return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_CONNECTING:
		_connect_t += delta
		if _connect_t > CONNECT_TIMEOUT:
			_try_again()
		return
	if st == WebSocketPeer.STATE_CLOSED:
		_on_closed()
		return
	if st != WebSocketPeer.STATE_OPEN:
		return
	if not _open:
		_open = true
		_ws.set_no_delay(true)
		if not _first.is_empty():
			_raw(_first)
			_first = {}
	_ping_t += delta
	if _ping_t > 20.0:
		_ping_t = 0.0
		_raw({"t": "ping"})
	while _ws and _ws.get_available_packet_count() > 0:
		var txt := _ws.get_packet().get_string_from_utf8()
		var m = JSON.parse_string(txt)
		if typeof(m) == TYPE_DICTIONARY:
			_handle(m)
	if role == "":
		return
	var now := Time.get_ticks_msec()
	_direct_step(now)
	if now - _hb_t > 2000:      # 중계로 돌아가는 왕복 시간
		_hb_t = now
		for id in _links:
			_relay(int(id), {"hb": now})
	for id in _links.keys():
		var L: Link = _links.get(id)
		if L and L.gap_t > 0 and now - L.gap_t > 12000:      # 영영 안 올 번호는 건너뜀 (멈춰 있는 것보다 나음)
			var ks := L.in_buf.keys()
			ks.sort()
			L.in_q = int(ks[0]) - 1
			_drain(L)
	_check_silent(now)


func _on_closed() -> void:
	if hold:
		return
	var was := _open
	var had_role := role != ""
	if not was and had_role:
		_try_again()
		return
	# 서버가 끊겨도 모두 직접 이어져 있으면 하던 게임은 계속
	if was and had_role and not _links.is_empty():
		var all_up := true
		for id in _links:
			if not (_links[id] as Link).up:
				all_up = false
		if all_up:
			_ws = null
			_open = false
			_relay_dead = true
			return
	_reset()
	if was and had_role:
		disconnected.emit()
	elif not was:
		failed.emit("connect")


## 화면을 바꾸는 중이면 나중에
func _later(c: Callable) -> void:
	if hold:
		_held.append(c)
	else:
		c.call()


func _handle(m: Dictionary) -> void:
	match String(m.get("t", "")):
		"hosted":
			code = String(m["code"])
			my_id = 0
			_tok = randi() % 0x7FFFFFFE + 1
			_direct_begin()
			hosted.emit(code)
		"joined":
			code = String(m["code"])
			last_code = code
			my_id = int(m["id"])
			_new_link(0)
			_direct_begin()
			joined.emit(code, my_id)
		"peer_join":
			var id := int(m["id"])
			_ghosts.erase(id)
			_new_link(id)
			_tell_addr(id)
			_later(func() -> void:
				peers[id] = String(m.get("name", ""))
				peer_joined.emit(id, String(m.get("name", ""))))
		"peer_left":
			var id := int(m["id"])
			_links.erase(id)
			if _ghosts.has(id):      # 이미 내보낸 사람
				_ghosts.erase(id)
				return
			_later(func() -> void:
				peers.erase(id)
				peer_left.emit(id))
		"room_closed":
			_later(func() -> void:
				_reset()
				room_closed.emit())
		"error":
			_fail(String(m.get("code", "connect")))
		"msg":
			var d = m.get("d")
			if typeof(d) != TYPE_DICTIONARY:
				return
			var from := int(m.get("from", -1))
			var L: Link = _links.get(from)
			if L == null and role == "host" and _ghosts.has(from):      # 한참 사라졌다 돌아온 사람: 이미 자동으로 진행 중이라 끝났다고 알려 줌
				if Time.get_ticks_msec() - int(_ghosts[from]) > 1000:
					_ghosts[from] = Time.get_ticks_msec()
					_relay(from, {"bye": 1})
				return
			if role == "guest" and from == 0 and (d as Dictionary).has("bye"):
				_later(func() -> void:
					_reset()
					disconnected.emit())
				return
			if L:
				L.heard = Time.get_ticks_msec()
			if L == null:
				if role == "guest" and (d as Dictionary).has("k"):
					_emit(from, d)
				return
			if (d as Dictionary).has("q"):
				_got_rel(L, d)
			elif (d as Dictionary).has("s"):
				_got_state(L, Marshalls.base64_to_raw(String(d["s"])))
			elif (d as Dictionary).has("x"):
				_got_addr(L, d)
			elif (d as Dictionary).has("hb"):
				_relay(from, {"he": d["hb"]})
			elif (d as Dictionary).has("he"):
				L.relay_rtt = float(Time.get_ticks_msec() - int(d["he"]))
			else:
				_emit(from, d)       # 옛 버전이 보낸 것
