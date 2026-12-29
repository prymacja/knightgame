extends Node2D

const Aetherial=preload("res://aetherial_art.gd")
const DemonDispersal=preload("res://demon_dispersal.gd")
var aetherial_atlas:Dictionary={}
var aetherial_modular:Dictionary={}
const ToadTongue=preload("res://toad_tongue.gd")
const Bees=preload("res://bee_swarm.gd")
const AmbientIdle=preload("res://ambient_idle.gd")
const DeathPose=preload("res://death_presentation.gd")
const Chief=preload("res://dog_chieftain.gd")
var chief_contact_mask:BitMap
const MortalBlood=preload("res://human_fall_motion.gd")

const REGENT = preload("res://art/regent.png")
const KNIGHT = preload("res://art/knight.png")
const DEMON = preload("res://art/penitent.png")
const CANTOR = preload("res://art/cantor.png")
const DRAGON = preload("res://art/amphisbaena.png")
const Wardrobe = preload("res://wardrobe.gd")
const HorseArt=preload("res://horse_art.gd")
const ContactShadow=preload("res://actor_contact_shadow.gd")
const TorchFlame = preload("res://torch_flame.gd")
const BurnVisuals=preload("res://burn_visuals.gd")
const Burn=preload("res://burn_status.gd")
const Poison=preload("res://poison_status.gd")
const EnemyTactics=preload("res://enemy_tactics.gd")
var burn_visuals:=BurnVisuals.new()
const PoisonVisuals=preload("res://poison_visuals.gd")
var poison_visuals:=PoisonVisuals.new()
const DungeonProps=preload("res://dungeon_prop_art.gd")
const Skeletons=preload("res://skeleton_enemy.gd")
var fallen_warrior_textures:Dictionary={}
var fallen_bodies:Array=[] # ground-only references, reconstructed from the floor ledger
var fallen_body_art:Dictionary={} # generated custom textures only; atlas crops own no pixels
var follower_body_art:Dictionary={}
# Keep all textures referenced by the current draw alive. The cap applies
# to nonvisible cached art, never to the actually submitted working set.
const FALLEN_ART_CACHE_LIMIT:=64
const CorpseLoot=preload("res://expedition/corpse_loot.gd")
var censer_smoke:=preload("res://censer_smoke.gd").new()
var held_embers := {-1: TorchFlame.Emitter.new(9253), 1: TorchFlame.Emitter.new(78541)}
var knight := Wardrobe.new()
var echo_models := {}
const IRON = preload("res://art/iron.png")
const PENITENT = preload("res://art/penitent_turn.png")
const CHANTER = preload("res://art/cantor_turn.png")
const Blade = preload("res://blade.gd")
const ATTACK_CLIPS := Blade.CLIPS+["Jab"]
const TURNS := {
	IRON: preload("res://art/iron.tres"),
	PENITENT: preload("res://art/penitent_turn.tres"),
	CHANTER: preload("res://art/cantor_turn.tres")
}
var directional := true
const ATLAS = preload("res://art/amphisbaena.tres")
const DIRECTIONS := 8
const ATLAS_STRIDE := 16
var dragon_cells: Array[Rect2i] = ATLAS.get_meta("cells")
var dragon_anchors: PackedVector2Array = ATLAS.get_meta("anchors")
const MAPS := {
	IRON: preload("res://art/iron_spec.png"),
	PENITENT: preload("res://art/penitent_turn_spec.png"),
	CHANTER: preload("res://art/cantor_turn_spec.png"),
	REGENT: preload("res://art/regent_spec.png"),
	KNIGHT: preload("res://art/knight_spec.png"),
	DEMON: preload("res://art/penitent_spec.png"),
	CANTOR: preload("res://art/cantor_spec.png"),
	DRAGON: preload("res://art/amphisbaena_spec.png")
}
var surfaces := Node2D.new()
var surface_canvas := surfaces.get_canvas_item()
# Keep composed actor pigment/material and equipment textures owned until
# the paired canvas commands are reset, even if a rig/cache retires between frames.
var actor_draw_refs:Array[Texture2D]=[]
# Outdoor-only shadow pigment node, always above the floor/stain pages
# but below every actor and solid object regardless of their draw order.
const WildernessArt=preload("res://expedition/wilderness_art.gd")
const SnakeSolar=preload("res://expedition/snake_solar_shadow.gd")
var outdoor_shadow_layer:Node2D
var solar_shadow_cache:Dictionary={}
# Raw RenderingServer draw commands do not own the texture resource. Keep
# every submitted solar mask alive, including static tree/scenery caches.
var outdoor_shadow_draw_refs:Array[Texture2D]=[]
var outdoor_shadow_records:Array=[]
# Mark only the affected normal indoor draws. Existing geometry, actor
# damage masks, material encodings and lighting remain independent.
var view_clip_slot:=-1
var view_clip_enabled:=false
func view_clip_tint(color:Color)->Color:
	if view_clip_slot>=0 and view_clip_slot<60:
		color.g+=16.+float(view_clip_slot)*4.
	return color

var solar_bake_count:=0
var solar_bake_usec:=0
var solar_bake_peak_usec:=0
# Atlas bounds and underfoot pivots, independent of the cape and outstretched limbs.
const HERO_FRAMES := [
	Rect2(5,35,398,433),Rect2(512,47,458,415),Rect2(1045,60,424,399),
	Rect2(3,580,420,396),Rect2(490,515,395,465),Rect2(986,587,550,382)
]
const HERO_PIVOTS := [250,264,228,237,221,222]
const DEVIL_FRAMES := [
	Rect2(36,8,400,468),Rect2(555,7,425,466),Rect2(1034,6,498,467),
	Rect2(55,500,395,505),Rect2(450,562,553,435),Rect2(1039,669,494,324)
]
const DEVIL_PIVOTS := [235,233,269,199,338,258]
var game
# These immutable sheets are baked at the same alpha threshold as _mask.
# Runtime custom/test textures still use the local lazy path.
const BAKED_MASKS := {
	PENITENT: preload("res://art/penitent_turn_hit_mask.res"),
	CHANTER: preload("res://art/cantor_turn_hit_mask.res"),
	DRAGON: preload("res://art/amphisbaena_hit_mask.res"),
}
var masks:Dictionary={}
var creature_sheets:Dictionary={}
var creature_atlases:Dictionary={}
var gore_source_images:Dictionary={}
var gore_image_jobs:Dictionary={}
var gore_image_requested:Dictionary={}

# Decode untouched source PNGs on a low-priority worker as each actual
# enemy atlas becomes visible. This avoids first-kill GPU readback stalls
# in source checkouts. Exported games keep the same imported-image fallback.
class GoreImageJob extends RefCounted:
	var path:String
	var image:Image
	func decode()->void:
		image=Image.load_from_file(path)

func _collect_gore_image(tex:Texture2D)->void:
	if not gore_image_jobs.has(tex): return
	var pending:Dictionary=gore_image_jobs[tex]
	if not WorkerThreadPool.is_task_completed(pending.task): return
	WorkerThreadPool.wait_for_task_completion(pending.task)
	if pending.job.image!=null and not pending.job.image.is_empty() and not gore_source_images.has(tex):
		gore_source_images[tex]=pending.job.image
	gore_image_jobs.erase(tex)

func _warm_gore_source(tex:Texture2D)->void:
	if gore_source_images.has(tex): return
	_collect_gore_image(tex)
	if gore_image_requested.has(tex): return
	gore_image_requested[tex]=true
	var path:=ProjectSettings.globalize_path(tex.resource_path)
	if tex.resource_path.is_empty() or not FileAccess.file_exists(path): return
	var job:=GoreImageJob.new()
	job.path=path
	gore_image_jobs[tex]={"job":job,"task":WorkerThreadPool.add_task(job.decode,false,"Decode enemy pigment")}

func _exit_tree()->void:
	# The pure CPU decoder owns no scene resources; reap unfinished jobs
	# before the floor data is released.
	for pending in gore_image_jobs.values():
		WorkerThreadPool.wait_for_task_completion(pending.task)
	gore_image_jobs.clear()
var enemy_poses:Dictionary={}
const Bandits=preload("res://bandit_enemy.gd")
const BanditBody=preload("res://bandit_body_rig.gd")
const BanditContact=preload("res://expedition/follower_contact_rig.gd")
var bandit_contact=null
var bandit_target_body=null
var bandit_mask_keys:Dictionary={}
var bandit_trails:Dictionary={}
var bandit_probe_origin:=Vector2.INF
var bandit_prewarm_tick:=Vector2i(-1,-1)

func _build_bandit_contact(d,frame:int):
	if bandit_contact==null:bandit_contact=BanditContact.new()
	var weapon:=Bandits.weapon(d)
	var condition:float=d.bandit_data.get("strike_condition",-1.)
	if condition<0.:condition=Bandits.current_condition(d,weapon)
	bandit_contact.set_sword_tattering(1.-condition)
	bandit_contact.build(weapon,Bandits.offhand(d),bool(d.bandit_data.left),frame,d.strike,bool(d.bandit_data.look.get("cynocephalus",false)))
	return bandit_contact

func prewarm_bandit_contact(d,frame:int)->bool:
	var tick:=Vector2i(Engine.get_physics_frames(),roundi(game.clock*60.))
	if tick==bandit_prewarm_tick:return false
	bandit_prewarm_tick=tick
	_build_bandit_contact(d,frame)
	return true

func bandit_trail_frame(d,frame:int):
	var model=_build_bandit_contact(d,frame)
	bandit_trails[d]=model.contact_texture()
	return model

# Use the same authored Wardrobe weapon pixel raster as allies and the
# same body-only silhouette as incoming player attacks. No radial damage.
func bandit_attack_contact(d,frame:int)->bool:
	return bool(bandit_attack_witness(d,frame).hit)

func bandit_attack_witness(d,frame:int)->Dictionary:
	if d.hp<=0. or d.mode!="wind":return {"hit":false,"guard_hit":Vector2.INF}
	var target:Vector2=game._enemy_target_point(d)
	if not game._clear_path(d.pos,target):return {"hit":false,"guard_hit":Vector2.INF}
	var contact=bandit_trail_frame(d,frame)
	if target.distance_squared_to(d.pos)>160.*160. or not contact.contact_bounds.has_area():return {"hit":false,"guard_hit":Vector2.INF}
	if bandit_target_body==null:bandit_target_body=BanditBody.new()
	var body=bandit_target_body
	var foot:=target
	var clip:="Idle"
	var pose_frame:=0
	var heading:=posmod(roundi(game.direction.angle()*8./TAU),8)
	var aim:Vector2=game.direction
	var settle:=1.
	var player_target:bool=d.ally_target==null
	if player_target:
		if game.hp<=0:return {"hit":false,"guard_hit":Vector2.INF}
		body.look=knight.look.duplicate(true)
		body.look.merge(game.inventory.appearance,true)
		body.equip(game.inventory.body,game.inventory.accessories)
		body.lantern_mounted=game.inventory.lantern_mounted()
		body.lantern_lit=game.inventory.is_lit("lantern")
		if not knight.last.is_empty():
			clip=knight.last[0]
			pose_frame=knight.last[1]
			heading=knight.last[2]
			aim=knight.rendered_aim
			settle=knight.rendered_settle
		elif game.shield_pose():clip="Guard"
		foot=Vector2(game.call("player_combat_foot")) if game.has_method("player_combat_foot") else target-Vector2(0,game.jump_height())
	else:
		var ally=d.ally_target
		if not ally.alive():return {"hit":false,"guard_hit":Vector2.INF}
		if ally.pose_signature.is_empty():game.follower_party.prepare_visual(ally)
		if ally.dog():body=ally.rig
		else:
			body.look=ally.rig.look.duplicate(true)
			body.lantern_mounted=ally.rig.lantern_mounted
			body.lantern_lit=ally.rig.lantern_lit
		clip=ally.clip
		pose_frame=ally.frame
		heading=int(ally.pose_signature[2])
		aim=Vector2(ally.pose_signature[3]) if clip=="Jab" else ally.facing
	body.render(clip,pose_frame,heading,game.clock,aim,settle,false)
	var tex:Image=body.pixels
	var used:=tex.get_used_rect()
	var top:Vector2=d.pos.snapped(Vector2(2,2))-Vector2(contact.ANCHOR)*2.
	var body_top:=foot.snapped(Vector2(2,2))-Vector2(body.ANCHOR)*2.
	var width:int=contact.spark.get_width()
	var shielded:bool=player_target and game.guard and (game.inventory.can_guard() or game.inventory.has_weak_guard()) and (d.pos-target).dot(game.direction)>0.
	var conventional:bool=shielded and game._contact_distance(target.direction_to(d.pos),d.radius)>0.
	var body_hit:=false
	var mounted:bool=player_target and game.has_method("player_mounted") and bool(game.call("player_mounted"))
	var guard_runs:Array=game.guard_runs() if shielded else []
	var guard_anchor:Vector2=foot-game.CHEST
	var guard_bounds:=Rect2()
	if shielded:
		var item:String=game.inventory.shield_item()
		guard_bounds=Rect2(-game.guard_origin(item)*game.LIGHT_CELL,game.guard_texture(item).get_size()*game.LIGHT_CELL).grow(2.)
	for packed:int in contact.contact_pixels:
		var index:=packed&32767
		var cell:=Vector2i(index%width,index/width)
		var pixel:=top+Vector2(cell)*2.+Vector2.ONE
		if shielded:
			var guard_pixel:Vector2=(pixel-guard_anchor).rotated(PI*.5-game.direction.angle())
			if guard_bounds.has_point(guard_pixel):
				for run:Rect2 in guard_runs:
					if run.grow(2.).has_point(guard_pixel):return {"hit":true,"guard_hit":guard_pixel.clamp(run.position,run.end)}
		var point:=Vector2i(((pixel-body_top)*.5).floor())
		if used.has_point(point) and tex.get_pixelv(point).a>.13:
			if not shielded or conventional:return {"hit":true,"guard_hit":Vector2.INF}
			body_hit=true
		# The mounted knight can also be injured through the horse's body.
		if mounted and pixel.distance_to(target-Vector2(0,18.))<20.:
			if not shielded or conventional:return {"hit":true,"guard_hit":Vector2.INF}
			body_hit=true
	return {"hit":body_hit,"guard_hit":Vector2.INF}

func release_bandit_masks(d)->void:
	if d.bandit_body!=null:
		masks.erase(d.bandit_body.art)
	bandit_mask_keys.erase(d)
	bandit_trails.erase(d)
	enemy_poses.erase(d)
var touched:Dictionary={}
var inner_touched:Dictionary={}
# Explicit sword body/tip contacts; non-sword and thrust use old inner mask.
var sword_touched:Dictionary={}
# Chronological first head contact per target. The rank combines the
# render-call serial and native trajectory sample, not enemy list order.
var head_touched:Dictionary={}
var contact_points:Dictionary={}
var follower_contact_point:=Vector2.ZERO
var prop_contact_point:=Vector2.ZERO
func clear_head_contacts()->void:
	head_touched.clear()
	contact_points.clear()
var head_trace_serial:=0
# The actual blade motion since the last sampled strike frame is consumed
# once, separately from the visible lingering claw.
var sword_motion:Image
var sword_motion_id:=-1
var sword_motion_frame:=3
var sword_motion_is_mace:=false
var traced_id:=-1
var tracing:=false
# A stopped mace leaves only the traversed ribbon anchored at its hit.
# This texture is never consumed by any of the contact samplers.
var mace_impact_texture:ImageTexture
var mace_impact_corner:=Vector2.ZERO
var mace_impact_swing:=-1
var mace_impact_sample:=-1
var trace_top:=Vector2.ZERO
var mask_only:=false
var contact_trace_only:=false
const INNER_SCALE:=0.922
# Two original art texels (four world units) of invisible forgiveness.
# Keep the visual ink and its exact/ranked contact path unchanged.
const WEAPON_MARGIN_PX:=2
var contact_margin_enabled:=true # exact legacy benchmark can disable only the extension
var contact_margin:BitMap
var follower_margin_cache:Dictionary={}

func _weapon_margin_radius()->int:
	return WEAPON_MARGIN_PX+int(game._strike_weapon()=="spear" and game.swing_alt and game.cut!=game.Cut.THRUST)

func _build_contact_margin()->BitMap:
	if not contact_margin_enabled:return null
	if contact_margin!=null:return contact_margin
	var source:Image=knight.spark
	var mask:=BitMap.new()
	mask.create_from_image_alpha(source,.13)
	var size:=source.get_size()
	if sword_motion!=null and sword_motion_id==game.swing_id:
		if sword_motion_is_mace:
			for i:int in knight.tip_motion_cells:mask.set_bit(i%size.x,i/size.x,true)
		elif knight.split_sword_sweep and knight.motion_bounds.has_area():
			var motion:=sword_motion.get_data()
			var bounds:Rect2i=knight.motion_bounds.intersection(Rect2i(Vector2i.ZERO,size))
			for y in range(bounds.position.y,bounds.end.y):
				for x in range(bounds.position.x,bounds.end.x):
					if motion[y*size.x+x]>0:mask.set_bit(x,y,true)
	mask.grow_mask(_weapon_margin_radius(),Rect2i(Vector2i.ZERO,size))
	contact_margin=mask
	return mask

func _margin_hit(world:Vector2,mask:BitMap,top:Vector2)->bool:
	if mask==null:return false
	var local:=Vector2i(((world-top)*.5).floor())
	return Rect2i(Vector2i.ZERO,mask.get_size()).has_point(local) and mask.get_bitv(local)

func _cell_offsets(radius:=WEAPON_MARGIN_PX)->Array[Vector2i]:
	var offsets:Array[Vector2i]=[]
	for y in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			if x*x+y*y<=radius*radius:offsets.append(Vector2i(x,y))
	return offsets

# Actual overlap is always tried first. A near-miss qualifies only if an
# original neighboring weapon cell exists; no enlarged enemy collider or
# weapon art. The physical line of sight still gates damage in _sweep.
func _trace_margin_enemies(full_sword:bool,torch_jab:bool,head_contacts:Dictionary={})->void:
	if not contact_margin_enabled:return
	var active:=_active_trace_box()
	if not active.has_area():return
	var margin_area:=active.grow(float(_weapon_margin_radius())*2.)
	var bounds:=Rect2i(Vector2i.ZERO,knight.spark.get_size())
	var offsets:=_cell_offsets(_weapon_margin_radius())
	for enemy in enemy_poses:
		if enemy.last_hit==game.swing_id or enemy.hp<=0. or Bees.untouchable(enemy) or touched.get(enemy,-1)==game.swing_id:continue
		var data:Array=enemy_poses[enemy]
		var overlap:=margin_area.intersection(data[0])
		if not overlap.has_area():continue
		var mask:=_build_contact_margin()
		var body:=_body_contact_mask(enemy,data[1])
		var inv:Transform2D=data[2]
		var region:Rect2=data[3]
		var first:=Vector2i((overlap.position*.5).floor())
		var last:=Vector2i((overlap.end*.5).ceil())
		var best_zone:=Wardrobe.SwordZone.NONE
		var best_rank:=2147483647
		var best_point:=Vector2.INF
		for y in range(first.y,last.y):
			for x in range(first.x,last.x):
				var point:=Vector2(x*2+1,y*2+1)
				if not _margin_hit(point,mask,trace_top):continue
				var sample:Vector2=inv*point-data[4]+region.position
				if not region.has_point(sample) or not body.get_bitv(Vector2i(sample)):continue
				var cell:=Vector2i(((point-trace_top)*.5).floor())
				if full_sword:
					# Preserve body/tip distinction at the expanded edge by
					# consulting its actual original neighboring cells.
					for offset:Vector2i in offsets:
						var at:=cell+offset
						if not bounds.has_point(at):continue
						var zone:int=knight.sword_zone_at(at)
						var motion_zone:int=_sword_motion_zone(at)
						if zone==Wardrobe.SwordZone.BODY or motion_zone==Wardrobe.SwordZone.BODY:
							best_zone=Wardrobe.SwordZone.BODY;break
						if zone==Wardrobe.SwordZone.TIP or motion_zone==Wardrobe.SwordZone.TIP:best_zone=Wardrobe.SwordZone.TIP
					if best_zone==Wardrobe.SwordZone.NONE:continue
				if not head_contacts.is_empty():
					# Dilation cannot invent a new head sample/rank.
					var rank:=2147483647
					for offset:Vector2i in offsets:
						rank=mini(rank,int(head_contacts.get(cell+offset,2147483647)))
					if rank<best_rank:
						best_rank=rank;best_point=point
				elif torch_jab:
					var rank:=roundi((trace_top+Vector2(knight.ANCHOR)*2.-Vector2(0,36)).distance_squared_to(point))
					if rank<best_rank:best_rank=rank;best_point=point
				else:best_point=point
				if best_point.is_finite() and (not full_sword or best_zone==Wardrobe.SwordZone.BODY) and head_contacts.is_empty() and not torch_jab:break
			if best_point.is_finite() and (not full_sword or best_zone==Wardrobe.SwordZone.BODY) and head_contacts.is_empty() and not torch_jab:break
		if not best_point.is_finite():continue
		touched[enemy]=game.swing_id
		if full_sword:sword_touched[enemy]=Vector2i(game.swing_id,best_zone)
		if not head_contacts.is_empty():
			head_touched[enemy]=Vector2i(game.swing_id,head_trace_serial*1024+best_rank)
			inner_touched[enemy]=game.swing_id
			contact_points[enemy]=best_point
		elif torch_jab:
			head_touched[enemy]=Vector2i(game.swing_id,best_rank)
			contact_points[enemy]=best_point


func _body_contact_mask(enemy,tex:Texture2D)->BitMap:
	if enemy.creature=="dog_chieftain":
		if chief_contact_mask==null and ResourceLoader.exists("res://art/dog_chieftain_turn_body_hit_mask.res"):
			chief_contact_mask=load("res://art/dog_chieftain_turn_body_hit_mask.res")
		if chief_contact_mask!=null:return chief_contact_mask
	return _mask(tex)

func _mask(tex:Texture2D) -> BitMap:
	if BAKED_MASKS.has(tex): return BAKED_MASKS[tex]
	if not masks.has(tex):
		var pixels:=tex.get_image()
		if pixels.is_compressed():
			pixels.decompress()
		var bits:=BitMap.new()
		bits.create_from_image_alpha(pixels,.13)
		masks[tex]=bits
	return masks[tex]

# Use the union of visible and exact newly crossed native cells only as
# an early rejection rectangle. Keep every original per-pixel contact test.
func _active_trace_box()->Rect2:
	var rect:=knight.spark.get_used_rect()
	if sword_motion!=null and sword_motion_id==game.swing_id:
		if not knight.motion_bounds.has_area():
			return Rect2(trace_top,Vector2(knight.spark.get_size())*2.)
		rect=rect.merge(knight.motion_bounds) if rect.has_area() else knight.motion_bounds
	if not rect.has_area():return Rect2()
	return Rect2(trace_top+Vector2(rect.position)*2.,Vector2(rect.size)*2.)

func overlaps_rock(p: Vector2,r: float) -> bool:
	var box:=Rect2(p-Vector2.ONE*r*1.5,Vector2.ONE*r*3.)
	var active:=_active_trace_box()
	if not active.has_area() or not box.intersects(active.grow(_weapon_margin_radius()*2. if contact_margin_enabled else 0.)):return false
	var area:=box.intersection(active)
	var edge:=Masonry.rock_outline(p,r,Masonry.Wear.stream(p,17))
	for y in range(floori(area.position.y*.5),ceili(area.end.y*.5)):
		for x in range(floori(area.position.x*.5),ceili(area.end.x*.5)):
			var point:=Vector2(x*2+1,y*2+1)
			var local:=Vector2i((point-trace_top)*.5)
			if (knight.spark.get_pixelv(local).a>.13 or _sword_motion_zone(local)!=Wardrobe.SwordZone.NONE or _mace_motion_hit(local)) and Geometry2D.is_point_in_polygon(point,edge):
				prop_contact_point=point
				return true
	if contact_margin_enabled:
		area=box.intersection(_active_trace_box().grow(_weapon_margin_radius()*2.))
		if area.has_area():
			var margin:=_build_contact_margin()
			for y in range(floori(area.position.y*.5),ceili(area.end.y*.5)):
				for x in range(floori(area.position.x*.5),ceili(area.end.x*.5)):
					var point:=Vector2(x*2+1,y*2+1)
					if _margin_hit(point,margin,trace_top) and Geometry2D.is_point_in_polygon(point,edge):
						prop_contact_point=point
						return true
	return false

# Strike the actual registered pigment silhouette, including the raised
# front face of a box. The sweep and both transient fresh weapon masks
# stay on the same native two-world-unit grid as the prop sprite.
func overlaps_prop(prop:Dictionary) -> bool:
	if not tracing or not DungeonProps.load_atlases(): return false
	var sprite:=DungeonProps.dest(prop)
	var size:=knight.spark.get_size()
	var active:=_active_trace_box()
	if not active.has_area():return false
	var area:=sprite.intersection(active)
	if not area.has_area(): return false
	var image:=DungeonProps.atlas_image(prop)
	var origin:=DungeonProps.cell(prop).position
	# The old loop allocated vectors and re-checked the motion-frame state
	# per empty pixel. Read the same registered RGBA8 alpha and L8 motion
	# bytes directly; every candidate still samples the exact prop pigment.
	var alpha:=knight.spark.get_data()
	var motion:=PackedByteArray()
	var threshold:=256
	if sword_motion!=null and sword_motion_id==game.swing_id and sword_motion.get_size()==size:
		if sword_motion_is_mace and knight.tip_only_sweep: threshold=1
		elif not sword_motion_is_mace and knight.split_sword_sweep: threshold=43
		if threshold<256: motion=sword_motion.get_data()
	var first_x:=floori(area.position.x*.5)
	var last_x:=ceili(area.end.x*.5)
	var first_y:=floori(area.position.y*.5)
	var last_y:=ceili(area.end.y*.5)
	for y in range(first_y,last_y):
		var world_y:=float(y*2+1)
		if world_y<sprite.position.y or world_y>=sprite.end.y: continue
		var local_y:=int((world_y-trace_top.y)*.5)
		if local_y<0 or local_y>=size.y: continue
		var row:=local_y*size.x
		for x in range(first_x,last_x):
			var world_x:=float(x*2+1)
			if world_x<sprite.position.x or world_x>=sprite.end.x: continue
			var local_x:=int((world_x-trace_top.x)*.5)
			if local_x<0 or local_x>=size.x: continue
			var index:=row+local_x
			if alpha[index*4+3]<34 and (motion.is_empty() or motion[index]<threshold): continue
			if image.get_pixelv(Vector2i((Vector2(world_x,world_y)-sprite.position)*.5)+origin).a>.5:
				prop_contact_point=Vector2(world_x,world_y)
				return true
	if contact_margin_enabled:
		area=sprite.intersection(_active_trace_box().grow(_weapon_margin_radius()*2.))
		if area.has_area():
			var margin:=_build_contact_margin()
			for y in range(floori(area.position.y*.5),ceili(area.end.y*.5)):
				for x in range(floori(area.position.x*.5),ceili(area.end.x*.5)):
					var point:=Vector2(x*2+1,y*2+1)
					if sprite.has_point(point) and _margin_hit(point,margin,trace_top) and image.get_pixelv(Vector2i((point-sprite.position)*.5)+origin).a>.5:
						prop_contact_point=point
						return true
	return false

# Include fresh steel movement, never an old discarded fan. The game
# clears the pending motion plane immediately after consuming contacts.
func _sword_motion_zone(local:Vector2i) -> int:
	if sword_motion==null or sword_motion_id!=game.swing_id or sword_motion_is_mace or not knight.split_sword_sweep:
		return Wardrobe.SwordZone.NONE
	if not Rect2i(Vector2i.ZERO,sword_motion.get_size()).has_point(local): return Wardrobe.SwordZone.NONE
	return roundi(sword_motion.get_pixelv(local).r*3.)

func _mace_motion_hit(local:Vector2i) -> bool:
	if sword_motion==null or sword_motion_id!=game.swing_id or not sword_motion_is_mace or not knight.tip_only_sweep:
		return false
	return Rect2i(Vector2i.ZERO,sword_motion.get_size()).has_point(local) and sword_motion.get_pixelv(local).r>0.

func _head_motion_order(local:Vector2i) -> int:
	if not _mace_motion_hit(local): return -1
	return roundi(sword_motion.get_pixelv(local).r*255.)-1

func _advance_sword_motion() -> void:
	var mace:bool=knight.tip_only_sweep
	if not knight.split_sword_sweep and not mace:
		sword_motion=null
		return
	if sword_motion_id!=game.swing_id or sword_motion_is_mace!=mace:
		sword_motion_id=game.swing_id
		sword_motion_is_mace=mace
		sword_motion_frame=3
		head_trace_serial=0
		sword_motion=null
	var frame:=clampi(int(knight.j.frame),3,9)
	if frame<=sword_motion_frame: return
	sword_motion=knight.tip_motion_regions(sword_motion_frame,frame) if mace else knight.sword_motion_regions(sword_motion_frame,frame)
	sword_motion_frame=frame

func freeze_mace_impact(sample:int) -> void:
	var ink:Image=knight.mace_impact_ink(sample)
	mace_impact_swing=-1
	mace_impact_sample=-1
	if ink==null: return
	mace_impact_texture=ImageTexture.create_from_image(ink)
	mace_impact_corner=trace_top
	mace_impact_sample=sample
	mace_impact_swing=game.swing_id

func bind_mace_impact() -> float:
	var opacity:=0.
	if game._mace_recoiling() and mace_impact_swing==game.swing_id and mace_impact_texture!=null:
		opacity=smoothstep(.08,1.,game.swing/maxf(.001,game.mace_recoil_duration))
		var size:=Vector2(mace_impact_texture.get_size())*2.
		game.light.set_shader_parameter("trail_sheet",mace_impact_texture)
		game.light.set_shader_parameter("trail_rect",Vector4(mace_impact_corner.x,mace_impact_corner.y,size.x,size.y))
	game.light.set_shader_parameter("trail_alpha",opacity)
	return opacity

# Iterate the exact occupied native head cells rather than thousands of
# empty pixels in each enemy's bounding rectangle. Fresh ranks take
# priority over the same cell in the old visible ribbon. Pixel centers,
# sprite transform, alpha threshold and chronological rank are unchanged.
func _trace_head_stroke(box:Rect2)->void:
	head_trace_serial+=1
	var contacts:Dictionary={}
	var width:=knight.spark.get_width()
	if sword_motion!=null and sword_motion_id==game.swing_id and sword_motion_is_mace:
		var ranks:=sword_motion.get_data()
		for index:int in knight.tip_motion_cells:
			contacts[Vector2i(index%width,index/width)]=ranks[index]-1
	for cell:Vector2i in knight.mace_samples:
		var p:=Vector2i(width-1-cell.x,cell.y) if knight.mirror else cell
		if not contacts.has(p): contacts[p]=256+int(knight.mace_samples[cell])
	if contacts.is_empty(): return
	if game._strike_weapon()=="spear" and game.swing_alt and game.cut!=game.Cut.THRUST:
		# Add only a single native cell (two world units) around the
		# registered head of the spear's sweeping special. Use the same
		# chronological ranks, never extend the reach of the shaft or
		# regenerate a retired trail. Actual wall contact stays authoritative.
		var exact:=contacts.duplicate()
		var bounds:=Rect2i(Vector2i.ZERO,knight.spark.get_size())
		for cell:Vector2i in exact:
			var rank:int=exact[cell]
			for offset:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var p:=cell+offset
				if bounds.has_point(p) and (not contacts.has(p) or rank<int(contacts[p])):
					contacts[p]=rank
	# Rank the original insertion order once, before querying any actor.
	# Stable ties preserve the first cell selected by the old dictionary
	# scan. Fresh sample rank remains strictly before the lingering ribbon.
	var cells:=PackedVector2Array()
	var ordered:=PackedInt32Array()
	for p:Vector2i in contacts:
		ordered.append((int(contacts[p])<<16)|cells.size())
		cells.append(Vector2(p))
	ordered.sort()
	for enemy in enemy_poses:
		if enemy.last_hit==game.swing_id or enemy.hp<=0 or Bees.untouchable(enemy) or touched.get(enemy,-1)==game.swing_id: continue
		var data:Array=enemy_poses[enemy]
		var overlap:=box.intersection(data[0])
		if not overlap.has_area(): continue
		var first:=Vector2i(((overlap.position-trace_top)*.5).floor())
		var last:=Vector2i(((overlap.end-trace_top)*.5).ceil())
		var body:=_body_contact_mask(enemy,data[1])
		var inv:Transform2D=data[2]
		var region:Rect2=data[3]
		var best:=2147483647
		var best_point:=Vector2.ZERO
		for packed:int in ordered:
			var p:=cells[packed&65535]
			if p.x<first.x or p.y<first.y or p.x>=last.x or p.y>=last.y: continue
			var pixel:=trace_top+p*2.+Vector2.ONE
			var point:Vector2=inv*pixel-data[4]+region.position
			if region.has_point(point) and body.get_bitv(Vector2i(point)):
				best=packed>>16
				best_point=pixel
				break
		if best==2147483647: continue
		touched[enemy]=game.swing_id
		head_touched[enemy]=Vector2i(game.swing_id,head_trace_serial*1024+best)
		contact_points[enemy]=best_point
		inner_touched[enemy]=game.swing_id
	_trace_margin_enemies(false,false,contacts)

func follower_hit_zone(model,foot:Vector2,enemy)->int:
	if enemy.hp<=0. or Bees.untouchable(enemy) or not game.enemies.has(enemy):return 0
	var old_mask:=mask_only
	var had:=enemy_poses.has(enemy)
	var prior:Variant=enemy_poses.get(enemy)
	mask_only=true
	bandit_probe_origin=foot
	if not enemy.creature.is_empty():_draw_creature(enemy)
	elif enemy.dragon:_draw_dragon(enemy)
	else:_draw_turning_enemy(enemy)
	mask_only=old_mask
	bandit_probe_origin=Vector2.INF
	var data:Array=enemy_poses.get(enemy,[])
	if had:enemy_poses[enemy]=prior
	else:enemy_poses.erase(enemy)
	if data.is_empty():return 0
	var top:=foot.snapped(Vector2(2,2))-Vector2(model.ANCHOR)*2.
	var ink_box:Rect2i=model.contact_bounds
	if not ink_box.has_area():return 0
	var box:=Rect2(top+Vector2(ink_box.position)*2.,Vector2(ink_box.size)*2.)
	var overlap:=box.intersection(data[0])
	if not overlap.has_area() and (not contact_margin_enabled or not box.grow(WEAPON_MARGIN_PX*2.).intersects(data[0])):return 0
	var body:=_body_contact_mask(enemy,data[1])
	var inv:Transform2D=data[2]
	var region:Rect2=data[3]
	var zone:=0
	# The immutable contact rig already indexed its occupied native cells.
	# Retain the old row-major order and exact floor/ceil overlap bounds.
	var first:=Vector2i(((overlap.position-top)*.5).floor())
	var last:=Vector2i(((overlap.end-top)*.5).ceil())
	var width:int=model.spark.get_width()
	for packed:int in model.contact_pixels:
		var index:=packed&32767
		var local:=Vector2i(index%width,index/width)
		if local.y<first.y or local.y>=last.y or local.x<first.x or local.x>=last.x:continue
		var pixel:=top+Vector2(local)*2.+Vector2.ONE
		var hit:=packed>>15
		var point:Vector2=inv*pixel-data[4]+region.position
		if region.has_point(point) and body.get_bitv(Vector2i(point)):
			follower_contact_point=pixel
			if hit==Wardrobe.SwordZone.BODY:return hit
			zone=hit
	# The immutable follower contact signature is shared by the margin
	# bitmap; one cache entry serves an entire synchronized party.
	if zone==0 and contact_margin_enabled:
		var expanded:=box.grow(WEAPON_MARGIN_PX*2.).intersection(data[0])
		if expanded.has_area():
			var key:=str(model.last_contact)
			var margin:BitMap=follower_margin_cache.get(key)
			if margin==null:
				margin=BitMap.new()
				margin.create_from_image_alpha(model.spark,.13)
				margin.grow_mask(WEAPON_MARGIN_PX,Rect2i(Vector2i.ZERO,model.spark.get_size()))
				if follower_margin_cache.size()>=128:follower_margin_cache.erase(follower_margin_cache.keys()[0])
				follower_margin_cache[key]=margin
			for y in range(floori(expanded.position.y*.5),ceili(expanded.end.y*.5)):
				for x in range(floori(expanded.position.x*.5),ceili(expanded.end.x*.5)):
					var pixel:=Vector2(x*2+1,y*2+1)
					if not _margin_hit(pixel,margin,top):continue
					var point:Vector2=inv*pixel-data[4]+region.position
					if region.has_point(point) and body.get_bitv(Vector2i(point)):
						follower_contact_point=pixel
						if not model.split_sword_sweep:return Wardrobe.SwordZone.BODY
						var cell:=Vector2i(((pixel-top)*.5).floor())
						for offset:Vector2i in _cell_offsets():
							var kind:int=model.sword_zone_at(cell+offset)
							if kind==Wardrobe.SwordZone.BODY:return kind
							if kind==Wardrobe.SwordZone.TIP:zone=kind
	return zone
func _trace_trail() -> void:
	if game._mace_recoiling() or game._stab_contact_closed(): return
	contact_margin=null
	traced_id=game.swing_id
	var box:=Rect2(trace_top,Vector2(knight.spark.get_size())*2.)
	var center:=trace_top+Vector2(knight.ANCHOR)*2.-Vector2(0,36)
	var blade:=knight.spark
	var full_sword:bool=knight.split_sword_sweep
	_advance_sword_motion()
	if knight.tip_only_sweep:
		_trace_head_stroke(box)
		return
	# The old rectangular scan checked the whole native canvas and decoded
	# each transparent pixel via Image.get_pixel. The occupied bounds are a
	# conservative union of lingering and freshly crossed steel; preserve the
	# original world-grid scan order, exact region bytes, and inner sample.
	var active:=_active_trace_box()
	if not active.has_area():return
	var width:=blade.get_width()
	var bytes:=knight.sword_regions.get_data() if full_sword else blade.get_data()
	var motion:=PackedByteArray()
	if full_sword and sword_motion!=null and sword_motion_id==game.swing_id and not sword_motion_is_mace:
		motion=sword_motion.get_data()
	var has_motion:=not motion.is_empty()
	var torch_jab:bool=game._strike_weapon()=="torch"
	for enemy in enemy_poses:
		if enemy.last_hit==game.swing_id or enemy.hp<=0 or Bees.untouchable(enemy):
			continue
		# A tip-only contact may become a body contact in another rendered
		# pose before the physics tick resolves it. Never apply two hits.
		var prior:Vector2i=sword_touched.get(enemy,Vector2i(-1,Wardrobe.SwordZone.NONE))
		var previous:int=prior.y if prior.x==game.swing_id else Wardrobe.SwordZone.NONE
		if touched.get(enemy,-1)==game.swing_id and (not full_sword or previous==Wardrobe.SwordZone.BODY):
			continue
		var data:Array=enemy_poses[enemy]
		var overlap:=active.intersection(data[0])
		if not overlap.has_area():continue
		var body:=_body_contact_mask(enemy,data[1])
		var inv:Transform2D=data[2]
		var region:Rect2=data[3]
		var found_outer:=false
		var found_inner:=false
		var zone:=previous if full_sword else Wardrobe.SwordZone.NONE
		var first_point:=Vector2.ZERO
		var first_gap:=INF
		# trace_top and both mask bounds are even world coordinates. Native
		# sample centers are unchanged even when an enemy bound is fractional.
		var first:=Vector2i(((overlap.position-trace_top)*.5).floor())
		var last:=Vector2i(((overlap.end-trace_top)*.5).ceil())
		for y in range(first.y,last.y):
			var row:=y*width
			for x in range(first.x,last.x):
				var index:=row+x
				var hit:=Wardrobe.SwordZone.NONE
				if full_sword:
					var lingering:=int(bytes[index])
					var fresh:=int(motion[index]) if has_motion else 0
					# L8 values are exactly NONE=0, TIP=85, BODY=170 (or vice
					# versa by enum); preserve explicit body priority.
					if lingering==0 and fresh==0:continue
					hit=Wardrobe.SwordZone.BODY if lingering==Wardrobe.SwordZone.BODY*85 or fresh==Wardrobe.SwordZone.BODY*85 else Wardrobe.SwordZone.TIP
				elif bytes[index*4+3]<34:
					continue
				var pixel:=trace_top+Vector2(x*2+1,y*2+1)
				var point:Vector2=inv*pixel-data[4]+region.position
				if region.has_point(point) and body.get_bitv(Vector2i(point)):
					found_outer=true
					if torch_jab:
						var gap:=center.distance_squared_to(pixel)
						if gap<first_gap:
							first_gap=gap
							first_point=pixel
					if full_sword:
						if hit==Wardrobe.SwordZone.BODY:
							zone=hit
							break
						if hit==Wardrobe.SwordZone.TIP:zone=hit
					else:
						var inner_sample:=center+(pixel-center)/INNER_SCALE
						if box.has_point(inner_sample):
							var local:=Vector2i((inner_sample-trace_top)*.5)
							if bytes[(local.y*width+local.x)*4+3]>=34:
								found_inner=true
								if not torch_jab:break
			if not torch_jab and (found_inner or zone==Wardrobe.SwordZone.BODY):break
		if found_outer:
			touched[enemy]=game.swing_id
			# A torch jab is a single direct thrust. Rank the simultaneously
			# overlapped targets by their nearest physical contact, not list order.
			if torch_jab:
				contact_points[enemy]=first_point
				head_touched[enemy]=Vector2i(game.swing_id,roundi(first_gap))
			if full_sword:sword_touched[enemy]=Vector2i(game.swing_id,zone)
		if found_inner:inner_touched[enemy]=game.swing_id
	_trace_margin_enemies(full_sword,torch_jab)
var sparks: Array[Dictionary] = []
const Paving = preload("res://paving.gd")
const Masonry = preload("res://masonry.gd")
var paving := Paving.new()
var masonry := Masonry.new()
var giant := preload("res://regent_fade.gd").new()
var dust_motes: Array[Vector3] = []
const GroundDust=preload("res://ground_dust.gd")
var ground_dust:=GroundDust.new()
var horse_dust_distance:=GroundDust.STEP

func _dust_site(at:Vector2,source:Vector2)->bool:
	return game.incense_walkable(at) and game._clear_path(source,at) and wet_motion.liquid_at(at,tiles,paving)==WetMotion.DRY

func _dust_pair(foot:Vector2,axis:Vector2,width:float,strength:float,kind:String)->void:
	if not ground_dust.enabled:return
	var heading:=axis.normalized() if axis.length_squared()>.001 else Vector2.RIGHT
	for sign_value:float in [-1.,1.]:
		var at:=foot-heading*3.+heading.orthogonal()*width*sign_value
		ground_dust.emit(at,heading,strength,game.is_wilderness(),kind,func(p):return _dust_site(p,foot),sign_value if kind=="horse" else 0.)

func horse_braking_dust(before:Vector2,after:Vector2,axis:Vector2,braking:bool)->void:
	if not braking or not ground_dust.enabled:
		horse_dust_distance=GroundDust.STEP
		return
	var distance:=maxf(0.,(after-before).dot(axis))
	var steps:=GroundDust.cadence(horse_dust_distance,distance)
	horse_dust_distance=steps.y
	for i in int(steps.x):
		var foot:=before.lerp(after,float(i+1)/float(steps.x+1))-axis*15.
		_dust_pair(foot,axis,8.,.85,"horse")

func landing_dust(foe)->void:
	_dust_pair(foe.pos,foe.strike,minf(8.,foe.radius*.58),.68,"landing")

func enemy_impulse_dust(foe,before:Vector2,after:Vector2,axis:Vector2,active:bool,kind:String)->void:
	if not active or not ground_dust.enabled:
		foe.dust_distance=GroundDust.STEP
		return
	var distance:=maxf(0.,(after-before).dot(axis))
	var steps:=GroundDust.cadence(foe.dust_distance,distance)
	foe.dust_distance=steps.y
	for i in int(steps.x):
		var foot:=before.lerp(after,float(i+1)/float(steps.x+1))
		# Impacts stay modest; this is a scuff beneath the feet, not a
		# smoke effect. A wet depression uses the existing splash instead.
		ground_dust.emit(foot-axis*3.,axis,.35,game.is_wilderness(),kind,func(p):return _dust_site(p,foot))
var echoes: Array[Dictionary] = []

var tiles:=Paving.new()
const WetMotion=preload("res://wet_motion.gd")
var wet_motion:=WetMotion.new()
var wet_wave_bound:=false

func _wet_footsteps(dt:float)->void:
	tiles.thrown_water=game.throwables
	wet_motion.advance(dt)
	if game.hp>0:
		wet_motion.observe(0,game.player,game.dodge<=0. or game.jump_height()<=.5,1.,tiles,paving,dt)
	for foe in game.enemies:
		if foe.hp<=0.: continue
		var grounded:bool=not (foe.mode=="lunge" and not foe.dragon and foe.creature.is_empty()) and not game._leap_airborne(foe)
		wet_motion.observe(foe.get_instance_id(),foe.pos,grounded,clampf(float(foe.radius)/13.,.65,1.4),tiles,paving,dt)
	wet_motion.finish_tick()
	if not wet_motion.waves.is_empty():
		game.light.set_shader_parameter("wet_impulse_count",wet_motion.waves.size())
		game.light.set_shader_parameter("wet_impulses",wet_motion.shader_waves())
		wet_wave_bound=true
	elif wet_wave_bound:
		game.light.set_shader_parameter("wet_impulse_count",0)
		wet_wave_bound=false

var wear_amount:=1.
var chunks:Array[Dictionary]=[]
func set_wear(amount:float) -> void:
	if is_equal_approx(wear_amount,amount):return
	wear_amount=amount
	for node in [tiles,tiles.relief,masonry,masonry.materials]:
		node.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
	tiles.wear=amount
	tiles.queue_redraw()
	masonry.queue_redraw()

# Static, identical seed and resolution to the original per-floor bake.
static func make_weather_page(owner_node: Node) -> SubViewport:
	var field:=Masonry.page(owner_node,Vector2i(1024,1536))
	var bake:=ColorRect.new()
	bake.size=Vector2(field.size)*2.
	var weather:=ShaderMaterial.new()
	weather.shader=preload("res://weather.gdshader")
	weather.set_shader_parameter("seed",float(preload("res://weathering.gd").SEED%4096))
	bake.material=weather
	field.add_child(bake)
	return field

func _ready() -> void:
	# Pigment and registered relief are fixed. Blood and animated lights
	# remain live, so a hit never forces a rebuild of the floor.
	# The weather field is constant for all floors. Reuse the flow's single
	# pre-warmed page; standalone arena/diagnostic scenes have a fallback.
	var field: SubViewport
	var host: Node = get_tree().current_scene
	if is_instance_valid(host) and host.has_method("weather_texture_page"):
		field=host.weather_texture_page()
	else:
		field=make_weather_page(self)
	game.light.set_shader_parameter("weather_map",field.get_texture())
	# Generated floors occupy only a third of the historic arena atlas.
	# Crop both pigment and material pages to the same aligned world rect.
	if game.has_method("configure_paving"):
		game.configure_paving(tiles)
	var extent:=Rect2(0,-2000,1728,2600)
	if tiles.generated_bounds.has_area(): extent=tiles.generated_bounds
	var base := Masonry.page(self,Vector2i(extent.size*.5))
	var floor_data:=Masonry.page(self,base.size)
	tiles.relief=Node2D.new()
	tiles.relief.position=-extent.position
	floor_data.add_child(tiles.relief)
	game.light.set_shader_parameter("flagstones",floor_data.get_texture())
	game.light.set_shader_parameter("flagstone_bounds",Vector4(extent.position.x,extent.position.y,extent.size.x,extent.size.y))
	tiles.position=-extent.position
	base.add_child(tiles)
	var floor_art:=Sprite2D.new()
	floor_art.texture=base.get_texture()
	floor_art.centered=false
	floor_art.position=extent.position
	floor_art.scale=Vector2(2,2)
	floor_art.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	floor_art.show_behind_parent=true
	add_child(floor_art)
	masonry.build(self,game)
	game.light.set_shader_parameter("trail_sheet",knight.sweep_texture)
	game.light.set_shader_parameter("trail_shield_mask",knight.shield_cover_texture)
	game.zoom.set_shader_parameter("crest_sweep_mask",knight.shield_cover_texture)
	game.zoom.set_shader_parameter("crest_sweep_ink",knight.sweep_texture)
	paving.marks_only=true
	paving.relief=Node2D.new()
	paving.relief.show_behind_parent=true
	surfaces.add_child(paving.relief)
	paving.show_behind_parent = true
	add_child(paving)
	if game.is_wilderness():
		# Merge opaque masks before applying shared translucent pigment.
		var group:=CanvasGroup.new()
		group.show_behind_parent=true
		group.fit_margin=4.
		group.clear_margin=4.
		var shade:=ShaderMaterial.new()
		shade.shader=preload("res://expedition/solar_shadow_union.gdshader")
		group.material=shade
		add_child(group)
		outdoor_shadow_layer=Node2D.new()
		outdoor_shadow_layer.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		group.add_child(outdoor_shadow_layer)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://ink.gdshader")
	ink.set_shader_parameter("skeleton",REGENT)
	if game.has_regent:
		giant.prepare(REGENT,game.REGENT+Vector2(0,132))
		giant.register_sheet(IRON)
		giant.register_sheet(KNIGHT)
	material = ink
	surfaces.texture_filter = texture_filter
	surfaces.material = ink.duplicate()
	surfaces.material.set_shader_parameter("materials",true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for i in 240:
		dust_motes.append(Vector3(rng.randf()*1728,rng.randf()*552,rng.randf_range(0.3,1.3)))
	if game.has_regent and get_tree().has_meta("amphisbaena"):
		get_tree().remove_meta("amphisbaena")
		_start_duel.call_deferred()

func _unhandled_input(event: InputEvent) -> void:
	if preload("res://input_bindings.gd").pressed(event,"lighting"):
		directional = not directional
		queue_redraw()

func dragon_duel() -> void:
	get_tree().set_meta("amphisbaena",true)
	get_tree().reload_current_scene.call_deferred()

func _start_duel() -> void:
	game.player = Vector2(1402,322)
	game.direction = Vector2.RIGHT
	game.enemies.clear()
	game.wave = 2
	game._spawn()
	var beast = game.enemies.back()
	game.enemies.clear()
	game.enemies.append(beast)
	beast.pos = Vector2(1546,328)
	beast.cooldown = 1.45
	game.phase = game.Phase.FIGHT
	game.cursor = Vector2(1546,310)

func burst(at: Vector2, axis: Vector2, gold: bool) -> void:
	for i in (19 if gold else 39):
		var tint := Color("ffdda0") if i%2 else Color("de8f43")
		if not gold:
			tint = Color("9b2822") if i%3 else Color("5b1414")
		var v := axis.rotated(randf_range(-.83,.83))*randf_range(55,265)
		sparks.append({"pos":at,"v":v,"t":randf_range(0.12,0.38),"color":tint,"gold":gold})

func impact_sparks(at:Vector2,axis:Vector2,count:int)->void:
	for i in count:
		var tint:=Color("ff9e38") if i%3 else Color("c75b20")
		var v:=axis.rotated(randf_range(-.90,.90))*randf_range(70.,235.)
		sparks.append({"pos":at,"v":v,"t":randf_range(.12,.32),"color":tint,"gold":true})

func bleed(at:Vector2, severity:float, hit:bool) -> void:
	paving.bleed(at,severity,hit)

# Reuse the same atlas cell/pigment actually presented by the enemy renderer.
# Lazy image cache avoids repeated GPU readbacks during a crowded fight.
func _gore_source(d)->Dictionary:
	if d.creature=="bandit":
		var human=Bandits.render(d,game.clock,true)
		return {"image":human.pixels,"region":human.pixels.get_used_rect()}
	var tex:Texture2D
	var region:Rect2i
	var anchor:=Vector2.ZERO
	if d.dragon:
		tex=DRAGON
		region=dragon_cells[dragon_frame(d)]
		anchor=dragon_anchors[dragon_frame(d)]
	elif not d.creature.is_empty():
		var sheet:=_creature_sheet(d.creature)
		if sheet.is_empty(): return {}
		tex=sheet.texture
		var info:=creature_pose(d)
		var span:Vector2i=sheet.atlas.get_meta("clips")[info.clip]
		var frame:=clampi(floori(float(info.phase)*span.y),0,span.y-1)
		var heading:=posmod(roundi(Vector2(info.facing).angle()*8./TAU),8)
		var index:=(span.x+frame)*8+heading
		region=sheet.atlas.get_meta("cells")[index]
		anchor=sheet.atlas.get_meta("anchors")[index]
	else:
		tex=CHANTER if d.cantor else PENITENT
		var atlas:Resource=TURNS[tex]
		var info:=turning_enemy_pose(d)
		var span:Vector2i=atlas.get_meta("clips")[info.clip]
		var sides:int=atlas.get_meta("directions",ATLAS_STRIDE)
		var heading:=posmod(roundi(Vector2(info.facing).angle()*8./TAU),8)
		var frame:=clampi(floori(float(info.phase)*span.y),0,span.y-1)
		var index:=(span.x+frame)*sides+heading*sides/8
		region=atlas.get_meta("cells")[index]
		anchor=atlas.get_meta("anchors")[index]
	_collect_gore_image(tex)
	if not gore_source_images.has(tex): gore_source_images[tex]=tex.get_image()
	var image:Image=gore_source_images[tex]
	return {"image":image,"region":region,"anchor":anchor}

func begin_demon_dispersal(d)->void:
	var source:=_gore_source(d)
	if source.is_empty():return
	var native:Image=source.image.get_region(source.region)
	if native.is_compressed():native.decompress()
	d.demon_disperse=DemonDispersal.prepare(native,source.anchor,hash([d.pos,d.wound_seed]),game._enemy_sprite(d))

func _draw_demon_dispersal(d)->void:
	if mask_only or d.demon_disperse.is_empty():return
	var tex:=DemonDispersal.texture_frame(d.demon_disperse,1.-d.timer/DemonDispersal.DURATION)
	var at:Vector2=d.pos.snapped(Vector2.ONE*2.)-Vector2(d.demon_disperse.anchor)*2.
	# Use the exact native translucent ink path (same as Aetherial). The
	# ordinary wall-depth witness is still active, but there is no solid
	# material receiver or solar shadow for the vapour.
	draw_texture_rect(tex,Rect2(at,tex.get_size()*2.),false,view_clip_tint(Color(8.,1.,1.,1.)))

func gore_size(d)->float:
	if d.creature=="small_demon": return .52
	if d.dragon or d.creature=="drake": return 1.65
	return float(game.EnemyKind.profile(d.creature).get("gore",1.))

# Rejection sampling is exactly uniform over the opaque native texels,
# as was selecting from a full pixel-by-pixel palette. Avoid constructing
# every occupied pixel on a death frame just to emit a handful of chunks.
func _sample_gore_pigment(source:Dictionary)->Color:
	if not source.is_empty():
		var image:Image=source.image
		var region:Rect2i=source.region
		if region.has_area():
			for attempt in 96:
				var color:=image.get_pixel(randi_range(region.position.x,region.end.x-1),randi_range(region.position.y,region.end.y-1))
				if color.a<.85: continue
				color.a=1.
				return color
			# Preserve exact selection even for pathological near-empty cells.
			var choices:=PackedColorArray()
			for y in range(region.position.y,region.end.y):
				for x in range(region.position.x,region.end.x):
					var color:=image.get_pixel(x,y)
					if color.a<.85: continue
					color.a=1.
					choices.append(color)
			if not choices.is_empty(): return choices[randi()%choices.size()]
	return [Color("655348"),Color("aa8f72"),Color("402b28")][randi()%3]

func spill_bones(d,axis:Vector2)->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(d.pos)
	for i in 12:
		var pigment:=Color("ad9971").darkened(rng.randf_range(.04,.31))
		var fragment:=Image.create_empty(4,3,false,Image.FORMAT_RGBA8)
		for y in 3:
			for x in 4:
				if (x==0 or x==3) and y==1 or (x==1 or x==2):fragment.set_pixel(x,y,pigment.lightened(.1*(1.-float(y)/3.)))
		chunks.append({"p":d.pos,"v":axis.rotated(rng.randf_range(-PI,PI))*rng.randf_range(24.,62.),"h":rng.randf_range(8.,34.),"up":rng.randf_range(24.,70.),"r":4.,"t":0.,"color":pigment,"gore":false,"debris":true,"fragment":ImageTexture.create_from_image(fragment),"fragment_region":Rect2(0,0,4,3),"fragment_image":fragment})

# The body is still visible; no exploding skin or clothing fragments.
# Keep a restrained grounded pool and a few dark impact droplets.
func death_blood(d,axis:Vector2)->void:
	var size:=gore_size(d)
	paving.spill(d.pos,axis.normalized() if not axis.is_zero_approx() else Vector2.RIGHT,false,size*.58)
	for i in maxi(2,roundi(size*5.)):
		var v:=axis.rotated(randf_range(-1.9,1.9))*randf_range(24.,80.)
		sparks.append({"pos":d.pos-Vector2(0,14.*size),"v":v,"t":randf_range(.12,.24),"color":Color("692928"),"gold":false})

func spill_enemy(d,axis:Vector2)->void:
	if game.EnemyKind.demon_actor(d):return
	var size:=gore_size(d)
	var at:Vector2=d.pos
	var ray:=axis.normalized()
	if ray.length_squared()<.01: ray=Vector2.RIGHT
	var pool:Dictionary=paving.spill(at,ray,false,size)
	var source:=_gore_source(d)
	var count:=roundi(19.*size)
	var lift:=24.*size
	for i in count:
		var pigment:=_sample_gore_pigment(source)
		# Most fragments preserve skin/scales/cloth; the torn edges carry
		# a smaller amount of dark red shading, never a generic red cube.
		var dimensions:=Vector2i(maxi(2,roundi(randf_range(2.5,4.6)*sqrt(size))),maxi(2,roundi(randf_range(2.,4.)*sqrt(size))))
		var fragment:=Image.create_empty(dimensions.x,dimensions.y,false,Image.FORMAT_RGBA8)
		for y in dimensions.y:
			for x in dimensions.x:
				var p:=Vector2(x,y)
				var edge:=absf(p.x-(dimensions.x-1)*.5)/(dimensions.x*.5)+absf(p.y-(dimensions.y-1)*.5)/(dimensions.y*.5)
				if edge>1.18 or (edge>.85 and randf()<.25): continue
				var ink:=pigment.lightened(.14*(1.-float(y)/dimensions.y)).darkened(.14*float(y)/dimensions.y)
				if edge>.75 and randf()<.4: ink=ink.lerp(Color("762020"),.48)
				fragment.set_pixel(x,y,ink)
		# Pick a destination in the actual pool ellipse, not an arbitrary
		# explosion speed. Its vertical foreshortening matches the washes.
		# Keep some chunks in the middle and more toward the ragged edge.
		var target:Vector2=pool.center+ray.rotated(randf_range(-2.9,2.9))*Vector2(1.,.58)*float(pool.radius)*lerpf(.16,.88,sqrt(randf()))
		var spawn:=at+Vector2(randf_range(-5.,5.),randf_range(-3.,3.))*size
		var height:=lift*randf_range(.65,1.4)
		var ascent:=randf_range(40.,152.)*sqrt(size)
		# Existing gravity and bounce damping: first flight plus the
		# geometric series of damped hops. A one-tick allowance prevents
		# overshooting the pool from the discrete collision clock.
		var impact:=sqrt(ascent*ascent+1200.*height)
		var flight:=(ascent+impact)/600.
		var following_hops:=(2.*impact*.34/600.)*.54/(1.-.34*.54)
		var velocity:Vector2=(target-spawn)/(flight+following_hops+1./60.)
		chunks.append({"p":spawn,"v":velocity,"h":height,"up":ascent,"r":float(dimensions.x),"t":0.,
			"color":pigment,"gore":true,"gore_pool":pool,"fragment":ImageTexture.create_from_image(fragment),"fragment_image":fragment})
	for i in roundi(26.*size):
		var v:=ray.rotated(randf_range(-2.9,2.9))*randf_range(45.,210.)*sqrt(size)
		sparks.append({"pos":at-Vector2(0,lift*.63),"v":v,"t":randf_range(.12,.34),"color":Color("9b2822") if i%3 else Color("54141a"),"gold":false})

static var prop_fragment_pixels:Dictionary={}

func burst_prop(prop:Dictionary,axis:Vector2,count:=18) -> void:
	if not DungeonProps.load_atlases(): return
	var sprite:=DungeonProps.cell(prop)
	var image:=DungeonProps.atlas_image(prop)
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash([prop.id,game.swing_id])
	var texture:=DungeonProps.atlas_texture(prop)
	var key:=[texture.get_instance_id(),sprite.position]
	if not prop_fragment_pixels.has(key):
		var occupied:Array[Vector2i]=[]
		for y in range(sprite.position.y+2,sprite.end.y-2):
			for x in range(sprite.position.x+2,sprite.end.x-2):
				var p:=Vector2i(x,y)
				if image.get_pixelv(p).a>.5: occupied.append(p)
		prop_fragment_pixels[key]=occupied
	var pixels:Array=prop_fragment_pixels[key]
	if pixels.is_empty(): return
	for i in count:
		var p:Vector2i=pixels[rng.randi_range(0,pixels.size()-1)]
		var size:=Vector2i(rng.randi_range(2,4),rng.randi_range(2,4))
		var rect:=Rect2i(p-size/2,size).intersection(sprite)
		var fragment:=image.get_region(rect)
		var tint:=image.get_pixelv(p)
		var at:=Vector2(prop.position)
		var v:=axis.rotated(rng.randf_range(-2.2,2.2))*rng.randf_range(42.,170.)
		chunks.append({"p":at,"v":v,"h":maxf(8.,DungeonProps.height(prop)*.65),"up":rng.randf_range(45.,138.),"r":float(size.x),"t":0.,
			"color":tint,"debris":true,"fragment":texture,"fragment_region":Rect2(rect),"fragment_image":fragment})

func afterimage(at: Vector2, facing: Vector2) -> void:
	echoes.append({"pos":at,"face":facing,"flip":1 if facing.x >= 0 else -1,"t":0.16})
	sparks.append({"pos":at,"v":Vector2(randf_range(-17,17),-22),"t":0.21,"color":Color("857b68"),"gold":false})

func advance(dt: float) -> void:
	ground_dust.advance(dt)
	_wet_footsteps(dt)
	burn_visuals.advance(dt,game)
	poison_visuals.advance(dt,self)
	var clear_debris_cells:Dictionary={}
	for i in range(chunks.size()-1,-1,-1):
		var c:=chunks[i]
		c.t+=dt
		c.up-=600.*dt
		c.h+=c.up*dt
		var goal:Vector2=c.p+c.v*dt
		c.p=game.resolve_debris(goal,clear_debris_cells)
		if c.p.distance_to(goal)>.2:c.v*=-.42
		if c.h<=0.:
			c.h=0.
			c.up*=-.34
			c.v*=.54
			var debris:bool=c.get("debris",false)
			if not debris: paving.bleed(c.p,.5,false)
			if c.up<24. or c.t>1.:
				if debris or c.get("gore",false):
					# Persist the sampled native grains as solid fragments.
					# Gore additionally bleeds at each bounce above.
					var fragment:Image=c.fragment_image
					for y in fragment.get_height():
						for x in fragment.get_width():
							var ink:=fragment.get_pixel(x,y)
							if ink.a>.5:
								ink.a=1.
								paving._mark(Vector2(c.p)+(Vector2(x,y)-Vector2(fragment.get_size())*.5)*2.,2.,2.,ink.darkened(.28),true)
					paving.queue_redraw()
				else: paving._mark(c.p,c.r*2.,c.r,c.color.darkened(.27),true)
				chunks.remove_at(i)
	# Previously debris-only rooms could grow without the blood-hit budget.
	if paving.remains.size()>4800:
		paving.remains=paving.remains.slice(maxi(350,paving.remains.size()-4450))
		paving.queue_redraw()
	giant.advance(dt)
	game.light.set_shader_parameter("bone_opacity",giant.opacity)
	for i in range(echoes.size()-1,-1,-1):
		echoes[i].t -= dt
		if echoes[i].t <= 0:
			echoes.remove_at(i)
	for i in range(sparks.size()-1,-1,-1):
		var s := sparks[i]
		s.t -= dt
		s.pos += s.v * dt
		s.v.y += 230*dt
		if s.t <= 0:
			sparks.remove_at(i)

# Subdivide the light grid once for the small ellipses touching the ground.
# Contact shade is pigment only: blending black into categorical material
# IDs can turn a wet blood texel (.32) into an emissive flame (.27).
# Physical casters already attenuate the world lights and reflected light.
func _shadow_disk(center: Vector2, radius: Vector2, opacity: float, cell: int) -> void:
	var color:=Color(0,0,0,opacity)
	for rect:Rect2 in ContactShadow.disk_rows(center,radius,cell):
		draw_rect(rect,color)

func _shade(p: Vector2, size: float, opacity:=1.) -> void:
	if game.is_wilderness():return # The exact sun projection is submitted with the actual pose.
	var sunlight:float=game.daylight() if game.has_method("daylight") else 0.
	var contact_strength:=lerpf(1.,.36,sunlight)
	var away: Vector2 = p - game.player - game.flame_offset
	if p!=game.player and away.length() > 5 and away.length() < 300:
		var strength: float = game.flame_power*(1.0 - smoothstep(25.0,235.0*game.flame_power,away.length()))
		var axis := away.normalized()
		for i in 5:
			_shadow_disk(p+axis*(i+1)*size*.36*game.flame_power,Vector2(1,0.72)*size*(0.78-i*0.047),0.23*strength*lerpf(1.,.15,sunlight)*opacity,game.LIGHT_CELL)
	if p==game.player:
		p-=game.flame_offset*.25
	var contact_cell: int = game.LIGHT_CELL
	_shadow_disk(p,ContactShadow.ASPECT*size*ContactShadow.OUTER_SCALE,ContactShadow.OUTER_ALPHA*contact_strength*opacity,contact_cell)
	_shadow_disk(p,ContactShadow.ASPECT*size,ContactShadow.INNER_ALPHA*contact_strength*opacity,contact_cell)

func _submit_solar_shadow(foot:Vector2,key:Variant,info:Dictionary,_contact:=0.,opacity:=1.)->void:
	if info.is_empty() or outdoor_shadow_layer==null or game.daylight()<=0.:return
	var canvas:=outdoor_shadow_layer.get_canvas_item()
	var at:Vector2=(foot+Vector2(info.offset)).snapped(Vector2(2,2))
	outdoor_shadow_draw_refs.append(info.texture)
	RenderingServer.canvas_item_add_texture_rect(canvas,Rect2(at,info.size),info.texture.get_rid(),false,Color(1.,1.,1.,opacity))
	var record:Dictionary={"key":key,"foot":foot,"size":info.size,"solar":info.solar}
	if opacity<1.:record.opacity=opacity
	outdoor_shadow_records.append(record)

func submit_solar_rock(foot:Vector2,radius:float,solar:Vector2)->void:
	# Low boulders sweep their own footprint into the same opaque union.
	if outdoor_shadow_layer==null or game.daylight()<=0.:return
	var canvas:=outdoor_shadow_layer.get_canvas_item()
	for fraction:float in [0.,.25,.5,.75,1.]:
		for rect:Rect2 in ContactShadow.disk_rows(foot+solar*radius*fraction,Vector2(radius,radius*.55),2):
			RenderingServer.canvas_item_add_rect(canvas,rect,Color.WHITE)

static func solar_rig_key(model,air_height:float,solar_slot:int)->Array:
	# Render signatures contain large PackedByteArray appearance/material
	# values. Hash their lossless immutable state directly, rather than
	# stringify every byte into a decimal list on each visible actor draw.
	# Wardrobe replaces last (and its serialized values) instead of mutating
	# it, so keys for prior poses remain valid and reusable across turns.
	return ["rig",model.get_instance_id(),model.last,roundi(air_height*.5),solar_slot]

func _touch_solar_shadow(key:Variant)->bool:
	if not solar_shadow_cache.has(key):return false
	var cast:Dictionary=solar_shadow_cache[key]
	# Hits are recent use, not merely recent insertion. A new pose must
	# never evict a still-hot standing horse, actor or static light cast.
	solar_shadow_cache.erase(key)
	solar_shadow_cache[key]=cast
	return true

func _cached_image_solar(foot:Vector2,model,air_height:=0.,contact:=10.)->void:
	if outdoor_shadow_layer==null or game.daylight()<=0.:return
	var key:=solar_rig_key(model,air_height,game.solar_slot())
	if not _touch_solar_shadow(key):
		if solar_shadow_cache.size()>=220:solar_shadow_cache.erase(solar_shadow_cache.keys()[0])
		var started:=Time.get_ticks_usec()
		solar_shadow_cache[key]=WildernessArt.image_shadow(model.pixels,Vector2(model.ANCHOR),game.solar_vector(),roundf(air_height*.5)*2.)
		var elapsed:=Time.get_ticks_usec()-started
		solar_bake_count+=1
		solar_bake_usec+=elapsed
		solar_bake_peak_usec=maxi(solar_bake_peak_usec,elapsed)
	_submit_solar_shadow(foot,key,solar_shadow_cache[key],contact)

func _cached_atlas_solar(foot:Vector2,tex:Texture2D,region:Rect2,pose:Transform2D,dest:Vector2,contact:=10.,opacity:=1.)->void:
	if outdoor_shadow_layer==null or game.daylight()<=0.:return
	foot=foot.snapped(Vector2(2,2))
	var key:=str(["atlas",tex.get_instance_id(),region,pose.x,pose.y,pose.origin-foot,game.solar_slot()])
	if not _touch_solar_shadow(key):
		if solar_shadow_cache.size()>=220:solar_shadow_cache.erase(solar_shadow_cache.keys()[0])
		var started:=Time.get_ticks_usec()
		solar_shadow_cache[key]=WildernessArt.atlas_shadow(_mask(tex),region,pose,dest,foot,game.solar_vector())
		var elapsed:=Time.get_ticks_usec()-started
		solar_bake_count+=1
		solar_bake_usec+=elapsed
		solar_bake_peak_usec=maxi(solar_bake_peak_usec,elapsed)
	_submit_solar_shadow(foot,key,solar_shadow_cache[key],contact,opacity)

func _cached_snake_solar(foot:Vector2,actor)->void:
	if outdoor_shadow_layer==null or game.daylight()<=0.:return
	var info:=enemy_shadow_pose(actor)
	if info.is_empty():return
	var kind:String=actor.creature
	var key:=["crow" if kind=="crow" else "serpent",kind,info.frame,info.heading,game.solar_slot()]
	if not _touch_solar_shadow(key):
		if solar_shadow_cache.size()>=220:solar_shadow_cache.erase(solar_shadow_cache.keys()[0])
		var started:=Time.get_ticks_usec()
		solar_shadow_cache[key]=SnakeSolar.cast(kind,info.frame,info.heading,game.solar_vector())
		var elapsed:=Time.get_ticks_usec()-started
		solar_bake_count+=1
		solar_bake_usec+=elapsed
		solar_bake_peak_usec=maxi(solar_bake_peak_usec,elapsed)
	_submit_solar_shadow(foot,key,solar_shadow_cache[key])

func _aetherial_texture(actor,tex:Texture2D,region:Rect2,scale_by:float,squash:float)->Texture2D:
	var model=actor.bandit_rig if actor.creature=="bandit" else actor.skeleton_rig if Skeletons.modular(actor) else null
	if model!=null:
		var key:=[model.last,actor.aetherial]
		var found:Dictionary=aetherial_modular.get(actor,{})
		if found.get("key")==key:return found.texture
		var ghost:=ImageTexture.create_from_image(Aetherial.image(model.pixels,actor.aetherial))
		aetherial_modular[actor]={"key":key,"texture":ghost}
		return ghost
	var extent:=Vector2i((region.size*Vector2(scale_by,scale_by*squash)*.5).round()).max(Vector2i.ONE)
	var key:=[tex,Rect2i(region),extent,actor.aetherial]
	if aetherial_atlas.has(key):return aetherial_atlas[key]
	_collect_gore_image(tex)
	if not gore_source_images.has(tex):gore_source_images[tex]=tex.get_image()
	var source:Image=gore_source_images[tex].get_region(Rect2i(region))
	if source.get_size()!=extent:source.resize(extent.x,extent.y,Image.INTERPOLATE_LANCZOS)
	var ghost:=ImageTexture.create_from_image(Aetherial.image(source,actor.aetherial))
	if aetherial_atlas.size()>=128:aetherial_atlas.erase(aetherial_atlas.keys()[0])
	aetherial_atlas[key]=ghost
	return ghost

func _pose(at: Vector2, tex: Texture2D, region: Rect2, pivot: float, scale_by: float, flip: float, tint: Color, squash := 1.0, tilt := 0.0, tag := 0.4, response: Texture2D = null) -> void:
	var dest := Rect2(Vector2(-pivot,-region.size.y),region.size)
	var pose := Transform2D(tilt,Vector2(scale_by*flip,scale_by*squash),0.0,at.snapped(Vector2(2,2)))
	if game.has_regent and (tex==IRON or tex==KNIGHT or tex==knight.art):
		giant.sample(Rect2(game.camera,game.view_size),tex,region,pose,dest)
	if tag>=.59:
		var id:=roundi((tag-.59)/.027)
		if game.enemies[id].creature not in ["bandit","idol"] and not Skeletons.modular(game.enemies[id]):_warm_gore_source(tex)
		enemy_poses[game.enemies[id]]=[pose*dest,tex,pose.affine_inverse(),region,dest.position]
	if mask_only: return
	actor_draw_refs.append(tex)
	if response!=null:actor_draw_refs.append(response)
	if outdoor_shadow_layer!=null:
		if tex==knight.art and tint.a>.99:
			_cached_image_solar(game.player+Vector2(game.mount_rider_offset().x,0.),knight,game.jump_height()-game.mount_rider_offset().y,10.)
		elif tag>=.59:
			var id:=roundi((tag-.59)/.027)
			if id>=0 and id<game.enemies.size():
				var actor=game.enemies[id]
				if actor.creature=="bandit" and actor.bandit_rig!=null:_cached_image_solar(actor.pos,actor.bandit_rig,0.,10.)
				elif Skeletons.modular(actor) and actor.skeleton_rig!=null:_cached_image_solar(actor.pos,actor.skeleton_rig,0.,9.)
				elif actor.creature=="crow" or actor.creature in SnakeSolar.IDS:_cached_snake_solar(actor.pos,actor)
				else:_cached_atlas_solar(actor.pos,tex,region,pose,dest.position,maxf(6.,actor.radius*.7),Bees.opacity(actor))
		elif tex==KNIGHT or tex==IRON:
			_cached_atlas_solar(game.player,tex,region,pose,dest.position,10.)
	# Keep physical contacts and authored depth. Both spectral states
	# are translucent pigment over the existing receiver material.
	if tag>=.59:
		var ghost_actor=game.enemies[roundi((tag-.59)/.027)]
		if Aetherial.active(ghost_actor.aetherial):
			var ghost:=_aetherial_texture(ghost_actor,tex,region,scale_by,squash)
			actor_draw_refs.append(ghost)
			var source:=Rect2(Vector2.ZERO,ghost.get_size())
			draw_set_transform_matrix(pose)
			draw_texture_rect_region(ghost,dest,source,view_clip_tint(Color(8.,1.,1.,tint.a)))
			draw_set_transform(Vector2.ZERO)
			return
	# Mark only the real living actor pigment draw, never the material pass,
	# horse, afterimages, followers or unrelated props. The ink shader mixes
	# RGB inside the original sampled sprite alpha (one draw, no halo quad).
	var burning:=false
	var poisoned:=false
	var wound:=0.
	var wound_seed:=0
	if tag>=.59:
		var actor=game.enemies[roundi((tag-.59)/.027)]
		burning=actor.hp>0. and Burn.active(actor)
		poisoned=actor.hp>0. and Poison.active(actor)
		# Flesh receives a stable native pigment stain. No new atlas,
		# material tag or emissions; bone and swarms have no body to stain.
		if game.EnemyKind.bleeds(actor) and actor.creature!="bat_swarm" and actor.max_hp>0.:
			wound=.48*clampf(1.-actor.hp/actor.max_hp,0.,1.)
			wound_seed=actor.wound_seed
	elif tint.a>=1. and (tex==knight.art or tex==KNIGHT or tex==IRON) and game.hp>0.:
		burning=Burn.active(game)
		poisoned=Poison.active(game)
	var pigment:=tint
	if wound>0.001:pigment.r=16.+float(wound_seed)*2.+wound
	if burning:pigment.b+=Burn.OVERLAY_MARKER
	if poisoned:pigment.b+=Poison.OVERLAY_MARKER
	draw_set_transform_matrix(pose)
	draw_texture_rect_region(tex,dest,region,view_clip_tint(pigment))
	draw_set_transform(Vector2.ZERO)
	# Emit both commands together, preserving depth, coverage and flipping.
	# Damage flashes, dust and warnings are absent from the material buffer.
	RenderingServer.canvas_item_add_set_transform(surface_canvas,pose)
	RenderingServer.canvas_item_add_texture_rect_region(surface_canvas,dest,(response if response else MAPS[tex]).get_rid(),region,view_clip_tint(Color(1,1,tag,tint.a)))
	RenderingServer.canvas_item_add_set_transform(surface_canvas,Transform2D.IDENTITY)

const PROP_SURFACE := .215
const FLAME_SURFACE := .27
const LIT_CANDLE := .22

func _fixture_material(support: int, flame := false, lift := 0., lit_candle := false) -> Color:
	var surface := LIT_CANDLE if lit_candle else PROP_SURFACE
	return Color(clampf(lift/100.,0.,1.),float(support+1)/32.,FLAME_SURFACE if flame else surface)

# Project both edges of each native row. UVs, relief and color share vertices.
func draw_mount(texture: Texture2D, fixture: Dictionary, lift: float) -> void:
	var size := texture.get_size()
	var host: int = fixture.wall
	var data := _fixture_material(host,false,lift)
	data.a = data.g
	data.g += .25/32.
	var color := Color(1.,1.,0.,data.a)
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in range(int(size.y)+1):
		var z := lift+2.*(size.y-row)
		for side in [0,1]:
			var base: Vector2 = fixture.sill+Vector2((2.*side-1.)*size.x,0)
			vertices.append(game.project_wall(base,z))
			uv.append(Vector2(side,row/size.y))
		if row>0:
			var i := 2*row
			indices.append_array(PackedInt32Array([i-2,i-1,i,i,i-1,i+1]))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,vertices,PackedColorArray([color]),uv,
		PackedInt32Array(),PackedFloat32Array(),texture.get_rid())
	RenderingServer.canvas_item_add_triangle_array(surface_canvas,indices,vertices,PackedColorArray([data]),uv,
		PackedInt32Array(),PackedFloat32Array(),texture.get_rid())

func draw_prop_sprite(texture: Texture2D, dest: Rect2, support := -1, brightness := Vector2.ONE,
		region := Rect2(), flame := false, lift := 0., lit_candle := false, mounted := false) -> void:
	var source := region if region.has_area() else Rect2(Vector2.ZERO,texture.get_size())
	# The ink pass uses zero blue with both other channels at least one
	# to distinguish native, opaque prop texels from filtered actor art.
	var pigment := Color(brightness.x,brightness.y,0.)
	var metadata := _fixture_material(support,flame,lift,lit_candle)
	if mounted:
		# Both passes decode the host wall from the unused tint alpha.
		pigment.a = metadata.g
		metadata.a = metadata.g
		# A quarter slot survives RGBA8 while rounding to the same wall ID.
		metadata.g += .25/32.
	draw_texture_rect_region(texture,dest,source,pigment)
	RenderingServer.canvas_item_add_texture_rect_region(surface_canvas,dest,texture.get_rid(),source,metadata)

# Upright, freestanding fixture art can have appreciable vertical height.
# Preserve native pigment and interpolate only the material's receiver
# height from actual ground level up the sprite, in a single mesh. The
# cauldron uses this for suspended ironwork; ordinary sprites are unchanged.
func draw_raised_prop_sprite(texture:Texture2D,dest:Rect2,ground_y:float)->void:
	draw_texture_rect(texture,dest,false,Color(1.,1.,0.))
	var top:=dest.position.y
	var bottom:=dest.end.y
	var rows:Array[float]=[top]
	for clamp_y:float in [ground_y-100.,ground_y]:
		if clamp_y>top and clamp_y<bottom:rows.append(clamp_y)
	rows.append(bottom)
	var vertices:=PackedVector2Array()
	var uvs:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	for i in rows.size():
		var y:float=rows[i]
		var lift:=clampf(ground_y-y,0.,100.)
		var v:float=(y-top)/dest.size.y
		for side in [0.,1.]:
			vertices.append(Vector2(lerpf(dest.position.x,dest.end.x,side),y))
			uvs.append(Vector2(side,v))
			colors.append(_fixture_material(-1,false,lift))
		if i>0:
			var a:=i*2
			indices.append_array(PackedInt32Array([a-2,a-1,a,a-1,a+1,a]))
	RenderingServer.canvas_item_add_triangle_array(surface_canvas,indices,vertices,colors,uvs,PackedInt32Array(),PackedFloat32Array(),texture.get_rid())

# Draw one registered full-normal prop. Pigment uses native nearest
# sampling; the material pass packs normal, height and owner in RGBA8.
func draw_solid_prop(prop:Dictionary,index:int) -> void:
	if prop.has("fallen_warrior"):
		if not fallen_warrior_textures.has(prop.id):fallen_warrior_textures[prop.id]=Skeletons.remains_texture(prop.fallen_warrior)
		var tex:Texture2D=fallen_warrior_textures[prop.id]
		var foot:Vector2=prop.position
		draw_prop_sprite(tex,Rect2((foot-Vector2(Skeletons.Rig.ANCHOR)*2.).snapped(Vector2(2,2)),tex.get_size()*2.),-1)
		return
	if not DungeonProps.load_atlases(): return
	var dest:=DungeonProps.dest(prop)
	var source:=Rect2(DungeonProps.cell(prop))
	if outdoor_shadow_layer!=null:
		var pose:=Transform2D(0.,Vector2(2.,2.),0.,dest.position)
		_cached_atlas_solar(prop.position,DungeonProps.atlas_texture(prop),source,pose,Vector2.ZERO,8.)
	draw_texture_rect_region(DungeonProps.atlas_texture(prop),dest,source,view_clip_tint(Color(1.,1.,0.)))
	var metadata:=Color(float(index)/255.,1.,.235)
	RenderingServer.canvas_item_add_texture_rect_region(surface_canvas,dest,DungeonProps.atlas_texture(prop,true).get_rid(),source,view_clip_tint(metadata))

# Keep each terminal body until the actual map is discarded/regenerated.
# The offscreen custom texture cache is bounded, never the body registry.
# A prone body is a noninteractive ground decal, not a blocking live actor.
func remember_fallen_body(d)->void:
	if game.EnemyKind.demon_actor(d) or game._enemy_sprite(d) in ["bee_swarm","bat_swarm"]:return
	if not fallen_bodies.has(d):fallen_bodies.append(d)

func terminal_body_visible(d,view:Rect2)->bool:
	return view.grow(600. if d.boss_one else 180.).has_point(d.pos) and (not game.has_method("draw_wall_details") or game.in_sight(d.pos))

func release_offscreen_terminal_art(d)->void:
	# Only the stable pose/outfit/anchor remains necessary after collapse.
	# Preserve a warm visible rig until its normal final-art draw; unseen
	# corpses should not keep full pose sheets or intermediate rubble frames.
	if d.bandit_rig==null and d.skeleton_rig==null and d.idol_collapse.is_empty():return
	if terminal_body_visible(d,Rect2(game.camera,game.view_size).grow(4.)):return
	_discard_terminal_intermediates(d)

func _discard_terminal_intermediates(d)->void:
	d.bandit_rig=null;d.skeleton_rig=null
	d.idol_collapse.clear()

func _final_body_art(d)->Dictionary:
	if not d.terminal_atlas_art.is_empty():return d.terminal_atlas_art
	if fallen_body_art.has(d):return fallen_body_art[d]
	var texture:Texture2D
	var region:Rect2
	var pivot:Vector2
	var scale_by:=6. if d.boss_one else 2.
	if d.creature=="idol":
		if d.idol_collapse.is_empty():begin_idol_collapse(d)
		var final:=IdolCollapse.frame(d.idol_collapse,1.)
		texture=final.ink;region=Rect2(Vector2.ZERO,texture.get_size());pivot=Vector2(IdolCollapse.ANCHOR)
		if d.timer<=0.:d.idol_collapse.clear()
	elif d.creature=="bandit" or Skeletons.modular(d):
		var model=Bandits.render(d,game.clock) if d.creature=="bandit" else Skeletons.render(d,game.clock,d.recoil_facing)
		texture=ImageTexture.create_from_image(model.pixels);region=Rect2(Vector2.ZERO,texture.get_size());pivot=Vector2(model.ANCHOR)
		# Keep only the final texture, not an entire modular pose cache.
		d.bandit_rig=null;d.bandit_body=null;d.skeleton_rig=null;d.skeleton_body=null
	elif d.dragon:
		var index:=dragon_frame(d)
		texture=DRAGON;region=Rect2(dragon_cells[index]);pivot=dragon_anchors[index]
	else:
		var sheet:=_creature_sheet(d.creature)
		if sheet.is_empty():return {}
		var info:=creature_pose(d)
		var span:Vector2i=sheet.atlas.get_meta("clips")[info.clip]
		var heading:=posmod(roundi(Vector2(info.facing).angle()*8./TAU),8)
		var index:=(span.x+span.y-1)*8+heading
		texture=sheet.texture;region=Rect2(sheet.atlas.get_meta("cells")[index]);pivot=sheet.atlas.get_meta("anchors")[index]
	var result:Dictionary={"texture":texture,"region":region,"pivot":pivot,"scale":scale_by}
	# The atlas is already shared with living actors; its crop descriptor
	# owns no new GPU texture. Keep it with the terminal record instead of
	# letting dozens of animal corpses evict expensive unique outfit art.
	if d.creature!="idol" and d.creature!="bandit" and not Skeletons.modular(d):
		d.terminal_atlas_art=result
	else:
		fallen_body_art[d]=result
	return result

func _trim_fallen_art(cache:Dictionary,visible:Dictionary)->void:
	# RenderServer commands must not reference freed textures. Only evict
	# crops that are not in the current submitted frame; a deliberately
	# crowded Admin-spawned scene may have a working set larger than 64.
	var limit:=maxi(FALLEN_ART_CACHE_LIMIT,visible.size())
	if cache.size()<=limit:return
	for key in cache.keys():
		if not visible.has(key):cache.erase(key)
		if cache.size()<=limit:break

func _draw_final_body(d)->void:
	var posed:=_final_body_art(d)
	if posed.is_empty():return
	var ink:=Color.WHITE
	if game.EnemyKind.bleeds(d):ink.r=16.+float(d.wound_seed)*2.+.48
	_draw_ground_body_art(d.pos,posed,ink,.08 if d.creature=="bandit" else .12)

func _draw_ground_body_art(at:Vector2,posed:Dictionary,ink:Color,relief:float)->void:
	var region:Rect2=posed.region
	var pivot:Vector2=posed.pivot
	var scale_by:float=posed.scale
	# Same native transform and stable wound pattern as the final animated
	# frame. Ground-only material and no solid caster after the collapse.
	# Projected masonry and living entities render above this decal.
	var dest:=Rect2(Vector2(-pivot.x,-region.size.y),region.size)
	var pose:=Transform2D(0.,Vector2.ONE*scale_by,0.,(at+Vector2(0.,scale_by*(region.size.y-pivot.y))).snapped(Vector2(2,2)))
	draw_set_transform_matrix(pose)
	draw_texture_rect_region(posed.texture,dest,region,ink)
	draw_set_transform(Vector2.ZERO)
	RenderingServer.canvas_item_add_set_transform(surface_canvas,pose)
	RenderingServer.canvas_item_add_texture_rect_region(surface_canvas,dest,posed.texture.get_rid(),region,Color(relief,0,.212))
	RenderingServer.canvas_item_add_set_transform(surface_canvas,Transform2D.IDENTITY)

# Use the same detached rig and outfit as the real companion. A cache miss
# is built only when the corpse is within view, not while loading a floor.
func _final_follower_art(id:String,body:Dictionary)->Dictionary:
	if follower_body_art.has(id):return follower_body_art[id]
	var rig
	match str(body.get("body","male")):
		"female":rig=preload("res://female_studio_rig.gd").new()
		"elder","elderly":rig=preload("res://elderly_studio_rig.gd").new()
		"dog":rig=preload("res://expedition/dog_follower_rig.gd").new()
		_:rig=preload("res://expedition/follower_visual_rig.gd").new()
	rig.look.merge(body.look,true)
	var final_frame:int=rig.frame_count("Fall")-1 if body.body=="dog" else MortalBlood.FRAMES-1
	rig.render("Fall",final_frame,int(body.heading),0.)
	var texture:=ImageTexture.create_from_image(rig.pixels)
	var result:Dictionary={"texture":texture,"region":Rect2(Vector2.ZERO,texture.get_size()),"pivot":Vector2(rig.ANCHOR),"scale":2.}
	follower_body_art[id]=result
	return result

# Prone bodies are real floor props, not enemy actors (no hitboxes,
# combat tags, artificial walls or light emitters).
func draw_ground_corpse(body:Dictionary)->void:
	if body.get("sprite","")=="drake":
		var sheet:=_creature_sheet("drake")
		if not sheet.is_empty():
			var atlas:Resource=sheet.atlas
			var span:Vector2i=atlas.get_meta("clips")["Fall"]
			var index:=(span.x+span.y-1)*8+posmod(int(body.get("heading",0)),8)
			var region:=Rect2(atlas.get_meta("cells")[index])
			var pivot:Vector2=atlas.get_meta("anchors")[index]
			var foot:Vector2=body.position
			draw_prop_sprite(sheet.texture,Rect2((foot-pivot*2.).snapped(Vector2(2,2)),region.size*2.),-1,Vector2.ONE,region)
		return
	var source:=CorpseLoot.cell(body)
	var size:=source.size*2.
	var foot:Vector2=body.position
	draw_prop_sprite(CorpseLoot.SHEET,Rect2((foot-size*.5).snapped(Vector2(2,2)),size),-1,Vector2.ONE,source)

# Snapshot falling debris as ground marks, without stopping the live
# particle animation. A rapid transition cannot lose unsettled fragments.
func snapshot_remains(compact:=false)->Array:
	var marks:Array=paving.remains.duplicate()
	for c:Dictionary in chunks:
		var at:Vector2=c.p
		if c.get("debris",false) or c.get("gore",false):
			var fragment:Image=c.fragment_image
			for y in fragment.get_height():
				for x in fragment.get_width():
					var ink:=fragment.get_pixel(x,y)
					if ink.a>.5:
						ink.a=1.
						var p:=at+(Vector2(x,y)-Vector2(fragment.get_size())*.5)*2.
						marks.append({"rect":Rect2((p-Vector2.ONE).snapped(Vector2(2,2)),Vector2(2,2)),"color":ink.darkened(.28),"decorative":true})
		else:
			var size:=Vector2(maxf(2.,c.r*2.),maxf(2.,c.r)).snapped(Vector2(2,2))
			marks.append({"rect":Rect2((at-size*.5).snapped(Vector2(2,2)),size),"color":c.color.darkened(.27),"decorative":true})
	# Keep snapshots bounded like the existing blood-mark budget.
	# In-flight fragments count toward the same cap, not a second list.
	if compact and marks.size()>768:
		# Retain blood washes, splashes and footprints, but limit cosmetic
		# solid fragments persisted between visits. Live art is unchanged.
		var retained:Array=[]
		var fragments:=0
		for i in range(marks.size()-1,-1,-1):
			var mark:Dictionary=marks[i]
			if mark.get("decorative",false):
				if fragments>=768: continue
				fragments+=1
			retained.append(mark)
		retained.reverse()
		marks=retained
	return marks.slice(marks.size()-4800) if marks.size()>4800 else marks

# A sparse, unlit native ground trace identifies a death even if its loot
# has been claimed. No physical body, outline, collision, or light source.
func draw_death_site(foot:Vector2)->void:
	var at:=foot.snapped(Vector2.ONE*2.)
	for p:Vector2 in [Vector2(-6,0),Vector2(-4,-2),Vector2(-2,0),Vector2(0,-2),Vector2(2,0),Vector2(4,2),Vector2(6,0)]:
		var cell:=Rect2(at+p,Vector2.ONE*2.)
		draw_rect(cell,Color("3c3028") if absf(p.x)>3. else Color("52423a"))
		RenderingServer.canvas_item_add_rect(surface_canvas,cell,Color(0.,0.,.212))

func draw_death_flies(foot:Vector2,record:Dictionary)->void:
	var body:=Rect2(foot-Vector2(12,5),Vector2(24,10))
	for pixel:Dictionary in preload("res://stinky_status.gd").pixels(record,body):
		var at:Vector2=pixel.position
		var cell:=Rect2(at,Vector2.ONE*2.)
		draw_rect(cell,pixel.color)
		RenderingServer.canvas_item_add_rect(surface_canvas,cell,Color(clampf((foot.y-at.y)/100.,0.,1.),0.,.212))

func draw_loot_drop(foot:Vector2) -> void:
	var tex:=DungeonProps.loot_icon()
	var size:=tex.get_size()*2.
	draw_prop_sprite(tex,Rect2((foot-size*.5).snapped(Vector2(2,2)),size))

# Draw one actual native texel in the paired ink/material buffers. A wall
# spark has the same host clip as its flame; carried embers are covered by
# the ordinary later foreground walls and actors, not painted as HUD pixels.
func draw_torch_spark(spark:Dictionary,support:=-1,lift:=0.,mounted:=false) -> void:
	var dest:=Rect2(Vector2(spark.position),Vector2(2,2))
	draw_prop_sprite(TorchFlame.SPARKS,dest,support,Vector2.ONE,
		Rect2(Vector2(spark.tone,0),Vector2.ONE),true,lift,false,mounted)

func _draw_held_embers(p:Vector2,active:bool) -> void:
	var foot:=p.snapped(Vector2(2,2))
	for hand in held_embers:
		var visible:bool=active and knight.torch_cores.has(hand)
		var core:Vector2=foot+Vector2(knight.torch_cores.get(hand,Vector2.ZERO))*2.
		for spark in held_embers[hand].update(game.clock,core,visible,game.player.y):
			draw_torch_spark(spark,-1,spark.lift)

func draw_prop_flame(points: PackedVector2Array, foot: Vector2, tip: Vector2,
		support: int, ground_y: float) -> void:
	draw_colored_polygon(points,view_clip_tint(Color("f2994e")))
	draw_line(foot,foot.lerp(tip,.54),view_clip_tint(Color("ffcd82")),2.)
	var coverage := PackedColorArray()
	for point in points:
		var tag := _fixture_material(support,true,ground_y-point.y)
		coverage.append(view_clip_tint(tag))
	RenderingServer.canvas_item_add_polygon(surface_canvas,points,coverage)

func _draw() -> void:
	if not aetherial_modular.is_empty():
		for actor in aetherial_modular.keys():
			if actor not in game.enemies or not Aetherial.active(actor.aetherial):aetherial_modular.erase(actor)
	if outdoor_shadow_layer!=null:
		RenderingServer.canvas_item_clear(outdoor_shadow_layer.get_canvas_item())
		outdoor_shadow_draw_refs.clear()
		outdoor_shadow_records.clear()
		var shadow_group:CanvasGroup=outdoor_shadow_layer.get_parent() as CanvasGroup
		shadow_group.material.set_shader_parameter("shadow_opacity",.32*game.daylight())
	game.zoom.set_shader_parameter("crest_visible",false)
	var burn_alpha:=Burn.overlay_alpha(game.clock)
	material.set_shader_parameter("burn_overlay_alpha",burn_alpha)
	game.zoom.set_shader_parameter("crest_burn_overlay",burn_alpha if game.hp>0 and Burn.active(game) else 0.)
	game.zoom.set_shader_parameter("crest_poison_overlay",game.hp>0 and Poison.active(game))
	game.light.set_shader_parameter("trail_alpha",0.)
	game.light.set_shader_parameter("trail_shield_front",false)
	game.zoom.set_shader_parameter("crest_sweep_alpha",0.)
	enemy_poses.clear()
	tracing=false
	RenderingServer.canvas_item_clear(surface_canvas)
	actor_draw_refs.clear()
	var objects: Array = []
	var foreground:Array=[]
	var view:=Rect2(game.camera,game.view_size).grow(4)
	var radial: bool = game.has_method("draw_wall_details")
	view_clip_enabled=radial and not game.is_wilderness()
	view_clip_slot=-1
	var view_feet:=PackedVector2Array()
	if view_clip_enabled:
		view_feet.resize(60)
		for index in mini(game.enemies.size(),12):
			view_feet[index]=game.enemies[index].pos.snapped(Vector2(2,2))

	if game.has_method("draw_descent_ground"):
		game.draw_descent_ground(self)
	game.throwables.draw_ground(self,view)
	var visible_body_art:Dictionary={}
	for body in fallen_bodies:
		if body.mode!="dead" or body.timer>0.:continue
		if terminal_body_visible(body,view):
			_draw_final_body(body)
			if fallen_body_art.has(body):visible_body_art[body]=true
		elif body.bandit_rig!=null or body.skeleton_rig!=null or not body.idol_collapse.is_empty():
			# The camera may have moved after the last physics tick.
			_discard_terminal_intermediates(body)
	_trim_fallen_art(fallen_body_art,visible_body_art)
	var visible_follower_art:Dictionary={}
	if game.has_method("remember_fallen_follower"):
		for id:String in game.floor_state.follower_bodies:
			var body:Dictionary=game.floor_state.follower_bodies[id]
			var at:Vector2=body.position
			if not view.grow(180.).has_point(at) or (radial and not game.in_sight(at)):continue
			var actor=game.follower_party.find_actor(id) if game.follower_party!=null else null
			if actor!=null and (actor.alive() or actor.death_remaining>0.):continue
			_draw_ground_body_art(at,_final_follower_art(id,body),Color.WHITE,.08)
			visible_follower_art[id]=true
	_trim_fallen_art(follower_body_art,visible_follower_art)
	game.throwables.draw_fire(self,view)
	if game.has_method("draw_floor_path"):
		for prop: Array in game.visible_props(view):
			var foot: Vector2 = prop[0]
			var data: Dictionary = prop[1]
			var base: Vector2 = data.get("sort_position",foot)
			var brazier:bool=_brazier_view_slot(data)>=0
			if brazier:view_feet[_brazier_view_slot(data)]=base.snapped(Vector2(2,2))
			# A freestanding brazier's foot can be behind a corner while
			# part of its ironwork or flame is visible. The same per-native
			# pixel wall test now admits only the actually visible area.
			if radial and not brazier and not game.in_sight(base):
				continue
			# A campsite is a ground decal, not a standing prop. Draw its
			# stones, bedrolls and logs now, before all shadows and actors.
			# Only the raised flames join the ordinary depth-sorted list.
			if data.get("kind")=="corpse_site":
				game.draw_prop(self,foot,data)
				continue
			if data.get("kind")=="camp":
				game.draw_prop(self,foot,data)
				if not data.get("lit",false): continue
				data=data.duplicate()
				data.kind="camp_flame"
				prop=[foot,data]
			var item := [base,"prop",prop]
			# Freestanding fixtures and flames share a floor position.
			# Wall mounts draw immediately after their host in both passes.
			if base.y > game.player.y:
				foreground.append(item)
			else:
				objects.append(item)
	for i in masonry.bounds.size():
		if not view.intersects(masonry.bounds[i]):
			continue
		if i<game.walls.size():
			if radial:
				continue
			if game.player.y>=game.walls[i].end.y:
				objects.append([game.walls[i].end,"stone",i])
			else:
				foreground.append([game.walls[i].end,"wall",i])
		else:
			var rock: Vector3=game.rocks[i-game.walls.size()]
			if rock.z <= 0. or (radial and not game.in_sight(Vector2(rock.x,rock.y))):
				continue
			var at:=Vector2(rock.x,rock.y)
			objects.append([at,"stone",i])
	for p in game.fires:
		if not view.grow(100.).has_point(p):
			continue
		_shade(p,14)
		objects.append([p, "fire"])
	for d in game.enemies:
		if (d.hp<=0. or d.mode=="dead") and not DeathPose.visible(d):continue
		if not view.grow(600. if d.boss_one else 200.).has_point(d.pos) or (radial and not game.settings.highlight_enemies and not game.in_sight(d.pos)):
			continue
		if not (d.mode=="dead" and game.EnemyKind.demon_actor(d)) and (d.creature!="crow" or d.mode!="walk" or not preload("res://crow_flight.gd").airborne(d.stride)):_shade(d.pos,d.radius*1.33,(.65 if d.boss_one else Bees.opacity(d)) if d.hp>0. else .62)
		if d.pos.y>game.player.y:
			foreground.append([d.pos,"enemy",d])
		else:
			objects.append([d.pos,"enemy",d])
		if d.creature=="giant_toad" and d.mode in ["wind","recover"]:
			var tongue_phase:=ToadTongue.strike_phase(d.mode,d.timer)
			# Ground depth of every native tongue texel is independent of
			# the toad's foot. Root-facing north pixels naturally draw behind
			# its body; forward portions pass between other depth-sorted actors.
			for pixel:Dictionary in ToadTongue.cells(d.pos,d.strike,tongue_phase,d.tongue_end,d.tongue_height):
				var at:Vector2=pixel.ground
				if not view.grow(8.).has_point(pixel.pixel):continue
				if radial and not game.in_sight(at):continue
				var item:=[at-Vector2(0.,.01),"toad_tongue",pixel,d]
				if at.y>game.player.y+.01:foreground.append(item)
				else:objects.append(item)
	for spark in burn_visuals.sparks:
		var origin:=Vector2(spark.position.x,spark.ground_y)
		if not view.grow(20.).has_point(spark.position) or (radial and not game.in_sight(origin)):continue
		var spark_item:=[origin,"burn_spark",spark]
		if origin.y>game.player.y:foreground.append(spark_item)
		else:objects.append(spark_item)
	for puff:Dictionary in ground_dust.entries(view):
		var foot:Vector2=puff.ground
		if radial and not game.in_sight(foot):continue
		var item:=[foot,"ground_dust",puff]
		if foot.y>game.player.y:foreground.append(item)
		else:objects.append(item)
	for bubble in poison_visuals.bubbles:
		var origin:=Vector2(bubble.position.x,bubble.ground_y)
		if not view.grow(20.).has_point(bubble.position) or (radial and not game.in_sight(origin)):continue
		var bubble_item:=[origin,"poison_bubble",bubble]
		if origin.y>game.player.y:foreground.append(bubble_item)
		else:objects.append(bubble_item)
	for shot:Dictionary in game.throwables.projectiles:
		if not view.grow(80.).has_point(shot.position):continue
		var ground:Vector2=game.throwables.flight_depth(shot)
		var entry:=[ground,"flying_flask",shot]
		if ground.y>game.player.y:foreground.append(entry)
		else:objects.append(entry)
	for shot:Dictionary in game.rockets.shots:
		var ground:Vector2=shot.position
		if not view.grow(80.).has_point(ground):continue
		var entry:=[ground,"flying_rocket",shot]
		if ground.y>game.player.y:foreground.append(entry)
		else:objects.append(entry)
	var follower_feet:=PackedVector2Array()
	follower_feet.resize(8)
	var follower_count:=0
	var dog_mask:=0
	if game.follower_party!=null:
		for entry:Dictionary in game.follower_party.render_entries():
			var foot:Vector2=entry.position
			var index:int=entry.index
			follower_feet[index]=foot
			if entry.actor.dog():dog_mask |= 1<<index
			follower_count=maxi(follower_count,index+1)
			if not view.grow(100.).has_point(foot) or (radial and not game.in_sight(foot)):continue
			_shade(foot,ContactShadow.FOLLOWER_SIZE)
			var item:=[foot,"follower",entry]
			if foot.y>game.player.y:foreground.append(item)
			else:objects.append(item)
	game.light.set_shader_parameter("follower_count",follower_count)
	game.light.set_shader_parameter("follower_feet",follower_feet)
	game.light.set_shader_parameter("follower_dogs",dog_mask)
	if game.eruption_time > 0:
		_ritual(game.eruption,game.eruption_time/0.34,true)
	_shade(game.player,ContactShadow.PLAYER_SIZE)
	wet_motion.draw_drops(self,view)
	# Bind the same occlusion state to both native buffers.
	for shader:ShaderMaterial in [material,surfaces.material]:
		shader.set_shader_parameter("view_occlusion",view_clip_enabled)
		if view_clip_enabled:
			shader.set_shader_parameter("view_feet",view_feet)
			shader.set_shader_parameter("view_canvas_offset",position)
	# Ground shadows must never overwrite projected material IDs.
	if radial:
		for shader: ShaderMaterial in [material,surfaces.material,game.light]:
			shader.set_shader_parameter("eye",game.wall_eye())
		material.set_shader_parameter("feet",game.player)
		surfaces.material.set_shader_parameter("feet",game.player)
		# Draw the same analytic walls into pigment and relief before all actors.
		var rect := Rect2(view.position.floor(),view.size.ceil()+Vector2.ONE)
		var tag := Color(0,1,1,.5)
		draw_texture_rect(masonry.colors.get_texture(),rect,false,tag)
		RenderingServer.canvas_item_add_texture_rect(surface_canvas,rect,masonry.relief.get_texture().get_rid(),false,tag)
		game.draw_wall_mounts(self)
	if game.has_method("draw_floor_path"):
		game.draw_floor_path(self)
	if game.has_regent and view.intersects(giant.bounds):
		var alpha:float=giant.opacity
		# Short, translucent shadows follow the flame. Leave exposed floor
		# visible through the gaps between the fingers and low ribs.
		for bone in game.North.BONES:
			var start:Vector2=game.REGENT+bone[0]
			var end:Vector2=game.REGENT+bone[1]
			var size:float=bone[2]
			var away:Vector2=(game.player+game.flame_offset).direction_to((start+end)*.5)
			var shift:Vector2=away*game.flame_power*minf(8.,size*.55)
			draw_line(start+shift,end+shift,Color(0,0,0,.24*alpha),size*1.25)
	for ghost in echoes:
		var shade := Color(0.7,0.82,0.82,ghost.t*1.7)
		if directional:
			_turn(IRON,ghost.pos,ghost.face,"Jump",.5,shade)
		else:
			_pose(ghost.pos, KNIGHT, HERO_FRAMES[1], HERO_PIVOTS[1], 0.151, ghost.flip, shade,0.87)
	# Godot's sort is unstable. Joined walls share the same baseline,
	# so adding a distant object on zoom could flip their edge pixels.
	objects.sort_custom(func(a,b):
		if a[0].y!=b[0].y:
			return a[0].y<b[0].y
		if a[0].x!=b[0].x:
			return a[0].x<b[0].x
		return a[1]<b[1])
	for obj in objects:
		var p: Vector2 = obj[0]
		match obj[1]:
			"stone":
				_draw_stone(obj[2])
			"fire":
				_brazier(p)
			"enemy":
				_draw_visible_enemy(obj[2])
			"burn_spark":burn_visuals.draw_spark(self,obj[2])
			"poison_bubble":poison_visuals.draw_bubble(self,obj[2])
			"ground_dust":ground_dust.draw(self,obj[2])
			"toad_tongue":_draw_toad_tongue(obj[2],obj[3])
			"flying_flask":game.throwables.draw_flight(self,obj[2])
			"flying_rocket":game.rockets.draw_flight(self,obj[2])
			"follower":
				_draw_follower(obj[2])
			"prop":
				_draw_fixture(obj[2])
	# Composite bones and full-height walls over the knight in BOTH passes.
	var resting:=_camp_avatar_active()
	var knight_foot:Vector2=game.player if resting else game.player_combat_foot()
	_draw_knight(knight_foot)
	# The presented foot already includes the mounted rider offset.
	burn_visuals.draw_actor(self,game,knight_foot,true)
	if not resting: _draw_held_embers(knight_foot,directional and game.hp>0.)
	if not mask_only:censer_smoke.draw(self,game.clock,knight_foot.snapped(Vector2.ONE*2.),knight,not resting and directional and game.hp>0.,game.active_censer_hands())
	game.throwables.draw_impacts(self,view)
	if radial:
		# Restore only the near edge of a horizontal wall south of the knight.
		# The same material ID now masks the guard in the post-light pass.
		var foreground_rect := Rect2(game.player.floor()-Vector2(144,0),Vector2(288,144))
		var front_tag := Color(0,1,1,.25)
		draw_texture_rect(masonry.colors.get_texture(),foreground_rect,false,front_tag)
		RenderingServer.canvas_item_add_texture_rect(surface_canvas,foreground_rect,
			masonry.relief.get_texture().get_rid(),false,front_tag)
	if game.has_regent and view.intersects(giant.bounds):
		_pose(game.REGENT+Vector2(0,132),REGENT,Rect2(0,0,1254,1254),627,.552,1,Color(1,1,1,giant.opacity),1.,0.,.5)
	foreground.sort_custom(func(a,b):return a[0].y<b[0].y if a[0].y!=b[0].y else a[0].x<b[0].x)
	for obj in foreground:
		match obj[1]:
			"wall": _draw_stone(obj[2])
			"prop": _draw_fixture(obj[2])
			"enemy":
				_draw_visible_enemy(obj[2])
			"burn_spark":burn_visuals.draw_spark(self,obj[2])
			"poison_bubble":poison_visuals.draw_bubble(self,obj[2])
			"ground_dust":ground_dust.draw(self,obj[2])
			"toad_tongue":_draw_toad_tongue(obj[2],obj[3])
			"flying_flask":game.throwables.draw_flight(self,obj[2])
			"flying_rocket":game.rockets.draw_flight(self,obj[2])
			"follower": _draw_follower(obj[2])
	if radial:
		_draw_archways(view)
	# Mace contacts are resolved in physics before presentation, including
	# skipped-frame samples. Re-tracing here would publish a future arc.
	if tracing and not game.Cut.recoils(game._strike_weapon()): _trace_trail()
	for c in chunks:
		draw_rect(Rect2(c.p-Vector2(c.r,2),Vector2(c.r*2.,3)),Color(0,0,0,.4))
		if c.get("debris",false) or c.get("gore",false):
			var tex:Texture2D=c.fragment
			var source:Rect2=c.get("fragment_region",Rect2(Vector2.ZERO,tex.get_size()))
			var size:=source.size*2.
			var top:Vector2=(Vector2(c.p)-Vector2(0,c.h)-size*.5).snapped(Vector2(2,2))
			draw_prop_sprite(tex,Rect2(top,size),-1,Vector2.ONE,source,false,c.h)
			continue
		draw_set_transform(c.p-Vector2(0,c.h),c.t*(9.+c.r))
		draw_rect(Rect2(-c.r,-2,c.r*2,4),c.color)
		draw_rect(Rect2(-c.r,-2,c.r,2),c.color.lightened(.15))
		draw_set_transform(Vector2.ZERO)
	for s in sparks:
		draw_line(s.pos,s.pos-s.v*0.036,s.color,1.0 if s.gold else 1.65)
	if view.end.y<0.:
		return
	for m in dust_motes:
		var y := fposmod(m.y-game.clock*m.z*5,450)
		var x := m.x + sin(0.7*game.clock+m.y)*6
		draw_rect(Rect2(x,y,1,1),Color(0.96,0.84,0.57,0.26*m.z))

var spans: Array[Node2D] = []
var underpasses: Array[SubViewport] = []

func setup_passages() -> void:
	# Two extra views of the same canvases omit only the overhead stone.
	# They update near a doorway so color and material IDs never blend.
	for layer: Node2D in [self,surfaces]:
		var under: SubViewport = game._new_buffer()
		under.world_2d = layer.get_viewport().world_2d
		under.canvas_transform = layer.get_viewport().canvas_transform
		under.canvas_cull_mask = 1
		under.render_target_update_mode = SubViewport.UPDATE_DISABLED
		underpasses.append(under)
		game.light.set_shader_parameter("under_color" if layer==self else "under_material",under.get_texture())
		var span := Node2D.new()
		span.visibility_layer = 2
		span.use_parent_material = true
		layer.add_child(span)
		spans.append(span)

func _draw_archways(view: Rect2) -> void:
	if game.has_method("draw_tree_fades"):
		game.draw_tree_fades(self)
		return
	for i in spans.size():
		var canvas := spans[i].get_canvas_item()
		RenderingServer.canvas_item_clear(canvas)
		var page := masonry.colors if i==0 else masonry.relief
		RenderingServer.canvas_item_add_texture_rect(canvas,view,page.get_texture().get_rid(),false,Color(0,0,1,.5))

# Registered physical material slots already bound the 48 solid props.
# A malformed/overflow debug prop retains the original centre visibility.
func _brazier_view_slot(data:Dictionary)->int:
	if not view_clip_enabled or data.get("kind")!="solid" or not (data.prop.get("kind")=="brazier" or data.prop.get("kind") in DungeonProps.LIGHT_KINDS):return -1
	var index:int=int(data.get("index",-1))
	return 12+index if index>=0 and index<48 else -1

func _draw_fixture(item: Array) -> void:
	var data: Dictionary = item[1]
	view_clip_slot=_brazier_view_slot(data)
	game.draw_prop(self,item[0],data)
	if data.get("lit",false):
		game.draw_prop_flame(self,item[0],data)
	view_clip_slot=-1

func _draw_stone(i:int) -> void:
	var box:=masonry.bounds[i]
	var src:=masonry.crops[i]
	var tint := Color(1,1,1,game.cover[i])
	draw_texture_rect_region(masonry.colors.get_texture(),box,src,tint)
	RenderingServer.canvas_item_add_texture_rect_region(surface_canvas,box,masonry.relief.get_texture().get_rid(),src,Color.WHITE)
	if i>=game.walls.size() and game.has_method("draw_stone_mounts"):
		game.draw_stone_mounts(self,i-game.walls.size())

func _turn(tex: Texture2D, p: Vector2, facing: Vector2, clip: String, phase: float, tint: Color, tag := .4) -> void:
	var atlas: Resource = TURNS[tex]
	var rest_clip:=tex==IRON and Wardrobe.REST_CLIPS.has(clip)
	var throw_clip:=tex==IRON and clip in Wardrobe.THROW_CLIPS
	var span:Vector2i=Vector2i(0,Wardrobe.CenserSwingArt.FRAMES) if tex==IRON and clip in Wardrobe.CenserSwingArt.CLIPS else Vector2i(0,8) if throw_clip else Vector2i(0,Wardrobe.GROUND_CLIPS[clip]) if tex==IRON and Wardrobe.GROUND_CLIPS.has(clip) else Vector2i(0,Wardrobe.REST_CLIPS[clip]) if rest_clip else atlas.get_meta("clips")[clip]
	var heading:=posmod(roundi(facing.angle()*DIRECTIONS/TAU),DIRECTIONS)
	if tex==IRON and clip=="Fall":span=Vector2i(0,MortalBlood.FRAMES)
	var frame:=clampi(floori(phase*span.y),0,span.y-1)
	if tex==IRON:
		var model:=knight
		if tint.a<1.:
			if not echo_models.has(heading): echo_models[heading]=Wardrobe.new()
			model=echo_models[heading]
		var weapon:String=game.inventory.weapon_item()
		var riding:bool=game.player_mounted() and game.hp>0 and model==knight
		var mounted:Dictionary=game.horse_pose() if riding else {}
		# A charging rider stays seated on the actual horse heading;
		# only the Jab's separately supplied exact aim turns the weapon.
		var charging:bool=riding and game.mounted_charge_active()
		if charging:heading=int(mounted.side)
		model.mounted_heading=int(mounted.side) if riding else -1
		model.mount_cape_frame=int(mounted.frame) if riding else -1
		model.mount_stirrups=mounted.stirrups if riding else PackedVector2Array()
		# Sharpness tattering belongs to the ordinary visible trail, not
		# the held polearm sprite. Its wear cannot invalidate the native
		# pose and solar silhouette after every pierced target.
		model.set_sword_tattering(1.-game.inventory.condition_of(weapon) if not charging and (weapon in game.inventory.SHARP_ITEMS or weapon=="mace") else 0.)
		model.throw_flask=game.throwables.item if throw_clip else ""
		model.lantern_lit=game.inventory.is_lit("lantern")
		model.charged_mace=game.Cut.charged_weapon(weapon) and game.swing_alt and clip.trim_prefix("Air") in ATTACK_CLIPS
		model.look.merge(game.inventory.appearance,true)
		model.equip(game.inventory.body,game.inventory.accessories)
		if model.render(clip,frame,heading,game.clock,facing,clampf(phase*span.y-frame,0.,1.),not contact_trace_only and not game._mace_recoiling(),not charging) and game.has_regent and model==knight:
			var bits:=BitMap.new()
			bits.create_from_image_alpha(model.pixels,.42)
			giant.sheets[model.art]=bits
		var cell:=Rect2(Vector2.ZERO,model.art.get_size())
		if model==knight and clip.trim_prefix("Air") in ATTACK_CLIPS and not game.mounted_charge_active():
			# Align the visible ribbon to the same native grid as the weapon.
			# Jab uses exact facing; other strikes retain the authored heading.
			var foot:=p.snapped(Vector2(2,2))
			var corner:=foot-Vector2(model.ANCHOR)*2.
			var fade:=1.-smoothstep(.705,1.,phase)
			trace_top=corner
			tracing=frame>=4 and fade>0. and not game._mace_recoiling() and not game._stab_contact_closed() and not (clip.ends_with("Jab") and model.primary in ["sword","spear","halberd","torch"] and frame>=13)
			# Sword and mace use their registered contact sweeps; a torch draws its own
			# trailing flame inside the registered held part instead.
			# A recovering sword still hits along its last contact arc. Keep
			# that arc legible until the contact window really closes.
			var visible_fade:=maxf(.24,fade) if (model.primary=="sword" and clip.trim_prefix("Air")!="Jab" or model.primary in ["spear","halberd","battle_axe"]) and tracing else fade
			var trail_alpha:float=0. if model.primary=="torch" or clip.ends_with("Jab") or game._mace_recoiling() else visible_fade
			game.light.set_shader_parameter("trail_sheet",model.sweep_texture)
			game.light.set_shader_parameter("trail_alpha",trail_alpha)
			game.light.set_shader_parameter("trail_rect",Vector4(corner.x,corner.y,cell.size.x*2.,cell.size.y*2.))
			if game._mace_recoiling():
				# The hand visibly reverses, but the already swept ink
				# stays at the contact point and fades without new hits.
				trail_alpha=bind_mace_impact()
			var covers_shield:bool=model.trail_front_shield and tracing
			game.light.set_shader_parameter("trail_shield_front",covers_shield)
			if covers_shield:
				game.light.set_shader_parameter("trail_shield_mask",model.shield_cover_texture)
				game.zoom.set_shader_parameter("crest_sweep_mask",model.shield_cover_texture)
				game.zoom.set_shader_parameter("crest_sweep_ink",model.sweep_texture)
			game.zoom.set_shader_parameter("crest_sweep_alpha",trail_alpha if covers_shield else 0.)
		var drops:Array=[]
		if clip=="Fall" and model==knight and not mask_only:
			drops=MortalBlood.blood_particles(game.phase_time,heading,_mortal_profile(model.look))
			_draw_mortal_blood(p,drops,true,tag)
		_pose(p+Vector2(0,2.*(cell.size.y-model.ANCHOR.y)),model.art,cell,model.ANCHOR.x,2.,1.,tint,1.,0.,tag,model.spec)
		_draw_mortal_blood(p,drops,false,tag)
		return
	var sides:int=atlas.get_meta("directions",ATLAS_STRIDE)
	var side:=heading*sides/DIRECTIONS
	var index:=span.x*sides+frame*sides+side
	var src:=Rect2(atlas.get_meta("cells")[index])
	var pivot:Vector2=atlas.get_meta("anchors")[index]
	_pose(p+Vector2(0,2.*(src.size.y-pivot.y)),tex,src,pivot.x,2.,1.,tint,1.,0.,tag)

# The projected body center is 39 world units above the feet. Its shadow
# origin is always the player's ground position, not an arm or wick pose.
# Physical emission retains the original centered, six-unit eight-sample disk.
const BODY_LIGHT_HEIGHT := 39.
# Per-actor projection uses the same authored flame core in the rig. The
# signed depth evokes a front light (back-facing the camera can be shaded)
# and a higher, nearly centered mounted lamp. This NEVER moves the world lamp.
func _hero_self_lamp(foot:Vector2,hand:int,item:String,use_rig:bool) -> Vector4:
	var fore:Vector2=game.direction.normalized()
	if use_rig and not knight.j.is_empty():
		fore=knight.j.fore
		if knight.mirror: fore.x=-fore.x
	# The comparison sprite has no modular wick. Use a matching fallback,
	# also covering absent art without extinguishing the equipped light.
	var native_offset:=Vector2(fore.x*10.+hand*3.,-17.+fore.y*3.)
	if item=="torch": native_offset.y-=12.
	if hand==0: native_offset=Vector2(0,-43.)
	if game.hp<=0.:native_offset.y*=1.-.72*smoothstep(.4,2.15,game.phase_time)
	var origin:Vector2=knight.self_light_cores.get(hand,native_offset) if use_rig else native_offset
	var core:Vector2=foot+origin*2.
	var depth:=5.+fore.y*17. if hand!=0 else 3.
	return Vector4(core.x,core.y,depth,1. if item=="torch" else 0.)

func _bind_lamps(p: Vector2,use_rig:=true) -> void:
	if game.is_wilderness() and game.daylight()>=1.:
		# Daylit equipment flames remain visible but have no local
		# environmental or body illumination until the sun dims.
		game.light.set_shader_parameter("hand_lamp",Vector4.ZERO)
		game.light.set_shader_parameter("hero_lamp_count",0)
		game.light.set_shader_parameter("extra_count",0)
		game.light.set_shader_parameter("carried_torch",0.)
		game.light.set_shader_parameter("held_torch",false)
		game.light.set_shader_parameter("censer_light",false)
		game.light.set_shader_parameter("hero_carried_extra",-1)
		return
	var lamps: PackedVector2Array=game.placed_lights.duplicate()
	var carried:=Vector4.ZERO
	# The world light is solely an equipment property, never inferred from
	# visible wick pixels. The separate hero projection follows the model.
	var right:String=game.inventory.body.get("right_arm","")
	var left:String=game.inventory.body.get("left_arm","")
	var foot:=p.snapped(Vector2(2,2))
	var hero_sources:=PackedVector4Array()
	var resting:=_camp_avatar_active()
	# Only hand-carried equipment is put aside. A mounted accessory may
	# remain attached to the torso and preserve its normal fuel/light.
	if not resting and game.inventory.is_lit(right): hero_sources.append(_hero_self_lamp(foot,1,right,use_rig))
	if not resting and game.inventory.is_lit(left): hero_sources.append(_hero_self_lamp(foot,-1,left,use_rig))
	if game.inventory.lantern_mounted() and game.inventory.is_lit("lantern") and right!="lantern" and left!="lantern":
		hero_sources.append(_hero_self_lamp(foot,0,"lantern",use_rig))
	# A weak candle-class emitter uses the existing 94-unit/.38 energy
	# path. Do not add light or hero fill if any other lamp is equipped.
	var censer:=false
	if hero_sources.is_empty() and not resting and game.censer_light_active():
		var hands:Array=game.active_censer_hands()
		var hand:int=hands[0]
		var lid:Vector2=knight.censer_cores.get(hand,{}).get("position",Vector2(hand*7.,-4.)) if use_rig else Vector2(hand*7.,-4.)
		var core:=foot+lid*2.
		hero_sources.append(Vector4(core.x,core.y,5.,0.))
		censer=true
	var count:=hero_sources.size()
	var own_extra:=-1
	if count>0:
		var center:=foot-Vector2(0,lerpf(BODY_LIGHT_HEIGHT,10.,smoothstep(.4,2.15,game.phase_time)) if game.hp<=0. else BODY_LIGHT_HEIGHT)
		carried=Vector4(center.x,center.y,game.player.x,game.player.y)
		# Retain the energy of a second equipped world light at the same
		# center. It is not a second self-light; the hero sources own that.
		# Placed admin lights/independent fixtures keep their own positions.
		if count>1:
			own_extra=lamps.size()
			lamps.append(game.player)
	game.light.set_shader_parameter("hand_lamp",carried)
	game.light.set_shader_parameter("held_torch",not censer and not resting and (right=="torch" or left=="torch"))
	game.light.set_shader_parameter("carried_torch",1. if count>0 and not censer else 0.)
	game.light.set_shader_parameter("censer_light",censer)
	game.light.set_shader_parameter("extra_count",lamps.size())
	lamps.resize(9)
	game.light.set_shader_parameter("extra_lamps",lamps)
	game.light.set_shader_parameter("hero_lamp_count",count)
	hero_sources.resize(3)
	game.light.set_shader_parameter("hero_lamps",hero_sources)
	game.light.set_shader_parameter("hero_sprite_foot",foot)
	game.light.set_shader_parameter("hero_carried_extra",own_extra)

# Headless checks reuse the pose transforms without issuing draw calls.
func trace_headless(skip_charge_wake:=false) -> void:
	mask_only=true
	contact_trace_only=skip_charge_wake
	tracing=false
	enemy_poses.clear()
	_iron_knight(game.player_combat_foot())
	if tracing:
		for enemy in game.enemies:
			if not enemy.creature.is_empty(): _draw_creature(enemy)
			elif enemy.dragon: _draw_dragon(enemy)
			else: _draw_turning_enemy(enemy)
		_trace_trail()
	mask_only=false
	contact_trace_only=false

func _camp_avatar_active() -> bool:
	return game.has_method("camp_avatar_pose") and bool(game.get("camp_zoom_active"))

func _draw_follower(entry:Dictionary)->void:
	if not entry.get("camp",false):game.follower_party.prepare_visual(entry.actor)
	var model=entry.rig
	var foot:Vector2=entry.position
	var cell:=Rect2(Vector2.ZERO,model.art.get_size())
	var tag:float=(58.+float(entry.index)+float(int(entry.index)>=2))/255.
	if outdoor_shadow_layer!=null:_cached_image_solar(foot,model,0.,7. if entry.actor.dog() else 10.)
	var ink:=Color.WHITE
	var burning:bool=Burn.active(entry.actor)
	if burning:ink.b+=Burn.OVERLAY_MARKER
	var drops:Array=[]
	var actor=entry.actor
	if not actor.dog() and not actor.alive() and actor.death_remaining>0. and not mask_only:
		var heading:=posmod(roundi(actor.facing.angle()*8./TAU),8)
		drops=MortalBlood.blood_particles(DeathPose.elapsed("human",actor.death_remaining),heading,_mortal_profile(model.look,str(actor.record.get("body","male"))))
	_draw_mortal_blood(foot,drops,true,tag)
	_pose(foot+Vector2(0,2.*(cell.size.y-model.ANCHOR.y)),model.art,cell,model.ANCHOR.x,2.,1.,ink,1.,0.,tag,model.spec)
	_draw_mortal_blood(foot,drops,false,tag)
	if burning:
		var fire:=Burn.texture()
		for i in 3:
			var frame:=posmod(floori(game.clock*12.+i*1.7),6)
			var rect:=Rect2((foot+Vector2((i-1)*8.,-24.-i*8.)).snapped(Vector2(2,2)),Vector2(Burn.CELL)*2.)
			var source:=Rect2(Vector2(frame*Burn.CELL.x,0),Vector2(Burn.CELL))
			draw_texture_rect_region(fire,rect,source,Color(1.,1.,0.))
			RenderingServer.canvas_item_add_texture_rect_region(surface_canvas,rect,fire.get_rid(),source,Color(.12,0.,Burn.MATERIAL_TAG))
	# The ally's authored active sweep is independent of the player's
	# global reticle/trail slot. Draw only the tiny native local ribbon.
	var a=entry.actor
	if not entry.get("camp",false) and a.combat() and not a.dog() and a.clip!="Jab" and a.attack_time>=0. and a.frame>=4 and a.frame<=10 and a.trail_texture!=null:
		var texture:Texture2D=a.trail_texture
		var top:=foot.snapped(Vector2(2,2))-Vector2(model.ANCHOR)*2.
		draw_texture_rect(texture,Rect2(top,texture.get_size()*2.),false,Color(1,1,1,.6))

func _draw_horse(at:Vector2,state:Dictionary,foreground:=false)->void:
	if foreground and not state.tall_neck:return
	var tex:Texture2D=state.get("foreground",HorseArt.FORE) if foreground else state.get("texture",HorseArt.COLOR)
	var response:Texture2D=state.get("fore_material",HorseArt.FORE_MATERIAL) if foreground else state.get("material",HorseArt.MATERIAL)
	actor_draw_refs.append(tex);actor_draw_refs.append(response)
	var rect:=HorseArt.rect(at)
	var region:Rect2=state.get("fore_region",state.region) if foreground else state.region
	draw_texture_rect_region(tex,rect,region,Color.WHITE)
	RenderingServer.canvas_item_add_texture_rect_region(surface_canvas,rect,response.get_rid(),region,Color(1.,1.,HorseArt.OUTDOOR_MATERIAL_TAG))
	game.light.set_shader_parameter("horse_ground",game.player.snapped(Vector2(2,2)))
	if not foreground and outdoor_shadow_layer!=null:
		var pose:=Transform2D(0.,Vector2(2.,2.),0.,at.snapped(Vector2(2,2)))
		_cached_atlas_solar(game.player,state.get("shadow_sheet",HorseArt.COLOR),state.get("shadow_region",state.region),pose,-Vector2(HorseArt.ANCHOR),10.)

func _draw_parked_horse(at:Vector2,state:Dictionary)->void:
	var tex:Texture2D=state.get("texture",HorseArt.COLOR)
	var response:Texture2D=state.get("material",HorseArt.MATERIAL)
	actor_draw_refs.append(tex);actor_draw_refs.append(response)
	var rect:=HorseArt.rect(at)
	draw_texture_rect_region(tex,rect,state.region,Color.WHITE)
	RenderingServer.canvas_item_add_texture_rect_region(surface_canvas,rect,response.get_rid(),state.region,Color(1.,1.,HorseArt.OUTDOOR_MATERIAL_TAG))
	game.light.set_shader_parameter("horse_ground",at.snapped(Vector2(2,2)))
	if outdoor_shadow_layer!=null:
		var pose:=Transform2D(0.,Vector2(2.,2.),0.,at.snapped(Vector2(2,2)))
		_cached_atlas_solar(at,state.get("shadow_sheet",HorseArt.GRAZING),state.get("shadow_region",state.region),pose,-Vector2(HorseArt.ANCHOR),10.)

func _draw_knight(p: Vector2) -> void:
	if game.player_mounted() and game.hp<=0.:
		var state:Dictionary=game.horse_pose()
		_draw_horse(game.player,state)
		# Only the presentation dismounts: revive keeps the actual mount state.
		var side:=Vector2(-game.mount_heading().y,game.mount_heading().x)
		var drop:=lerpf(0.,23.,smoothstep(0.,.40,game.phase_time))
		var ground:Vector2=game.player+side*drop+game.mount_rider_offset()*(1.-smoothstep(0.,.40,game.phase_time))
		_iron_knight(ground)
		_bind_lamps(ground)
		return
	if game.player_mounted():
		var state:Dictionary=game.horse_pose()
		var ground:Vector2=game.player-Vector2(0,game.jump_height())
		_draw_horse(ground,state)
		_iron_knight(p)
		_bind_lamps(p)
		_draw_horse(ground,state,true)
		var profile:=HorseArt.far_polearm_overlay(ground,p,state,knight)
		if not profile.is_empty():
			var rect:=HorseArt.far_polearm_rect(ground,profile)
			draw_texture_rect(profile.ink,rect,false,Color.WHITE)
			RenderingServer.canvas_item_add_texture_rect(surface_canvas,rect,profile.material.get_rid(),false,Color(1.,1.,HorseArt.OUTDOOR_MATERIAL_TAG))
		# Only the already-visible shield pixels go over the horse neck.
		# Match the rider's pigment/status tint and material tag exactly.
		if not mask_only and knight.mounted_shield_box.has_area():
			var shield_tint:=Color(1.05,1.06,1.09) if game.injury<.7 else Color(1.65,.53,.42)
			if game.hp>0. and Burn.active(game):shield_tint.b+=Burn.OVERLAY_MARKER
			if game.hp>0. and Poison.active(game):shield_tint.b+=Poison.OVERLAY_MARKER
			var shield_rect:=knight.mounted_shield_rect(p)
			draw_texture_rect(knight.mounted_shield_art,shield_rect,false,shield_tint)
			# Alpha 2 is the compact hero receiver marker in ink.gdshader;
			# the shader restores ordinary alpha before native coverage.
			RenderingServer.canvas_item_add_texture_rect(surface_canvas,shield_rect,knight.mounted_shield_spec.get_rid(),false,Color(1.,1.,.4,2.))
		return
	if _camp_avatar_active():
		_iron_knight(game.player)
		_bind_lamps(game.player)
		return
	if game.hp<=0. or directional or game.swing>0 or game.attack_pose_hold or game.inventory.lantern_mounted() or game.jump_grounded_busy() or game.throwables.active() or game.censer_swing.active():
		_iron_knight(p)
		_bind_lamps(p)
		return
	_bind_lamps(p,false)
	var frame := 0
	var flip := 1 if game.direction.x >= 0 else -1
	var stretch := 1+0.018*sin(game.clock*3.1)
	var lean := 0.0
	if game.hp <= 0:
		_pose(p,KNIGHT,HERO_FRAMES[3],240,0.151,flip,Color("968880"),0.54,flip*1.23)
		return
	if game.velocity.length()>10:
		frame = 1 + int(game.stride)%2
		stretch += absf(sin(game.stride*1.57))*0.038
	if game.dodge > 0:
		frame = 1
		lean = game.dash_dir.x*0.21
		stretch = 0.87
	if game.shield_pose():
		frame = 3
	var tint := Color(1.31,1.34,1.36) if game.injury < 0.7 else Color(1.7,0.55,0.48)
	_pose(p,KNIGHT,HERO_FRAMES[frame],HERO_PIVOTS[frame],0.151,flip,tint,stretch,lean)

func _iron_knight(p: Vector2) -> void:
	if _camp_avatar_active():
		var state:Dictionary=game.camp_avatar_pose()
		var camp_tint:=Color(1.05,1.06,1.09) if game.injury<.7 else Color(1.65,.53,.42)
		_turn(IRON,game.player,state.facing,state.clip,state.phase,camp_tint)
		return
	var clip := "Idle"
	var phase := fposmod(game.clock/1.65,1.)
	var facing: Vector2 = game.direction
	if game.phase==game.Phase.READY and not game.aimed:
		facing = Vector2(1.,.43)
	if game.hp<=0:
		clip = "Fall"
		phase = (float(DeathPose.human_frame(game.phase_time))+.01)/float(MortalBlood.FRAMES)
	elif game.throwables.active():
		clip=game.throwables.pose();phase=game.throwables.progress();facing=game.throwables.axis
	elif game.censer_swing.active():
		clip=game.censer_swing.pose();phase=game.censer_swing.progress();facing=game.censer_swing.axis
	elif game.mounted_charge_active():
		clip="Jab"
		phase=game.mounted_charge_pose_phase()
		facing=game.direction
	elif game.dodge>0:
		clip = "AirGuard" if game.shield_pose() else "Jump"
		if game.swing>0 or game.attack_pose_hold:
			clip = "Air"+ATTACK_CLIPS[game.cut]
			phase = .999 if game.swing<=0. else game.swing_phase()
	elif game.swing>0 or game.attack_pose_hold:
		clip = ATTACK_CLIPS[game.cut]
		phase = game.swing_phase()
	elif game.jump_grounded_busy() and not game.player_mounted():
		clip="JumpBraceGuard" if game.shield_pose() else "JumpBrace"
		phase=game.jump_brace_phase()
	elif game.shield_pose():
		clip = "Guard"
		phase = fposmod(game.stride/TAU,1.) if game.velocity.length()>10 else 0.
	elif game.player_mounted():
		facing=Vector2.from_angle(float(game.horse_pose().side)*TAU/8.)
		phase=0.
	elif game.velocity.length()>10:
		clip = "Walk"
		phase = fposmod(game.stride/TAU,1.)
	elif game.at_ease_active():
		clip = "AtEase"
		phase = 0.
	if game.hp>0 and (game.attack_pose_hold or game._mace_recoiling() or game._stab_contact_closed()):
		facing=game.hold_direction
	var tint := Color(1.05,1.06,1.09) if game.injury<.7 else Color(1.65,.53,.42)
	_turn(IRON,p,facing,clip,phase,tint)

func dragon_frame(d) -> int:
	# Original Blender clips sampled at 16 fps. The last bite windup frame
	# leads into jaw closure at 45% of Bite, on the shared contact tick.
	var facing: Vector2 = d.strike if d.mode in ["wind","lunge","recover"] else game._enemy_target_point(d)-d.pos
	facing=EnemyTactics.movement_facing(d,facing)
	facing=game.EnemyFacing.presented(d,facing)
	var side := posmod(roundi(facing.angle()*DIRECTIONS/TAU),DIRECTIONS)
	var frame := floori(game.clock*16.)%40
	if d.mode=="dead" and ATLAS.get_meta("clips",{}).has("Fall"):
		var span:Vector2i=ATLAS.get_meta("clips").Fall
		var stride:int=ATLAS.get_meta("directions",ATLAS_STRIDE)
		var heading:=posmod(roundi(d.recoil_facing.angle()*DIRECTIONS/TAU),DIRECTIONS)
		return (span.x+clampi(floori(DeathPose.phase("dragon",d.timer)*span.y),0,span.y-1))*stride+heading*stride/DIRECTIONS
	match d.mode:
		"walk":
			frame = 40+floori(fposmod(d.stride/3.34,1.)*20.)
		"wind","lunge","recover":
			var phase: float = (1.-d.timer/game.BITE_WIND)*.375
			if d.mode=="lunge":
				phase = .375+(.21-d.timer)
			elif d.mode=="recover":
				phase = .45+.55*(1.-d.timer/.47)
			frame = 60+clampi(roundi(phase*32.),0,31)
	var stride: int=ATLAS.get_meta("directions",ATLAS_STRIDE)
	return frame*stride+side*stride/DIRECTIONS

func _draw_dragon(d) -> void:
	var index := dragon_frame(d)
	var src := Rect2(dragon_cells[index])
	var pivot := dragon_anchors[index]
	var tint := Color.WHITE
	var height := 1.
	if d.mode=="dead" and not ATLAS.get_meta("clips",{}).has("Fall"):
		# Older imports gracefully settle the original body until the new atlas is present.
		height=lerpf(1.,.35,DeathPose.phase("dragon",d.timer))
	# The sheets were tightly packed around each moved silhouette. Register
	# all poses at the rig's floor origin, not the lowest claw or wing.
	var foot: Vector2 = d.pos+Vector2(0.,2.*(src.size.y-pivot.y)*height)
	_pose(foot,DRAGON,src,pivot.x,2.,1.,tint,height,0.,game.actor_tag(d))

func turning_enemy_pose(d) -> Dictionary:
	var facing: Vector2 = EnemyTactics.movement_facing(d,game._enemy_target_point(d)-d.pos)
	if not d.cantor and d.mode in ["wind","lunge","recover"]:
		facing = d.strike
	elif d.cantor and d.mode in ["chant","recover"]:
		facing=d.mark-d.pos
	facing=game.EnemyFacing.presented(d,facing)
	var clip := "Idle"
	var phase := fposmod(game.clock/1.78+d.stride,1.)
	var tint := Color.WHITE
	match d.mode:
		"walk":
			clip = "Walk"
			phase = fposmod(d.stride*1.5/TAU,1.)
		"chant":
			clip = "Chant"
			phase = (1.-d.timer/game.CHANT)*.69
		"lunge":
			clip = "Strike"
			phase = d.leap_pose()
		"recover":
			clip = "Chant" if d.cantor else "Strike"
			phase = lerpf(.69 if d.cantor else .76,1.,1.-d.timer/.47)
		"stagger":
			clip = "Recoil"
			phase = 1.-d.timer/d.stagger_time
		"dead":
			clip = "Fall"
			phase = 1.-d.timer/.55
			tint.a = smoothstep(0.,.24,d.timer)
	if d.landing_phase>=0. and d.mode in ["stagger","recover"]:
		facing=d.strike
		if d.landing_time>0.:
			clip="Strike"
			phase=d.landing_pose()
		else:
			clip="Idle"
			phase=0.
	return {"clip":clip,"phase":phase,"facing":facing,"tint":tint}

func _draw_turning_enemy(d) -> void:
	var info:=turning_enemy_pose(d)
	_turn(CHANTER if d.cantor else PENITENT,d.pos,info.facing,info.clip,info.phase,info.tint,game.actor_tag(d))

# Match the exact current sprite frame and discrete heading, not AI approximations.
func enemy_shadow_pose(d)->Dictionary:
	if d.creature=="bandit":return Bandits.pose(d,game.clock)
	if d.dragon:
		var index:=dragon_frame(d)
		var stride:int=ATLAS.get_meta("directions",ATLAS_STRIDE)
		return {"frame":index/stride,"heading":(index%stride)*DIRECTIONS/stride}
	if not d.creature.is_empty():
		var atlas:=_creature_atlas(d.creature)
		if atlas==null:return {}
		var info:=creature_pose(d)
		var span:Vector2i=atlas.get_meta("clips")[info.clip]
		return {"frame":span.x+clampi(floori(float(info.phase)*span.y),0,span.y-1),"heading":posmod(roundi(Vector2(info.facing).angle()*8./TAU),8)}
	var info:=turning_enemy_pose(d)
	var atlas:Resource=TURNS[CHANTER if d.cantor else PENITENT]
	var span:Vector2i=atlas.get_meta("clips")[info.clip]
	return {"frame":span.x+clampi(floori(float(info.phase)*span.y),0,span.y-1),"heading":posmod(roundi(Vector2(info.facing).angle()*8./TAU),8)}



# Load one matched native pigment/material/anchor atlas and pre-baked
# silhouette for each recovered creature. No old actor art is substituted.
# Pose metadata is small and independent of texture uploads. The full
# shadow registry must exist even for actors beyond the first visible room.
func _creature_atlas(id:String)->Resource:
	var family:String=game.EnemyKind.family(id)
	if not creature_atlases.has(family):
		var path:="res://art/%s_turn.tres"%family
		if not ResourceLoader.exists(path):return null
		creature_atlases[family]=load(path)
	return creature_atlases[family]

func _creature_sheet(id:String)->Dictionary:
	if not creature_sheets.has(id):
		var path:="res://art/%s_turn"%id
		if not ResourceLoader.exists(path+".png") or not ResourceLoader.exists(path+"_spec.png") or not ResourceLoader.exists(path+".tres"):
			push_error("Missing native enemy atlas: "+id)
			creature_sheets[id]={}
			return {}
		var texture:Texture2D=load(path+".png")
		# Fur variants have identical geometry and material registration.
		# Share the canonically audited family spec/anchor/mask resources
		# rather than uploading redundant 1:1 copies for each color.
		var geometry_path:="res://art/%s_turn"%game.EnemyKind.family(id)
		var spec:Texture2D=load(geometry_path+"_spec.png")
		var atlas:Resource=_creature_atlas(id)
		creature_sheets[id]={"texture":texture,"spec":spec,"atlas":atlas}
		var baked_path:=geometry_path+"_hit_mask.res"
		if ResourceLoader.exists(baked_path): masks[texture]=load(baked_path)
	return creature_sheets[id]

func creature_pose(d)->Dictionary:
	if d.creature=="dog_chieftain":return Chief.visual(d,game.clock)
	if d.boss_one and game.has_method("boss_intro_pose"):
		var reveal:Dictionary=game.boss_intro_pose(d)
		if not reveal.is_empty():return reveal
	if d.mode=="dead":
		var death_atlas:=_creature_atlas(d.creature)
		var motion:="Fall" if death_atlas!=null and death_atlas.get_meta("clips").has("Fall") else "Idle"
		var axis:Vector2=d.recoil_facing if d.recoil_facing.length_squared()>.01 else d.strike if d.strike.length_squared()>.01 else Vector2(d.facing,0.)
		return {"clip":motion,"phase":DeathPose.phase(d.creature,d.timer,d.boss_one),"facing":axis}
	# The authored idle one-shot is purely visual. AI, recoil, attacks
	# and the dog play/wag behavior keep their existing priority.
	if AmbientIdle.active(d):
		var atlas:=_creature_atlas(d.creature)
		if atlas!=null and atlas.get_meta("clips").has(d.idle_action_clip):
			return {"clip":d.idle_action_clip,"phase":clampf(d.idle_action_phase,0.,.999999),"facing":d.idle_action_heading}
	if Bees.dispersing(d):
		return {"clip":"Walk","phase":fposmod(d.stride*1.5/TAU,1.),"facing":d.strike}
	if d.creature=="crow":
		var facing:Vector2=d.tactic_facing if d.tactic_facing.length_squared()>.01 else Vector2(d.facing,0.)
		var flying:bool=d.mode=="walk"
		return {"clip":"Fly" if flying else "Idle","phase":clampf(d.stride/16.,0.,.999999) if flying else fposmod(game.clock/1.6+d.stride,1.),"facing":game.EnemyFacing.presented(d,facing)}
	if game.EnemyKind.wildlife(d.creature):
		if d.creature=="stag" and d.mode in ["wind","recover"]:
			var charge:Dictionary=game.EnemyKind.profile("stag")
			var phase:float=clampf((1.-d.timer/float(charge.wind))*float(charge.contact_phase),0.,.999999) if d.mode=="wind" else clampf(lerpf(float(charge.contact_phase),1.,1.-d.timer/float(charge.recover)),0.,.999999)
			return {"clip":"Charge","phase":phase,"facing":d.strike}
		var facing:Vector2=d.tactic_facing if d.tactic_facing.length_squared()>.01 else Vector2(d.facing,0.)
		var running:bool=d.mode=="walk"
		return {"clip":"Run" if running else "Idle","phase":fposmod(d.stride*1.5/TAU if running else game.clock/1.6+d.stride,1.),"facing":game.EnemyFacing.presented(d,facing)}
	var profile:Dictionary=game.EnemyKind.combat_profile(d)
	var facing:Vector2=EnemyTactics.movement_facing(d,game._enemy_target_point(d)-d.pos)
	if d.mode in ["wind","recover","guard","reanimate"] and d.strike.length_squared()>.01: facing=d.strike
	elif d.mode in ["stagger","dead"] and d.recoil_facing.length_squared()>.01: facing=d.recoil_facing
	elif d.mode=="dead" and d.strike.length_squared()>.01: facing=d.strike # scripted/legacy fall
	if facing.length_squared()<.01: facing=Vector2(d.facing,0.)
	var clip:="Idle"
	var phase:=fposmod(game.clock/1.6+d.stride,1.)
	match d.mode:
		"walk":
			clip="Run" if game.EnemyKind.assault_hare(d.creature) else "Walk"
			phase=fposmod(d.stride*1.5/TAU,1.)
		"wind":
			clip="Strike"
			phase=(1.-d.timer/float(profile.wind))*float(profile.contact_phase)
		"recover":
			clip="Strike"
			phase=game.EnemyKind.strike_recovery_phase(profile,float(profile.recover)-d.timer) if d.creature=="bear" else lerpf(float(profile.contact_phase),1.,1.-d.timer/float(profile.recover))
		"guard":
			clip="Guard"
			phase=1.-d.timer/float(profile.guard)
		"reanimate":
			clip="Reanimate"
			phase=1.-d.timer/float(profile.reanimate)
		"stagger":
			if d.creature=="bear" and d.bear_rear_interrupted:
				# A shield or a counterattack interrupts the queued paw.
				# Descend onto the forefeet without the unperformed stroke.
				clip="Strike"
				phase=lerpf(10./12.,1.,1.-d.timer/maxf(.001,d.stagger_time))
			else:
				clip="Recoil"
				phase=1.-d.timer/maxf(.001,d.stagger_time)
		"dead":
			clip="Fall"
			phase=1.-d.timer/(.8 if d.boss_one else .55)
	if game.EnemyKind.canid(d.creature):
		if d.mode in ["wind","recover"] and d.canid_leap:
			clip="Leap"
		elif d.mode=="stagger" and d.canid_leap and d.landing_phase>=0.:
			# Show the committed airborne landing on a shield block or bash,
			# with the same authored ground pivot and physical shadow.
			facing=d.strike
			clip="Leap" if d.landing_time>0. else "Idle"
			phase=game.CanidTactics.blocked_landing_phase(d) if d.landing_time>0. else 0.
		elif d.mode in ["idle","walk"] and not d.canid_pose.is_empty():
			clip=d.canid_pose
			phase=d.canid_pose_phase
			if d.tactic_facing.length_squared()>.01:facing=d.tactic_facing
	return {"clip":clip,"phase":clampf(phase,0.,.999999),"facing":game.EnemyFacing.presented(d,facing)}

# Wound fluid belongs to one native pixel grid and the same projected
# masonry/lighting receiver as the victim. It is not a new mask or caster.
func _mortal_profile(look:Dictionary,body:="male")->String:
	if bool(look.get("angel",false)):return "angel"
	if bool(look.get("cynocephalus",false)):return "cynocephalus"
	return "elderly" if body=="elder" else body

func _draw_mortal_blood(foot:Vector2,drops:Array,behind:bool,tag:float)->void:
	if mask_only:return
	for drop:Dictionary in drops:
		if bool(drop.behind)!=behind:continue
		var rect:=Rect2(foot.snapped(Vector2.ONE*2.)+Vector2(drop.at)*2.,Vector2.ONE*float(drop.size)*2.)
		draw_rect(rect,view_clip_tint(drop.color))
		RenderingServer.canvas_item_add_rect(surface_canvas,rect,view_clip_tint(Color(.10,.24,tag,1.)))

func _draw_bandit(d)->void:
	var model=Bandits.render(d,game.clock)
	var cell:=Rect2(Vector2.ZERO,model.art.get_size())
	var drops:Array=[]
	var tag:float=game.actor_tag(d)
	if d.mode=="dead" and not mask_only:
		var info:=Bandits.pose(d,game.clock)
		drops=MortalBlood.blood_particles(DeathPose.human_age(DeathPose.elapsed("bandit",d.timer),d.death_start_frame),info.heading,_mortal_profile(model.look))
	_draw_mortal_blood(d.pos,drops,true,tag)
	_pose(d.pos+Vector2(0,2.*(cell.size.y-model.ANCHOR.y)),model.art,cell,model.ANCHOR.x,2.,1.,Color.WHITE,1.,0.,tag,model.spec)
	_draw_mortal_blood(d.pos,drops,false,tag)
	if d.hp>0. and (mask_only or game.swing>0. or game.attack_pose_hold):
		var origin:Vector2=bandit_probe_origin if bandit_probe_origin.is_finite() else game.player
		var guard_shield:bool=d.mode=="guard" and Bandits.shield(d)!="" and game._guard_ray_distance(d.pos.direction_to(origin),11.,d.bandit_data.face,Bandits.shield(d))>0.
		var body=Bandits.render(d,game.clock,true,guard_shield)
		if bandit_mask_keys.get(d,[])!=[body.last,guard_shield] or not masks.has(body.art):
			var bits:=BitMap.new()
			bits.create_from_image_alpha(body.pixels,.13)
			masks[body.art]=bits
			bandit_mask_keys[d]=[body.last.duplicate(),guard_shield]
		enemy_poses[d][1]=body.art
	if not mask_only and d.mode=="wind" and Bandits.weapon(d)!="spear" and Bandits.wind_frame(d)>=4 and bandit_trails.has(d):
		var trail:Texture2D=bandit_trails[d]
		var top:Vector2=d.pos.snapped(Vector2(2,2))-Vector2(model.ANCHOR)*2.
		draw_texture_rect(trail,Rect2(top,trail.get_size()*2.),false,view_clip_tint(Color(1,1,1,.55)))

func release_skeleton_masks(d)->void:
	if d.skeleton_body!=null:masks.erase(d.skeleton_body.art)
	bandit_mask_keys.erase(d)
	enemy_poses.erase(d)

func _draw_modular_skeleton(d)->void:
	var aim:Vector2=EnemyTactics.movement_facing(d,game._enemy_target_point(d)-d.pos)
	var model=Skeletons.render(d,game.clock,aim)
	var cell:=Rect2(Vector2.ZERO,model.art.get_size())
	_pose(d.pos+Vector2(0,2.*(cell.size.y-model.ANCHOR.y)),model.art,cell,model.ANCHOR.x,2.,1.,Color.WHITE,1.,0.,game.actor_tag(d),model.spec)
	if d.hp>0. and (mask_only or game.swing>0. or game.attack_pose_hold):
		var origin:Vector2=bandit_probe_origin if bandit_probe_origin.is_finite() else game.player
		var guarded:bool=game._skeleton_blocks(d,origin)
		var body=Skeletons.render(d,game.clock,aim,true,guarded)
		if bandit_mask_keys.get(d,[])!=[body.last,guarded] or not masks.has(body.art):
			var bits:=BitMap.new()
			bits.create_from_image_alpha(body.pixels,.13)
			masks[body.art]=bits
			bandit_mask_keys[d]=[body.last.duplicate(),guarded]
		enemy_poses[d][1]=body.art

func _draw_toad_tongue(pixel:Dictionary,d)->void:
	var rect:=Rect2(Vector2(pixel.pixel),Vector2.ONE*2.)
	var pigment:Color=pixel.color
	if Burn.active(d):pigment.b+=Burn.OVERLAY_MARKER
	if Poison.active(d):pigment.b+=Poison.OVERLAY_MARKER
	draw_rect(rect,pigment)
	# Exact physical height receiver rather than assigning a long tongue
	# to the actor's ground centre (which lights north/south incorrectly).
	RenderingServer.canvas_item_add_rect(surface_canvas,rect,Color(float(pixel.height)/100.,0.,.212))
	if outdoor_shadow_layer!=null and game.daylight()>0.:
		var cast:Vector2=(Vector2(pixel.ground)+game.solar_vector()*float(pixel.height)).snapped(Vector2.ONE*2.)
		RenderingServer.canvas_item_add_rect(outdoor_shadow_layer.get_canvas_item(),Rect2(cast,Vector2.ONE*2.),Color.WHITE)

const IdolCollapse=preload("res://idol_collapse.gd")
var idol_texture:Texture2D
var idol_material:Texture2D
func _prepare_idol()->void:
	if idol_texture==null:
		idol_texture=load("res://art/idol_developer.png")
		idol_material=load("res://art/idol_developer_spec.png")

func begin_idol_collapse(d)->void:
	_prepare_idol()
	d.idol_collapse=IdolCollapse.prepare(idol_texture.get_image(),idol_material.get_image(),hash(d.pos))

func _draw_creature(d)->void:
	if d.creature=="idol":
		_prepare_idol()
		if d.mode=="dead" and not d.idol_collapse.is_empty():
			var pose:=IdolCollapse.frame(d.idol_collapse,DeathPose.phase("idol",d.timer))
			var region:=Rect2(Vector2.ZERO,pose.ink.get_size())
			_pose(d.pos+Vector2(0,2.*(region.size.y-IdolCollapse.ANCHOR.y)),pose.ink,region,IdolCollapse.ANCHOR.x,2.,1.,Color.WHITE,1.,0.,game.actor_tag(d),pose.spec)
			return
		var region:=Rect2(Vector2.ZERO,idol_texture.get_size())
		_pose(d.pos+Vector2(0,2.*(region.size.y-63.)),idol_texture,region,28.,2.,1.,Color.WHITE,1.,0.,game.actor_tag(d),idol_material)
		return
	if Bees.untouchable(d) and d.hp<=0.:return
	if Skeletons.modular(d):
		_draw_modular_skeleton(d)
		return
	if d.creature=="bandit":
		_draw_bandit(d)
		return
	var sheet:=_creature_sheet(d.creature)
	if sheet.is_empty(): return
	var info:=creature_pose(d)
	var atlas:Resource=sheet.atlas
	var span:Vector2i=atlas.get_meta("clips")[info.clip]
	var heading:=posmod(roundi(Vector2(info.facing).angle()*8./TAU),8)
	var frame:=clampi(floori(float(info.phase)*span.y),0,span.y-1)
	var index:=(span.x+frame)*8+heading
	var region:=Rect2(atlas.get_meta("cells")[index])
	var pivot:Vector2=atlas.get_meta("anchors")[index]
	var tint:=Color.WHITE
	if Bees.dispersing(d):tint.a=Bees.opacity(d)
	elif d.mode=="dead" and d.creature=="small_demon": tint.a=smoothstep(0.,.18,d.timer)
	# Recoil, blood and impact particles communicate physical contact without
	# multiplying the authored pigment. The separate burn, poison and
	# death/dispersal passes still retain their genuine status effects.
	var scale_by:=6. if d.boss_one else 2.
	_pose(d.pos+Vector2(0.,scale_by*(region.size.y-pivot.y)),sheet.texture,region,pivot.x,scale_by,1.,tint,1.,0.,game.actor_tag(d),sheet.spec)

func _draw_visible_enemy(d)->void:
	# The explicit debug highlight remains an intentional X-ray mode.
	# Normal actors and their attached pigment/material effects use the
	# same paired per-pixel projected masonry depth test.
	if view_clip_enabled and not game.settings.highlight_enemies:
		var index:int=game.enemies.find(d)
		view_clip_slot=index if index>=0 and index<12 else -1
	if d.mode=="dead" and game.EnemyKind.demon_actor(d):
		_draw_demon_dispersal(d)
	else:
		_draw_devil(d)
		burn_visuals.draw_actor(self,d,d.pos)
	view_clip_slot=-1

func _draw_devil(d) -> void:
	if not d.creature.is_empty():
		_draw_creature(d)
		return
	if d.dragon:
		_draw_dragon(d)
		return
	if directional:
		_draw_turning_enemy(d)
		return
	var frame := 0
	var scale_by := 0.151 if not d.elite else 0.185
	var tint := Color.WHITE
	var stretch := 1.0 + 0.026*sin(3.2*game.clock+d.stride)
	var p: Vector2 = d.pos
	match d.mode:
		"walk":
			frame = [1,0,2,0][int(d.stride)%4]
		"lunge", "recover":
			frame = 4
		"stagger":
			frame = 5
		"dead":
			frame = 5
			tint.a = clampf(d.timer*3,0,1)
			stretch = 0.74+d.timer*0.4
	if d.cantor:
		var pose := 0
		if d.mode == "chant":
			pose = 1
		elif d.mode == "recover" or d.mode == "stagger":
			pose = 2
		p.y -= 4+sin(game.clock*3.1)*3
		if d.mode == "dead":
			stretch *= d.timer*1.8
		_pose(p,CANTOR,Rect2(pose*724,0,724,724),362,0.109,1,tint,stretch,0.,game.actor_tag(d))
	else:
		_pose(p,DEMON,DEVIL_FRAMES[frame],DEVIL_PIVOTS[frame],scale_by,-d.facing,tint,stretch,0.,game.actor_tag(d))

# Non-boss health is communicated by persistent native blood stains.
# The separate BossOneBar owns the only visible enemy health meter.

func _ritual(at: Vector2, progress: float, detonating: bool) -> void:
	var ink := Color(1.0,0.31,0.12,0.55+0.45*progress)
	if detonating:
		draw_arc(at,game.BLAST_RADIUS,0,TAU,52,ink,1)
	draw_arc(at,game.BLAST_RADIUS-4.,0,TAU*progress,52,Color("f7ce7f"),1.6)
	for i in 8:
		var ray := Vector2.from_angle(PI*i*0.25)
		draw_line(at+ray*48,at+ray*58,Color("ccb784"),1)
		if detonating:
			var start := at+ray*28
			draw_line(start,start+Vector2.UP*progress*(35+10*sin(i)),Color(1,0.46,0.16,progress),2)
		else:
			draw_line(at+ray*37,at+ray.rotated(PI*0.75)*37,Color("927e57",.52),1)

func draw_brazier_body(p: Vector2, lit: bool, register_surface := true, wall := -1) -> void:
	# The original arena and expedition use the same feet, bowl and rim.
	var iron := Color("433536")
	var rim := Color("b88650")
	var coverage := _fixture_material(wall,false,16.)
	for side in [-1,1]:
		var start := p+Vector2(side*10,0)
		var finish := p+Vector2(side*6,-21)
		draw_line(start,finish,iron,5.)
		draw_line(p+Vector2(side*9,0),p+Vector2(side*5,-21),rim,2.)
		if register_surface:
			RenderingServer.canvas_item_add_line(surface_canvas,start,finish,coverage,5.)
	var courses := [
		[Rect2(-13,-4,26,4),iron], [Rect2(-10,-20,20,6),iron],
		[Rect2(-14,-26,28,8),Color("855338")], [Rect2(-16,-28,32,4),rim],
		[Rect2(-14,-30,28,4),Color("f67523") if lit else Color("534639")],
	]
	for course in courses:
		var box := Rect2(p+course[0].position,course[0].size)
		draw_rect(box,course[1])
		if register_surface:
			RenderingServer.canvas_item_add_rect(surface_canvas,box,coverage)

# The native two-state ground decal has no elevated coverage.
func draw_camp_ground(p:Vector2,lit:bool) -> void:
	var texture:Texture2D=preload("res://art/dungeon_props/camp_lit.png") if lit else preload("res://art/dungeon_props/camp_unlit.png")
	var size:=texture.get_size()*2.
	var top:Vector2=(p-size*.5).snapped(Vector2(2,2))
	var dest:=Rect2(top,size)
	draw_texture_rect(texture,dest,false,Color(1.,1.,0.))
	RenderingServer.canvas_item_add_texture_rect(surface_canvas,dest,texture.get_rid(),false,Color(0.,0.,.212))

func _brazier(p: Vector2) -> void:
	# Preserve the original arena fire treatment.
	draw_brazier_body(p,true,false)
	draw_set_transform(p)
	var t := floorf(game.clock*12.0)
	for i in 5:
		var x := i*5-10
		var h := 8+int(4*sin(t*1.41+i*2.35))+6*(2-absi(i-2))
		for j in range(0,h,2):
			var drift := roundf(sin(i+j*0.31-t*0.98)*j*0.14)*2
			var w := 2+floorf(4*(1.0-float(j)/h))*2
			draw_rect(Rect2(x+drift-w*0.5,-30-j,w,2),Color("ee6b1f") if j>h/2 else Color("ffc44a"))
		draw_rect(Rect2(x-2,-34,6,6),Color("fff3ae"))
	for i in 6:
		var f := fmod(game.clock*0.47+i*0.17,1.0)
		draw_rect(Rect2(sin(f*9+i)*10,-36-f*46,2,2),Color(1,0.61,0.12,1-f))
	draw_set_transform(Vector2.ZERO)
