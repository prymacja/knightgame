extends RefCounted
## Combustion state and native art. Both timers live on the owning actor;
## their plain values are persisted rather than saving a runtime object.
const DURATION:=4.0
const PULSE_INTERVAL:=1.0
const PLAYER_DAMAGE:=4
const ENEMY_DAMAGE:=.30
const BRAZIER_RADIUS:=200.
const EMITTER_HEIGHT:=30.
const MATERIAL_TAG:=.285
const SPARK_LIFETIME:=.85
const SPARK_BUDGET:=96
const OVERLAY_COLOR:=Color(1.,.34,.075)
const OVERLAY_PERIOD:=1.4
const OVERLAY_MARKER:=4.

# One smooth opacity cycle; the game clock freezes with the simulation.
static func overlay_alpha(clock:float)->float:
	return .625-.125*cos(TAU*clock/OVERLAY_PERIOD)

static func channel_count(small:bool,large:bool)->int:
	return 3 if small else (7 if large else 5)

static func active(actor)->bool:
	return actor.burn_remaining>0.

# Refreshing fire extends it without stacking damage sources or restarting
# the pulse cadence. The first pulse happens after one simulation second.
static func ignite(actor,duration:=DURATION)->bool:
	if not is_finite(duration) or duration<=0. or actor.hp<=0.:return false
	var newly:=not active(actor)
	if newly:actor.burn_tick=PULSE_INTERVAL
	actor.burn_remaining=maxf(actor.burn_remaining,duration)
	return newly

static func clear(actor)->void:
	actor.burn_remaining=0.
	actor.burn_tick=PULSE_INTERVAL

# Return every elapsed complete one-second pulse, including the final
# pulse exactly at finite expiry. Never bill time beyond expiry, and
# never drop a pulse when a physics tick crosses a boundary.
static func advance(actor,dt:float)->int:
	if not active(actor) or dt<=0. or not is_finite(dt):return 0
	var elapsed:=minf(actor.burn_remaining,dt)
	actor.burn_remaining=maxf(0.,actor.burn_remaining-elapsed)
	actor.burn_tick-=elapsed
	var pulses:=0
	while actor.burn_tick<=.000001:
		pulses+=1
		actor.burn_tick+=PULSE_INTERVAL
	if actor.burn_remaining<.000001:clear(actor)
	return pulses

# Recovered enemies use the original 2.5–8 HP scale. Human enemies can
# have a player-like 100-point health ledger; preserve the corresponding
# proportion rather than inflicting a visually negligible .30 raw damage.
static func enemy_damage(maximum:float)->float:
	return float(PLAYER_DAMAGE) if maximum>12. else ENEMY_DAMAGE

# Restore exactly the remaining combat time and next-pulse phase. Old
# saves and malformed values default to extinguished, never perpetual fire.
static func restore(actor,remaining:Variant,tick:Variant)->void:
	clear(actor)
	if not (remaining is float or remaining is int) or not (tick is float or tick is int):return
	if not is_finite(float(remaining)) or not is_finite(float(tick)):return
	actor.burn_remaining=clampf(float(remaining),0.,60.)
	if actor.burn_remaining>0.:actor.burn_tick=clampf(float(tick),.000001,PULSE_INTERVAL)

# Authored asymmetric bursts at the native two-world-unit pixel pitch.
# The warm core clings to the skin/cloth while the tongue extends and
# breaks into one-texel embers. No outlines, interpolation or scaled art.
const PALETTE:={"r":Color("8c3424"),"o":Color("d85c29"),"g":Color("f6a83c"),"w":Color("ffe2a0"),"W":Color("fff2ce")}
const CELL:=Vector2i(7,9)
const SMALL_CELL:=Vector2i(5,7)
const BURSTS:=[
	[".......",".......",".......",".......","...o...","..rgo..","..gwg..",".ogWgo.","..rro.."],
	[".......",".......",".......","...r...","...o.r.","..ogor.",".ogwg..",".ggWgo.","..rro.."],
	["...r...","..oo...","...go..","..ogo..",".rggor.",".ogwgo.",".gwWgo.","..ggo..","...r..."],
	["....r..","...ro..","...go..","..ogo..",".rggor.",".ogwgo.","..gWgo.",".oggr..","..rr..."],
	[".......",".r.....",".o..r..","..ro...","..ogo..","..ggor.",".ogwgo.","..ggr..","..rr..."],
	[".......",".......",".......","..r....","...o...","..rog..","..ggo..","..rr...","......."]
]
const SMALL_BURSTS:=[
	[".....",".....",".....","..o..",".ogo.",".gWg.","..r.."],
	[".....",".....","..r..",".ogo.",".gwg.",".gWg.","..r.."],
	["..r..","..o..",".ogo.",".ggor",".gWg.",".ogo.","..r.."],
	["...r.","..ro.","..go.",".oggo",".gwg.",".ogo.","..r.."],
	[".....",".r...","..o..",".ogor",".ggg.","..go.","..r.."],
	[".....",".....",".....",".r...","..og.","..r..","....."]
]
static var _large:ImageTexture
static var _small:ImageTexture

static func texture(small:=false)->ImageTexture:
	if small and _small!=null:return _small
	if not small and _large!=null:return _large
	var shapes:Array=SMALL_BURSTS if small else BURSTS
	var cell:=SMALL_CELL if small else CELL
	var image:=Image.create_empty(cell.x*shapes.size(),cell.y,false,Image.FORMAT_RGBA8)
	for frame in shapes.size():
		for y in cell.y:
			for x in cell.x:
				var character:String=shapes[frame][y][x]
				if PALETTE.has(character):image.set_pixel(x+frame*cell.x,y,PALETTE[character])
	var baked:=ImageTexture.create_from_image(image)
	if small:_small=baked
	else:_large=baked
	return baked

# Independently seeded phases and stratified anatomy sites: each channel
# favors a different part of the silhouette, rather than crowding the chest.
# Retain momentary gaps within each channel and jitter every birth.
const BIRTH_SITES:=[Vector2(-.83,.77),Vector2(.83,.64),Vector2(0.,.31),Vector2(-.82,.38),Vector2(.8,.21),Vector2(.10,.91),Vector2(.13,.49)]
const BIRTH_PERIODS:=[.58,.73,.65,.82,.69,.79,.87]
static func burst_at(clock:float,seed:int,channel:int)->Dictionary:
	var index:=posmod(channel,BIRTH_SITES.size())
	var period:float=BIRTH_PERIODS[index]
	var lifetime:=period*.77
	var shift:=period*(float(posmod(hash(Vector2i(seed,channel)),1000))/1000.)
	var slot:=floori((clock+shift)/period)
	var age:=clock+shift-slot*period
	if age>=lifetime:return {}
	var roll:=posmod(hash(Vector3i(seed,channel,slot)),65536)
	var site:Vector2=BIRTH_SITES[index]+Vector2((float(roll&255)/127.5-1.)*.22,(float((roll>>8)&255)/127.5-1.)*.09)
	site=site.clamp(Vector2(-1.,.13),Vector2(1.,.96))
	return {"slot":slot,"frame":clampi(floori(age/lifetime*BURSTS.size()),0,BURSTS.size()-1),"site":site,"seed":roll}
