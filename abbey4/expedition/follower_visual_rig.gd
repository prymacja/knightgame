extends "res://wardrobe.gd"
## Identical visible native dress and arms. Physics owns the separate
## contact raster, so the presentation rig never builds that work twice.
func _paint_thrust()->void:pass
func _prepare_sword_sweep()->void:pass
# Do not call the inherited canonical cache builder: with no head paint,
# it would cache an empty/stale ribbon for a real attacker at this frame.
func _prepare_head_sweep(_build_charge_wake:bool)->void:pass
func _paint_head_sweep(_maximum_sample:=-1)->void:pass
func _paint_sweep()->void:pass
