extends RefCounted
## 온라인에서 받은 위치를 부드럽게 보여 주는 도구.
## 받은 자리로 그때그때 따라가면 (소식이 1초에 몇 번뿐이고 도착 간격도 들쭉날쭉해서) 뚝뚝 끊겨 보임.
## 그래서 받은 자리를 시각과 함께 쌓아 두고, 아주 조금(보통 0.05~0.15초) 늦은 시점을 이어서 보여 줌 → 매 프레임 매끈하게 움직임.
##   push(보낸 시각 ms, [값 …])    값은 숫자 또는 Vector3
##   at()                         지금 보여 줄 값들 (아직 없으면 [])
##
## 보여 주는 시점(_play)은 게임 시간(delta)만큼 앞으로만 흐름. 인터넷이 출렁여서 늦은 정도를 바꿔야 할 때도
## 조금 빠르게 / 느리게 흐르게 할 뿐, 시점을 확 옮기지 않음 (옮기면 말이 뒤로 갔다 앞으로 튀며 부들부들 떨림).

var ang := -1            ## 이 번호의 값은 각도 (가까운 쪽으로 돌게)
var snap := 4.0          ## Vector3 · 첫 값이 한 번에 이보다 멀리 뛰면 순간이동으로 봄

const SLOWEST := 0.72    ## 밀렸을 때 가장 느리게
const FASTEST := 1.3     ## 따라잡을 때 가장 빠르게
const LOST := 450.0      ## 이보다 크게 어긋나면(로딩 등) 그냥 그 시점으로

var _buf: Array = []     ## [ts, 값들]
var _off := INF          ## 내 시계 - 보낸 쪽 시계 (가장 빨리 온 것 기준)
var _jit := 0.0          ## 도착이 들쭉날쭉한 정도
var _gap := 50.0         ## 보내는 간격
var _play := -INF        ## 지금 보여 주는 시점 (보낸 쪽 시계)
var _frame := -1

static var test_now := -1.0      ## 시험용 시계 (tools 점검)
static var test_dt := 0.0


func _now() -> float:
	return test_now if test_now >= 0.0 else Time.get_ticks_usec() / 1000.0


func push(ts: int, v: Array) -> void:
	var now := _now()
	if not _buf.is_empty() and ts <= int(_buf[-1][0]):
		return
	var off := now - float(ts)
	if _off == INF or off < _off:
		_off = off
	else:
		_off += minf(off - _off, 0.3)          # 시계가 조금씩 어긋나거나 길이 바뀐 것도 천천히 따라감
	_jit = maxf(off - _off, _jit * 0.97)
	if not _buf.is_empty():
		_gap = lerpf(_gap, clampf(float(ts) - float(_buf[-1][0]), 10.0, 200.0), 0.1)
	_buf.append([ts, v])
	if _buf.size() > 32:
		_buf.pop_front()


## 한 프레임에 한 번만 시점을 앞으로
func _advance() -> void:
	var f := Engine.get_process_frames()
	if test_now < 0.0:
		if f == _frame:
			return
		_frame = f
	var dt := test_dt if test_now >= 0.0 else (Engine.get_main_loop() as SceneTree).root.get_process_delta_time() * 1000.0
	var want := clampf(_gap * 1.3 + _jit + 8.0, 35.0, 300.0)
	var goal := _now() - _off - want
	if _play == -INF or absf(goal - _play) > LOST:
		_play = goal
		return
	var err := goal - (_play + dt)
	_play += clampf(dt + err * minf(dt * 0.004, 0.3), dt * SLOWEST, dt * FASTEST)


func at() -> Array:
	if _buf.is_empty():
		return []
	_advance()
	var t := _play
	while _buf.size() > 2 and float(_buf[1][0]) <= t:
		_buf.pop_front()
	var a: Array = _buf[0]
	if _buf.size() == 1 or t <= float(a[0]):
		return a[1]
	var b: Array = _buf[1]
	var span := maxf(float(b[0]) - float(a[0]), 1.0)
	return _mix(a[1], b[1], clampf((t - float(a[0])) / span, 0.0, 1.0 + minf(60.0 / span, 1.2)))      # 다음 소식이 늦으면 가던 대로 아주 잠깐만 더


func _mix(a: Array, b: Array, f: float) -> Array:
	var x = a[0]
	if (x is Vector3 and (x as Vector3).distance_to(b[0]) > snap) or (not x is Vector3 and absf(float(b[0]) - float(x)) > snap):
		return b if f >= 0.5 else a
	var out := []
	for i in mini(a.size(), b.size()):
		if i == ang:
			out.append(lerp_angle(float(a[i]), float(b[i]), minf(f, 1.0)))
		elif a[i] is Vector3:
			out.append((a[i] as Vector3).lerp(b[i], f))
		else:
			out.append(lerpf(float(a[i]), float(b[i]), f))
	return out
