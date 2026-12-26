extends RefCounted

# A deliberately small, ephemeral ambient layer. It never uses the
# population RNG or changes a resident's movement, offers, or save data.
const LINES: Array[String] = [
	"God save you.",
	"Peace be with you.",
	"A fair morn to you.",
	"May the saints preserve us.",
	"God grant us fair weather.",
	"Pray for a good harvest.",
	"Rain is not far off.",
	"The nights grow cold.",
	"Best be home before dark.",
	"Mind the mud.",
	"The road is sorely worn.",
	"There is talk of brigands.",
	"Have care beyond the walls.",
	"Keep to the beaten road.",
	"The bells will ring anon.",
	"I must be at Mass.",
	"Saints be praised!",
	"Lord, have mercy.",
	"A candle for the departed.",
	"Remember the poor.",
	"Have you heard the news?",
	"Word travels swiftly.",
	"All in God's good time.",
	"Such is the way of things.",
	"Aye, that is well said.",
	"Nay, I think not.",
	"I have much yet to do.",
	"Come, let us be going.",
	"We shall speak anon.",
	"A little rest would do.",
	"Best mend it ere it breaks.",
	"Good bread is dear.",
	"The miller has been busy.",
	"Fetch another pail.",
	"The well runs low.",
	"There's work enough for all.",
	"The hens are laying well.",
	"The fields need tending.",
	"Fresh bread would be welcome.",
	"Keep the hearth alight.",
	"Wood is dear these days.",
	"Take heed of the wind.",
	"A stout pair of shoes!",
	"The horses need watering.",
	"May your journey be safe.",
	"God speed your errand.",
	"Give my regards at home.",
	"Fair fortune to you.",
	"Let us count our blessings.",
	"Until we meet again."
]

const DURATION := 4.5
const FADE_IN := .35
const FADE_FROM := 1.65
const RISE := 28.
const FIRST_MIN := 2.5
const FIRST_MAX := 5.
const GAP_MIN := 4.
const GAP_MAX := 9.
const RETRY := 1.5

var rng := RandomNumberGenerator.new()
var wait := FIRST_MIN
var age := 0.
var actor: Dictionary = {}
var previous: Dictionary = {}
var line := ""
var deck: Array[String] = []

func reset(seed_value: int = -1) -> void:
	if seed_value < 0: rng.randomize()
	else: rng.seed = seed_value
	actor = {}
	previous = {}
	line = ""
	deck.clear()
	age = 0.
	wait = rng.randf_range(FIRST_MIN, FIRST_MAX)

func active() -> bool:
	return not actor.is_empty() and not line.is_empty()

func opacity() -> float:
	if not active(): return 0.
	return clampf(minf(age / FADE_IN, (DURATION - age) / (DURATION - FADE_FROM)), 0., 1.)

func rise() -> float:
	return RISE * clampf(age / DURATION, 0., 1.)

func _finish() -> void:
	previous = actor
	actor = {}
	line = ""
	age = 0.
	wait = rng.randf_range(GAP_MIN, GAP_MAX)

func advance(delta: float, residents: Array[Dictionary], eligible: Callable) -> void:
	if active():
		# Hiring can remove the speaker while the map is suspended.
		if not residents.any(func(record): return is_same(record, actor)):
			_finish()
			return
		age += delta
		if age >= DURATION: _finish()
		return
	wait -= delta
	if wait > 0.: return
	if deck.is_empty(): deck.assign(LINES)
	var index := rng.randi_range(0, deck.size() - 1)
	var next_line := deck[index]
	# Random extraction without replacement; avoid the last speaker
	# unless nobody else is on screen. Rejected lines stay in the pool.
	var candidates := residents.duplicate()
	var fallback: Dictionary = {}
	while not candidates.is_empty():
		var pick := rng.randi_range(0, candidates.size() - 1)
		var resident: Dictionary = candidates[pick]
		candidates.remove_at(pick)
		if not eligible.call(resident, next_line): continue
		if is_same(resident, previous):
			fallback = resident
			continue
		actor = resident
		break
	if actor.is_empty(): actor = fallback
	if actor.is_empty():
		wait = RETRY
		return
	deck.remove_at(index)
	line = next_line
	age = 0.
