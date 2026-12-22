extends RefCounted
## Slow, active-play recovery. The clock stops when callers pause and never
## banks recovery while healthy, dead or between hits.
const INTERVAL := 10.
const MAX_HP := 100
var elapsed := 0.
var last_hp := MAX_HP

func reset() -> void:
	elapsed = 0.
	last_hp = MAX_HP

func advance(current: int, delta: float) -> int:
	if current <= 0 or current >= MAX_HP:
		reset()
		return current
	if current < last_hp:
		elapsed = 0.
	# A long render/loading stall is not time spent actually playing.
	elapsed += clampf(delta, 0., .1)
	if elapsed + .000001 >= INTERVAL:
		current = mini(MAX_HP, current + 1)
		elapsed = maxf(0., elapsed - INTERVAL) if current < MAX_HP else 0.
	last_hp = current
	return current
