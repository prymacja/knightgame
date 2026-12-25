extends RefCounted

# A fixed, fictional campaign epoch: the proleptic Gregorian date
# 1403-02-21 (Monday). The year itself is deliberately not shown in the
# placeholder HUD. Calendar progression is the run clock, never wall time.
const START := {"year": 1403, "month": 2, "day": 21, "hour": 0, "minute": 0, "second": 0}
const MINUTES_PER_DAY := 1440.
const REST_MORNING_MINUTE := 8.*60.
const SECONDS_PER_DAY := 86400
# A temperate northern latitude. The fictional region uses local solar
# time, without civil time zones or daylight-saving clock jumps.
const LATITUDE:=50.0
const OBLIQUITY:=23.44
const SYNODIC_DAYS:=29.530588853
# Mean lunar phase, anchored to the observed 2000-01-06 new moon.
const NEW_MOON_EPOCH:=947182440.0
static var _solar_day:=-1
static var _solar_bounds:=Vector2(360.,1080.)

const WEEKDAYS := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

static func day_index(minutes: float) -> int:
	return maxi(0, floori(minutes / MINUTES_PER_DAY)) if is_finite(minutes) else 0

# Sleeping always skips to the following calendar day at 08:00, even
# when the current local time is already before 08:00. New runs still
# begin at their original configured campaign start time.
static func next_rest_morning(minutes:float)->float:
	return float(day_index(minutes)+1)*MINUTES_PER_DAY+REST_MORNING_MINUTE
static func date(minutes: float) -> Dictionary:
	var day := day_index(minutes)
	var epoch := Time.get_unix_time_from_datetime_dict(START)
	return Time.get_datetime_dict_from_unix_time(epoch + day * SECONDS_PER_DAY)

static func hour_label(minutes:float)->String:
	var hour:=floori(fposmod(minutes,MINUTES_PER_DAY)/60.) if is_finite(minutes) else 0
	return "%d %s"%[12 if hour%12==0 else hour%12,"AM" if hour<12 else "PM"]

# Compact right-corner date for surface maps; the camp's single line
# keeps its separate established composition.
static func surface_label(minutes:float)->String:
	var value:=date(minutes)
	return "Day %d   |   %s\n%s, %d %s"%[day_index(minutes)+1,hour_label(minutes),WEEKDAYS[value.weekday],value.day,MONTHS[value.month-1]]

static func label(minutes: float) -> String:
	var value := date(minutes)
	return "Day %d   |   %s, %d %s   |   %s" % [day_index(minutes) + 1, WEEKDAYS[value.weekday], value.day, MONTHS[value.month - 1],hour_label(minutes)]

# Approximate geometric sunrise and sunset in minutes of local solar time.
# Use the actual Gregorian day of year, including leap days. Symmetry about
# noon avoids a civil-time DST discontinuity. Cache by campaign day.
static func solar_bounds(minutes:float)->Vector2:
	var index:=day_index(minutes)
	if index==_solar_day:return _solar_bounds
	var value:=date(minutes)
	var january:float=Time.get_unix_time_from_datetime_dict({"year":value.year,"month":1,"day":1})
	var tomorrow:float=Time.get_unix_time_from_datetime_dict({"year":value.year+1,"month":1,"day":1})
	var current:float=Time.get_unix_time_from_datetime_dict({"year":value.year,"month":value.month,"day":value.day})
	var day_of_year:float=(current-january)/SECONDS_PER_DAY+1.
	var days_in_year:float=(tomorrow-january)/SECONDS_PER_DAY
	var declination:=deg_to_rad(OBLIQUITY)*sin(TAU*(day_of_year-80.)/days_in_year)
	var angle:=acos(clampf(-tan(deg_to_rad(LATITUDE))*tan(declination),-1.,1.))
	var half_day:=angle/PI*720.
	_solar_day=index
	_solar_bounds=Vector2(720.-half_day,720.+half_day)
	return _solar_bounds

# Map each seasonal day's daylight span to the original 06:00–18:00
# light curve, and each night half to its original duration. This keeps
# the approved lighting palette and noon/midnight exactly intact.
static func solar_minute(minutes:float)->float:
	var now:=fposmod(minutes,MINUTES_PER_DAY) if is_finite(minutes) else 720.
	var bounds:=solar_bounds(minutes)
	if now<bounds.x:return remap(now,0.,bounds.x,0.,360.)
	if now<bounds.y:return remap(now,bounds.x,bounds.y,360.,1080.)
	return remap(now,bounds.y,MINUTES_PER_DAY,1080.,MINUTES_PER_DAY)

# Inverse used to address authored lighting waypoints in a given season.
static func at_solar_minute(day:float,solar:float)->float:
	var base:=float(day_index(day))*MINUTES_PER_DAY
	var bounds:=solar_bounds(base)
	var now:=clampf(solar,0.,MINUTES_PER_DAY)
	if now<360.:return base+remap(now,0.,360.,0.,bounds.x)
	if now<1080.:return base+remap(now,360.,1080.,bounds.x,bounds.y)
	return base+remap(now,1080.,MINUTES_PER_DAY,bounds.y,MINUTES_PER_DAY)

# Fraction of the mean synodic cycle: zero is new, .25 first quarter,
# .5 full, .75 last quarter. No dependence on host wall-clock time.
static func lunar_phase(minutes:float)->float:
	var epoch:float=Time.get_unix_time_from_datetime_dict(START)
	var elapsed_minutes:=maxf(0.,minutes) if is_finite(minutes) else 0.
	return fposmod((epoch-NEW_MOON_EPOCH)/SECONDS_PER_DAY+elapsed_minutes/MINUTES_PER_DAY,SYNODIC_DAYS)/SYNODIC_DAYS
