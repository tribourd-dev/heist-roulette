class_name NetInterp
extends RefCounted
## Snapshot interpolation for things another peer moves (remote players,
## guards on clients). Each synced update is pushed with its local arrival
## time; sample() renders DELAY_MS in the past, blending between the two
## snapshots around that moment. No extrapolation: if updates stop, it holds
## the last one. A jump bigger than SNAP_DISTANCE (a respawn/teleport) snaps.

const DELAY_MS := 100.0
const SNAP_DISTANCE := 4.0
const MAX_SNAPSHOTS := 32

var _snaps: Array = []  # [t_ms, pos: Vector3, yaw: float, pitch: float], oldest first


func push(t_ms: float, pos: Vector3, yaw: float, pitch := 0.0) -> void:
	if not _snaps.is_empty() and _snaps.back()[1].distance_to(pos) > SNAP_DISTANCE:
		_snaps.clear()  # teleport: don't slide across the map
	_snaps.append([t_ms, pos, yaw, pitch])
	if _snaps.size() > MAX_SNAPSHOTS:
		_snaps.pop_front()


func size() -> int:
	return _snaps.size()


## {pos, yaw, pitch} to show at local time `now_ms`, or {} with no data yet.
func sample(now_ms: float) -> Dictionary:
	if _snaps.is_empty():
		return {}
	var t := now_ms - DELAY_MS
	if _snaps.size() == 1 or t <= _snaps[0][0]:
		return _as_dict(_snaps[0])
	for i in range(_snaps.size() - 1):
		var a: Array = _snaps[i]
		var b: Array = _snaps[i + 1]
		if t <= b[0]:
			var w := 0.0 if b[0] == a[0] else clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0)
			return {
				"pos": (a[1] as Vector3).lerp(b[1], w),
				"yaw": lerp_angle(a[2], b[2], w),
				"pitch": lerpf(a[3], b[3], w),
			}
	return _as_dict(_snaps.back())


static func _as_dict(s: Array) -> Dictionary:
	return {"pos": s[1], "yaw": s[2], "pitch": s[3]}
