extends RefCounted

# A fixed, fictional campaign epoch: the proleptic Gregorian date
# 1403-02-21 (Monday). The year itself is deliberately not shown in the
# placeholder HUD. Calendar progression is the run clock, never wall time.
const START := {"year": 1403, "month": 2, "day": 21, "hour": 0, "minute": 0, "second": 0}
const MINUTES_PER_DAY := 1440.
const SECONDS_PER_DAY := 86400
const WEEKDAYS := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

static func day_index(minutes: float) -> int:
	return maxi(0, floori(minutes / MINUTES_PER_DAY)) if is_finite(minutes) else 0

static func date(minutes: float) -> Dictionary:
	var day := day_index(minutes)
	var epoch := Time.get_unix_time_from_datetime_dict(START)
	return Time.get_datetime_dict_from_unix_time(epoch + day * SECONDS_PER_DAY)

static func label(minutes: float) -> String:
	var value := date(minutes)
	return "Day %d   |   %s, %d %s" % [day_index(minutes) + 1, WEEKDAYS[value.weekday], value.day, MONTHS[value.month - 1]]
