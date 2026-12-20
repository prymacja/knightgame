extends RefCounted

# Stable names are stored in combat-tuning.json. Each preset owns its shader.
const PRESETS := {
	"Default": [preload("res://zoom.gdshader"), "Original dungeon artwork and brass HUD", "362f27", "ac774b", "e1d3b1"],
	"Age of Harvest": [preload("res://styles/harvest.gdshader"), "Chalk outlines, fine stipple and muted blood on black.", "24252a", "813330", "e0e1dc"],
	"Cyclopean: The Great Abyss": [preload("res://styles/abyss.gdshader"), "Green phosphor, carved stone and dense halftone shadows.", "08281b", "0b7438", "34bd71"],
	"Cyclopean II: The Dreamlands": [preload("res://styles/dreamlands.gdshader"), "Worn clay relief, deep shadows and sparse cyan engraving.", "652e31", "498a89", "ddb5ae"],
	"Darkwood": [preload("res://styles/darkwood.gdshader"), "Soft amber light across moss, tangled roots and decaying wood.", "1e2623", "6f7250", "e6c58e"],
	"Dungeon Lurker": [preload("res://styles/lurker.gdshader"), "Scuffed crypt stone and dark, sharply inked figures.", "402342", "548260", "b4aec0"],
	"Fear & Hunger": [preload("res://styles/hunger.gdshader"), "Fan-laid cobbles and inked figures in a pool of weak light.", "352c26", "884336", "cec2a0"],
	"Ichorous": [preload("res://styles/ichorous.gdshader"), "Wet crimson veins, olive growth and bone against deep black.", "370818", "922033", "d7c4a0"],
	"Mondrayn": [preload("res://styles/mondrayn.gdshader"), "Worn timber, broken ink strokes and patches of dried red.", "2a1c19", "783128", "ac94a3"],
	"Scorched Sun": [preload("res://styles/sun.gdshader"), "Cold, weathered floorboards and restrained brass highlights.", "263851", "874039", "c3aa80"],
	"Your Debt Is Paid": [preload("res://styles/debt.gdshader"), "Shadowed brick and limited-color silhouettes in a worn bezel.", "503130", "925359", "b9b9cf"],
}

static func valid_name(value: Variant) -> String:
	return value if value is String and PRESETS.has(value) else "Default"
