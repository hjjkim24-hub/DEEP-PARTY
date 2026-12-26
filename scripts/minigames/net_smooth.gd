extends RefCounted
## 온라인에서 받은 위치를 부드럽게 보여 주는 도구.
## 받은 자리로 그때그때 따라가면 (소식이 1초에 몇 번뿐이고 도착 간격도 들쭉날쭉해서) 뚝뚝 끊겨 보임.
## 그래서 받은 자리를 시각과 함께 쌓아 두고, 아주 조금(보통 0.05~0.15초) 늦은 시점을 이어서 보여 줌 → 매 프레임 매끈하게 움직임.
##   push(보낸 시각 ms, [값 …])    값은 숫자 또는 Vector3
##   at()                         지금 보여 줄 값들 (아직 없으면 [])

var ang := -1            ## 이 번호의 값은 각도 (가까운 쪽으로 돌게)
var snap := 4.0          ## Vector3 · 첫 값이 한 번에 이보다 멀리 뛰면 순간이동으로 봄

var _buf: Array = []     ## [ts, 값들]
var _off := INF          ## 내 시계 - 보낸 쪽 시계 (가장 빨리 온 것 기준)
var _jit := 0.0          ## 도착이 들쭉날쭉한 정도
var _gap := 50.0         ## 보내는 간격
var _delay := -1.0
var _last_t := 0


func push(ts: int, v: Array) -> void:
	var now := float(Time.get_ticks_msec())
	if not _buf.is_empty() and ts <= int(_buf[-1][0]):
		return
	var off := now - float(ts)
	if _off == INF or off < _off:
		_off = off
	else:
		_off += minf(off - _off, 0.3)          # 시계가 조금씩 어긋나거나 길이 바뀐 것도 천천히 따라감
	_jit = maxf(off - _off, _jit * 0.96)
	if not _buf.is_empty():
		_gap = lerpf(_gap, clampf(float(ts) - float(_buf[-1][0]), 10.0, 200.0), 0.1)
	_buf.append([ts, v])
	if _buf.size() > 24:
		_buf.pop_front()


func at() -> Array:
	if _buf.is_empty():
		return []
	var now := Time.get_ticks_msec()
	var want := clampf(_gap * 1.3 + _jit + 8.0, 35.0, 260.0)
	var dt := clampf((now - _last_t) / 1000.0, 0.0, 0.1)
	_last_t = now
	_delay = want if _delay < 0.0 else lerpf(_delay, want, 1.0 - exp(-dt * (6.0 if want > _delay else 0.8)))
	var t := float(now) - _off - _delay
	while _buf.size() > 2 and float(_buf[1][0]) <= t:
		_buf.pop_front()
	var a: Array = _buf[0]
	if _buf.size() == 1 or t <= float(a[0]):
		return a[1]
	var b: Array = _buf[1]
	var span := maxf(float(b[0]) - float(a[0]), 1.0)
	return _mix(a[1], b[1], clampf((t - float(a[0])) / span, 0.0, 1.0 + minf(90.0 / span, 1.5)))      # 다음 소식이 늦으면 가던 대로 아주 잠깐만 더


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
