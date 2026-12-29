shader_type canvas_item;
render_mode unshaded;
uniform vec2 camera;
uniform float span=.5;
uniform float global_light = 0.;
// Generated dungeon only: an unlit knight no longer produces magic
// candlelight. The touch-sense overlay is not a physical emitter.
uniform bool dungeon_touch_enabled=false;
// Wilderness only: diffuse sunlight and weaker local vignette. Zero
// preserves every pre-existing dungeon/arena lighting path.
uniform float outdoor_daylight = 0.;
uniform bool outdoor_scene=false;
uniform vec4 outdoor_grade=vec4(0.);
uniform vec3 outdoor_sun=vec3(-.43,-.32,.84);
uniform float tree_opacity[48];
uniform bool show_exit_path = false;
uniform bool highlight_enemies = false;
uniform bool aetherial_visible=false;
bool aetherial_contour(float b) {return abs(b-87./255.)<.001 || abs(b-94./255.)<.001;}
uniform float face_exposure[15];
uniform float wall_height = 56.;
uniform bool local_wall_cover = false;
uniform int fixture_count = 0;
uniform int boss_brazier_mask=0;
uniform float boss_brazier_power=3.;
uniform sampler2D boss_receiver_atlas: filter_nearest, repeat_disable;
uniform vec2 boss_receiver_origin;
uniform vec4 boss_receiver_rect;
// One native giant receiver uses the existing boss atlas sampler; the
// Basilisk retains priority if both are spawned in a developer arena.
uniform int chief_receiver_slot=-1;
// The sole dungeon bonfire has a stronger output, without duplicating lamps.
uniform int campfire_fixture = -1;
uniform float campfire_power = 1.65;
// Bonfire-only continuous visual time, unaffected by entering camp view.
uniform float campfire_clock = 0.;
// Surface-space flame center, radius, and projected height above the foot.
uniform vec4 fixtures[8];
uniform float fixture_extra_power[8];
// Ground projection for blocker rays and the source boulder ID, if any.
uniform vec3 fixture_grounds[8];
// Mobile fire sources use the same BRDF and finite shadow ray as a
// brazier. Fixed fixture and roof-aperture slots remain independent.
// XY = ground contact, Z = source height, W = caster index+1 and type
// (0 burn, 1 bandit torch, 2 bandit lantern, packed in groups of 16).
uniform int dynamic_fixture_count=0;
uniform vec4 dynamic_fixture_lights[25];
uniform int throwable_fire_count=0;
uniform vec4 throwable_fire_lights[8];
uniform float throwable_fire_power[8];
uniform float saturation=1.;
uniform float wear=1.;
// Floor one only: light landing xy, shaft radius, fixed aperture Y offset.
uniform int roof_count=0;
uniform vec4 roof_fissures[3];
uniform float roof_slants[3];
uniform float roof_daylight=0.;
uniform float roof_height=176.;
uniform float roof_scatter_strength=.32;
uniform float roof_light_radius=360.;
uniform float roof_light_height=30.;
uniform vec2 roof_source_offset=vec2(0.);
uniform float roof_power_scale=1.;
uniform int roof_puddle_count=0;
uniform vec4 roof_puddles[15];
uniform sampler2D trail_sheet : filter_nearest, repeat_disable;
uniform sampler2D trail_shield_mask : filter_nearest, repeat_disable;
uniform bool trail_shield_front=false;
uniform vec4 trail_rect;
// Native world-space heel impacts: XY center, Z seconds, signed W strength
// (positive water, negative blood). Both actual wet material tags gate them.
uniform int wet_impulse_count=0;
uniform vec4 wet_impulses[16];
uniform float dithering=1.;
uniform float trail_alpha=0.;
uniform vec2 player;
// Independent horse ground receiver; its pigment is never hero self-light.
uniform vec2 horse_ground;
uniform vec4 hand_lamp; // projected body center and the same player ground anchor
uniform bool held_torch;
uniform bool censer_light=false; // only the weak equipped thurible self-fill
// Character-local illumination, separate from the body-centred physical lamp.
// XY = projected equipped wick, Z = signed depth toward the observer,
// W = torch pulse selector. These sources read only the hero material tag.
uniform int hero_lamp_count=0;
uniform vec4 hero_lamps[3];
uniform vec2 hero_sprite_foot;
uniform int hero_carried_extra=-1;
uniform int extra_count=0;
uniform vec2 extra_lamps[9];
uniform float cover[26];
uniform vec2 fire;
uniform float clock;
uniform float injury;
uniform float flash;
uniform float parry;
uniform vec2 figures[12];
uniform int follower_count=0;
uniform vec2 follower_feet[8];
uniform int follower_dogs=0;
uniform int normal_sheets;
uniform int wary_eye_mask=0;
uniform vec4 wary_eye_points[12]; // one native world texel centre per visible eye
uniform int small_demon_sheets; // registered red-eyed small demon actor slots only
uniform int bandit_lamp_sheets; // source carrier native luminous pixels
uniform vec2 regent;
uniform float bone_opacity = 1.;
uniform vec2 eruption;
uniform float eruption_time;
uniform sampler2D weather_map : filter_nearest, repeat_enable;
uniform sampler2D flagstones : filter_nearest, repeat_disable;
uniform vec4 flagstone_bounds=vec4(0.,-2000.,1728.,2600.);
uniform sampler2D under_color : filter_nearest, repeat_disable;
uniform sampler2D under_material : filter_nearest, repeat_disable;
uniform float passage_opacity[5];
uniform sampler2D material_map : filter_nearest, repeat_disable;
uniform sampler2D wall_relief : filter_linear, repeat_disable;
uniform float dry_gloss = .19;
uniform float damp_gloss = .70;
uniform bool perspective = false;
#include "res://wall_projection.gdshaderinc"

float brick_depth(vec2 at, vec2 face, vec4 box, int id) {
	vec2 p=stair_pixel(at,face,id);
	if (p.x<0. || texelFetch(wall_relief,ivec2(p),0).a<=.5) p=brick_pixel(at,face,box,id);
	return textureLod(wall_relief,p/vec2(textureSize(wall_relief,0)),0.).b;
}

vec3 surface_at(vec2 uv) {
	return texture(material_map,uv).rgb;
}
uniform float specular_strength : hint_range(0.0,2.0) = 1.0;
const vec3 LUMA = vec3(.299,.587,.114);

// Intersect the actual ground footprints. Only the surface receiving
// the light can skip its own blocker. Heights project back onto the floor.
bool crosses(vec4 box, vec2 src, vec2 inv) {
	vec2 a=(box.xy-src)*inv;
	vec2 b=(box.zw-src)*inv;
	vec2 lo=min(a,b), hi=max(a,b);
	return max(max(lo.x,lo.y),0.) < min(min(hi.x,hi.y),1.);
}

#include "res://lantern_visibility.gdshaderinc"

bool wall_crosses(int id,vec2 src,vec2 inv) {
	vec4 box=walls[id];
	if (!diagonal_wall(id)) return crosses(box,src,inv);
	vec2 local=diagonal_local_point(src,box,id);
	vec2 ray=diagonal_local_vector(1./inv,id);
	return crosses(diagonal_local_box(id),local,inverse_ray(ray));
}
float visible(vec2 src, vec2 target, int owner) {
	// Visible brick faces point south. Skip self-intersection only from
	// that half-space. A grazing light cannot illuminate the far corner.
	if (owner>=0 && owner<15 && !diagonal_wall(owner) && src.y<=walls[owner].w) return 0.;
	vec2 ray = target-src;
	vec2 inv = 1.0 / mix(ray,vec2(.0001),lessThan(abs(ray),vec2(.0001)));
	float len2 = max(dot(ray,ray),0.01);
	// The lamp is above the fingers and bottom ribs. They cast short
	// contact shadows in the pigment pass, not full-height wall shadows.
	if(src.y< -460. && target.y< -460.) return 1.;
	for (int i=0;i<15;i++) {
		if (i!=owner && wall_crosses(i,src,inv)) return 0.;
	}
	for(int i=0;i<11;i++) {
		vec3 rock = rocks[i];
		vec2 v = rock.xy-src;
		float t = clamp(dot(v,ray)/len2,0.,1.);
		// The chipped silhouette can end just inside the collision circle.
		// Permit light to reach exposed paving on the near side.
		if (i+15!=owner && t<1. && length(v-ray*t)<rock.z) return 0.;
	}
	return 1.0;
}

// Fine relief is independent of the height used for shadow projection.
float depth_at(vec3 adjacent, vec3 center, bool rock) {
	if (adjacent.b<.93 || abs(adjacent.g-center.g)>.01) adjacent=center;
	return rock ? adjacent.r*12. : (adjacent.b-.94)/.06;
}

float shine(vec3 n,vec2 to_light,float gloss,float ior) {
	vec3 l=normalize(vec3(to_light,71.));
	vec3 view=normalize(vec3(0.,.26,.96));
	vec3 half_dir=normalize(l+view);
	float f0=(ior-1.)/(ior+1.);
	f0*=f0;
	float fresnel=f0+(1.-f0)*pow(1.-clamp(dot(view,half_dir),0.,1.),5.);
	float ndh=clamp(dot(n,half_dir),0.,1.);
	float lobe=mix(pow(ndh,8.),pow(ndh,mix(14.,55.,gloss)),.64);
	return max(dot(n,l),0.)*lobe*fresnel*18.;
}

// A compact screen-space relief model for the native knight. Light from
// the torch above the hand, lantern in front, or overhead backpost actually
// reaches the nearer surfaces first. No visibility/lighting query changes
// the world-space source, shadow rays, fixtures, or other actor materials.
float hero_specular(vec3 n,vec3 l,float gloss,float ior) {
	vec3 view=vec3(0.,0.,1.);
	vec3 half_dir=normalize(l+view+vec3(.0001));
	float f0=(ior-1.)/(ior+1.);
	f0*=f0;
	float fresnel=f0+(1.-f0)*pow(1.-clamp(dot(view,half_dir),0.,1.),5.);
	float ndh=clamp(dot(n,half_dir),0.,1.);
	float lobe=mix(pow(ndh,8.),pow(ndh,mix(14.,55.,gloss)),.64);
	return max(dot(n,l),0.)*lobe*fresnel*18.;
}

void hero_self_light(vec2 world,vec3 n,vec3 mat,float ior,float pulse,float sight,
		out vec3 diffuse,out vec3 gloss,out vec3 haze) {
	diffuse=vec3(0.);
	gloss=vec3(0.);
	haze=vec3(0.);
	vec2 body=(world-hero_sprite_foot+vec2(0.,36.))/vec2(21.,40.);
	vec3 normal=normalize(vec3(body+n.xy*.3,.8));
	float energy=0.;
	float reflected=0.;
	for(int k=0;k<hero_lamp_count;k++) {
		vec4 lamp=hero_lamps[k];
		vec3 ray=vec3(lamp.xy-world,lamp.z);
		float gap=length(ray);
		vec3 l=normalize(ray+vec3(.001));
		// Reflected warm light reaches all of the visible silhouette and
		// its weapons. It is not a second point source and has no central
		// hotspot. Two held lights cannot double this material fill.
		float strength=sight*brightness*wick.z*mix(1.,pulse,lamp.w)*(censer_light ? .38 : 1.);
		reflected=max(reflected,strength);
		float fall=1.-smoothstep(8.,105.,gap);
		float incidence=mix(.22,1.3,smoothstep(-.25,.85,dot(normal,l)));
		float power=strength*fall*incidence*.86;
		// A bright golden haze surrounds the actual projected wick rather
		// than the player's body center, clipped to registered hero pixels.
		vec2 glow_ray=lamp.xy-world;
		haze+=vec3(.48,.23,.045)*strength*exp2(-dot(glow_ray,glow_ray)*.0045);
		vec3 tint=vec3(1.22,.81,.45);
		energy+=power;
		diffuse+=tint*power;
		gloss+=hero_specular(normal,l,mat.g,ior)*power*vec3(1.08,.72,.39);
	}
	diffuse+=vec3(.026,.076,.085)*smoothstep(0.,.3,energy);
	diffuse+=vec3(1.08,.91,.72)*.67*reflected;
	gloss*=mix(vec3(1.),vec3(1.,.72,.33),mat.b)*mat.r*specular_strength;
}

float bayer(vec2 p) {
	vec2 b = mod(floor(p),2.);
	return 2.*mod(b.x+b.y,2.)+b.y;
}

// A single native texel on the ground boundary marks the collision plane.
// Check the footprint even when a different projected face overlaps it.
float barrier_light(vec2 world, vec2 source) {
	float rim=0.;
	for (int i=0;i<15;i++) {
		vec4 box=walls[i];
		if (any(lessThan(world,box.xy)) || any(greaterThanEqual(world,box.zw))) continue;
		vec2 boundary=world;
		float facing=0.;
		if (world.y>=box.y && world.y<box.y+2. && player.y<box.y) {
			boundary.y=box.y-.25;
			facing=box.y-source.y;
		} else if (world.x<box.x+2. && player.x<box.x) {
			boundary.x=box.x-.25;
			facing=box.x-source.x;
		} else if (world.x>=box.z-2. && player.x>box.z) {
			boundary.x=box.z+.25;
			facing=source.x-box.z;
		} else continue;
		// The same visibility test rejects a boundary inside a neighbour.
		// Never project a ground edge up a neighbouring face.
		float halo=ground_halo(source-boundary);
		if (halo>0.) rim=max(rim,halo*smoothstep(0.,10.,facing)*soft_visibility(source,boundary,-1,-1,vec2(39.,0.))*actor_visibility(source,boundary,-1,vec2(39.,0.)));
	}
	return rim;
}

// A finite tilted cylinder: the projected-camera ray at elevation z is
// mix(world,eye,z/eye_height), and the shaft centre is p+axis*z/roof_height.
// Integrate only the actual segment in front of the current material. No
// normalized projected direction (which degenerates when looking straight
// down a beam), virtual apex, forced compass direction or extrapolation.
float shaft_chord(vec2 origin, vec2 travel, float radius, float lower, float ray_length) {
	float m=dot(travel,travel);
	float lo=lower, hi=1.;
	if (m<.0001) {
		if (dot(origin,origin)>=radius*radius) return 0.;
	} else {
		float nearest=-dot(origin,travel)/m;
		vec2 gap=origin+travel*nearest;
		float remaining=radius*radius-dot(gap,gap);
		if (remaining<=0.) return 0.;
		float half_span=sqrt(remaining/m);
		lo=max(lo,nearest-half_span);
		hi=min(hi,nearest+half_span);
	}
	float distance_in_shaft=max(0.,hi-lo)*ray_length;
	return 1.-exp2(-distance_in_shaft*.065);
}

vec3 shade(vec3 paper, vec3 dx, vec3 dy, vec3 mat, vec3 mat_left, vec3 mat_right, vec3 mat_up, vec3 mat_down, vec2 uv, vec2 world, vec2 lamp_gap) {
	if (aetherial_visible && aetherial_contour(mat.b)) return vec3(float(mat.b<.35));
	vec3 n = normalize(vec3(clamp(vec2(dot(dx,LUMA),dot(dy,LUMA))*1.65,vec2(-1.),vec2(1.)),1.));
	vec2 receiver=world;
	int owner=-1;
	int actor_receiver=-1;
	bool boss_receiver=false;
	bool chief_receiver=false;
	bool cap=perspective && abs(mat.b-.18)<.004;
	bool lintel=perspective && mat.b>.93 && round(mat.g*32.)>float(FIRST_LINTEL);
	bool stone=mat.b>.93;
	float value=dot(paper,LUMA);
	float ior=mix(1.34,1.62,mat.r);
	float recess=1.;
	bool ceiling=false;
	vec2 facing=vec2(0.,1.);
	vec2 surface=world;
	vec2 stride=vec2(0.);
	bool projected=false;

	float water=0.;
	float blood=0.;
	float cutaway=0.;
	vec3 shape=vec3(0.,0.,1.);
	float height=0.;
	int follower_code=int(round(mat.b*255.));
	int follower_id=follower_code-58-(follower_code>60 ? 1 : 0);
	bool follower=follower_code>=58 && follower_code<=66 && follower_code!=60 && follower_id<follower_count;
	bool hero=mat.b>.375 && mat.b<.475;
	// 48..52 reserve an independent outdoor horse material range. This
	// prevents the rider's directional self-wick and night-wash reveal
	// from also lighting a parked horse from elsewhere on the battlefield.
	bool equine=outdoor_scene && follower_code>=48 && follower_code<=52;
	bool held_flame=hero && mat.g<.08 && mat.b>.429;
	bool ember=hero && mat.b>.439 && !held_flame;
	bool bones=mat.b>.475 && mat.b<.575;
	bool actor=mat.b>.575 && mat.b<.92;
	bool demon_eye=false;
	bool wary_eye=false;
	bool bandit_flame=false;
	int prop_tag=int(round(mat.b*255.))-20;
	float prop_height_byte=round(mat.g*255.);
	int prop_index=prop_tag+24*int(floor(prop_height_byte/128.));
	bool solid_prop=local_wall_cover && prop_tag>=0 && prop_tag<24 && prop_index<solid_prop_count && solid_prop_heights[clamp(prop_index,0,47)]>0.;
	bool prop=mat.b>.207 && mat.b<.224;
	bool lit_candle=prop && mat.b>.218;
	bool fixture_flame=mat.b>.265 && mat.b<.278;
	bool burn_flame=abs(mat.b-.285)<.006;
	// Green is zero for actor combustion; thrown ground tongues carry their fade.
	bool flask_flame=burn_flame && mat.g>0.;
	float flask_fade=mat.g;
	// Quarter-slot host ID marks a projected wall torch or its ember.
	bool mounted_flame=fixture_flame && abs(mat.g*32.-round(mat.g*32.))>.125;
	bool route=show_exit_path && mat.b>.345 && mat.b<.367;
	if (cap) {
		height=mat.r*eye_height;
		receiver=mix(world,eye,mat.r);
		mat=vec3(.09,.42,0.);
		ior=1.42;
	} else if (stone) {
		owner=int(round(mat.g*32.))-1;
		bool rock=owner>=15 && !lintel;
		ceiling=!perspective && !rock && mat.r>.98;
		vec2 slope=vec2(depth_at(mat_left,mat,rock)-depth_at(mat_right,mat,rock),
		                depth_at(mat_up,mat,rock)-depth_at(mat_down,mat,rock));
		vec2 bevel=vec2(dot(dx,LUMA),dot(dy,LUMA));
		float face=rock ? smoothstep(.075,.17,value) : smoothstep(.942,.984,mat.b);
		float mask=cover[clamp(owner,0,25)];
		if (!rock && !lintel) {
			cutaway=local_wall_cover ? 0. : 1.-mask;
			if (local_wall_cover) mask=1.;
			// End the ray just outside the face instead of rounding
			// an encoded height into the neighbouring wall.
			receiver.y=walls[owner].w+.25;
			if (!local_wall_cover && cutaway>.001) receiver=mix(receiver,player,cutaway);
		}
		if (lintel) mask=1.;
		recess=mix(1.,mix(.57,1.,face),mask);
		float facet=(value-.26)*.34;
		n=normalize(vec3(clamp(slope*(rock?.95:.33)+bevel*.34,vec2(-.65),vec2(.65))
		                 +vec2(facet,.07-facet),1.));
		if (rock) {
			vec3 b=rocks[clamp(owner-15,0,10)];
			vec2 local=(world-b.xy+vec2(0.,b.z*.21))/(b.z*vec2(1.,1.12));
			float dome=sqrt(max(0.,1.-dot(local,local)));
			shape=normalize(vec3(local,max(.09,dome))+.44*vec3(slope,0.));
			height=b.z*(.25+.82*dome);
			receiver=b.xy+local*b.z;
			n=shape;
		} else {
			height=mat.r*max(100.,wall_height+16.);
			if (perspective) {
				projected=true;
				vec4 box;
				float t;
				if (lintel) {
					box=arches[owner-FIRST_LINTEL];
					t=lintel_entry(box,inverse_ray(world-eye),facing);
				} else {
					box=walls[owner];
					t=wall_entry_for(box,eye,inverse_ray(world-eye),owner,facing);
				}
				receiver=mix(eye,world,t)+facing*.25;
				surface=wall_uv_for(world,facing,t,owner,stride);
				height=surface.y;
				// Derive the bevel in the wall plane, excluding floor and sprite edges.
				vec2 du=vec2(2.,0.), dz=du.yx;
				vec2 grad=vec2(brick_depth(surface-du,facing,box,owner)-brick_depth(surface+du,facing,box,owner),
					brick_depth(surface-dz,facing,box,owner)-brick_depth(surface+dz,facing,box,owner));
				n=normalize(vec3(grad*8.*min(1.,2./max(2.,length(stride))),1.));
			}
			shape=normalize(vec3(n.x*.72,-n.y*.72,1.));
			n=shape;
		}
		// The wet sample from the material comparison, with recessed mortar.
		ior=1.82;
		mat=vec3(mix(.012,.94,face)*mask*mask,.8,0.);
	} else if (solid_prop) {
		owner=FIRST_PROP_OWNER+prop_index;
		vec4 box=solid_prop_boxes[prop_index];
		height=mod(prop_height_byte,128.);
		receiver=clamp(world+vec2(0.,height),box.xy,box.zw);
		float packed_normal=round(mat.r*255.);
		vec2 xy=vec2(mod(packed_normal,16.),floor(packed_normal/16.))/15.*2.-1.;
		shape=normalize(vec3(xy,sqrt(max(0.,1.-dot(xy,xy)))));
		n=shape;
		mat=vec3(.18,.67,0.);
		ior=1.48;
		// Locked chests have authored cool-neutral iron bands and rivets.
		// Distinguish those pixels from the brown wood using their pigment;
		// both still use the real registered normal and height data.
		if (solid_prop_kinds[prop_index]==27 && paper.b>=paper.r*.94 && paper.g>=paper.r*.99) {
			mat=vec3(.72,.36,.15);
			ior=2.2;
		} else if (solid_prop_kinds[prop_index]==28 && paper.b>=paper.r*.86 && paper.g>=paper.r*.94) {
			// Rusty iron cell grille: bare steel responds to moving lights,
			// while warm oxide remains matte. Geometric normals stay exact.
			mat=vec3(.61,.43,.12);
			ior=2.0;
		}
	} else if (bones) {
		owner=30;
		receiver.y=clamp(world.y+24.,regent.y-45.,regent.y+122.);
	} else if (actor) {
		int id=clamp(int(floor((mat.b-.585)/.027)),0,11);
		actor_receiver=id;
		if ((wary_eye_mask & (1<<id))!=0) {
			vec4 eyes=wary_eye_points[id];
			wary_eye=all(lessThan(abs(world-eyes.xy),vec2(.75))) || all(lessThan(abs(world-eyes.zw),vec2(.75)));
		}
		// Only the tiny authored red lenses, with their registered eye material,
		// stay readable against the near-black demon. Never light its body.
		demon_eye=(small_demon_sheets & (1<<id))!=0 && abs(mat.g-45./255.)<.035 && paper.r>.25 && paper.r>paper.g*2.5 && paper.r>paper.b*2.2;
		receiver=figures[id];
		boss_receiver=(actor_shadow_large_mask & (1<<id))!=0;
		chief_receiver=(actor_shadow_double_mask & (1<<id))!=0;
		float actor_scale=boss_receiver ? 3. : (chief_receiver ? 2. : 1.);
		vec2 body=((world-receiver)/actor_scale+vec2(0.,22.))/vec2(22.,31.);
		shape=normalize(vec3(body*.8+n.xy*.35,.7));
		height=clamp(receiver.y-world.y,0.,64.*actor_scale);
		if (boss_receiver || (chief_receiver && chief_receiver_slot==id)) {
			float native_pitch=boss_receiver ? 6. : 2.;
			ivec2 cell=ivec2(floor((world-boss_receiver_origin)/native_pitch));
			if (all(greaterThanEqual(cell,ivec2(0))) && all(lessThan(cell,ivec2(boss_receiver_rect.zw)))) {
				vec4 relief=texelFetch(boss_receiver_atlas,ivec2(boss_receiver_rect.xy)+cell,0);
				if (relief.a>.5) {
					// Quarter-native-unit height in the baked model;
					// native texel pitch is 6 for this boss only.
					height=round(relief.r*255.)*(boss_receiver ? 1.5 : 1.);
					receiver=boss_receiver_origin+(vec2(cell)+.5)*native_pitch+vec2(0.,height);
				}
			}
		}
		mat.b=clamp((mat.b-.59-float(id)*.027)/.016,0.,1.);
		bandit_flame=(bandit_lamp_sheets & (1<<id))!=0 && mat.g<.08 && mat.r<.25 && mat.b>.72;
		if ((normal_sheets & (1<<id))!=0) {
			// Two channels store the actual per-pose camera-space normal.
			// Rotate it back to the ground plane of the baking camera.
			vec2 xy=mat.rg*2.-1.;
			float z=sqrt(max(0.,1.-dot(xy,xy)));
			shape=normalize(vec3(xy.x,(z-xy.y)*.7071,(z+xy.y)*.7071));
			n=shape;
			mat.r=mix(.12,.31,mat.b);
			mat.g=.61;
			ior=1.46;
		}
	} else if (follower) {
		receiver=follower_feet[clamp(follower_id,0,7)];
		if ((follower_dogs & (1<<follower_id))!=0) {
			vec2 xy=mat.rg*2.-1.;
			float z=sqrt(max(0.,1.-dot(xy,xy)));
			shape=normalize(vec3(xy.x,(z-xy.y)*.7071,(z+xy.y)*.7071));
			n=shape;
			height=clamp(receiver.y-world.y,0.,32.);
			mat.r=.14;
			mat.g=.61;
			ior=1.46;
		} else {
			shape=normalize(vec3((world-receiver+vec2(0.,36.))/vec2(21.,40.)+n.xy*.25,.8));
			height=clamp(receiver.y-world.y,0.,70.);
		}
		mat.b=0.;
	} else if (equine) {
		receiver=horse_ground;
		shape=normalize(vec3((world-horse_ground+vec2(0.,36.))/vec2(44.,50.)+n.xy*.25,.8));
		height=clamp(horse_ground.y-world.y,0.,96.);
		mat.b=clamp((mat.b-48./255.)/.045,0.,1.);
	} else if (hero) {
		receiver=player;
		shape=normalize(vec3((world-player+vec2(0.,36.))/vec2(21.,40.)+n.xy*.25,.8));
		height=clamp(player.y-world.y,0.,70.);
	} else if (prop || fixture_flame || burn_flame) {
		owner=flask_flame ? -1 : int(round(mat.g*32.))-1;
		height=mat.r*100.;
		// Invert the bracket projection for the physical light receiver.
		float mount=flask_flame ? 0. : mat.g*32.-float(owner+1);
		if (perspective && owner>=0 && owner<15 && abs(mount)>.125) {
			receiver.x=mix(world.x,eye.x,height/eye_height);
		}
		receiver.y=(owner>=0 && owner<15) ? walls[owner].w+12. : world.y+height;
		shape=normalize(vec3(n.xy*.65,1.));
		mat=vec3(.18,.48,0.);
		ior=1.48;
	} else if (abs(mat.b-95./255.)<.00196) {
		// Dynamic pools use the same material depth, ripple tilt, gloss
		// and wet-step disturbance as baked Weathering.puddle rows.
		water=mat.r;
		n=normalize(vec3(0.,-.14+(mat.g-.5)*.84,1.));
		mat=vec3(1.,.98,0.);
		ior=1.33;
	} else if (mat.b>.295 && mat.b<.34) {
		blood=mat.r;
		n=normalize(vec3(.02,-.13+(mat.g-.5)*.54,1.));
		mat=vec3(.42,.96,0.);
		ior=1.36;
	} else {
		// The static map uses the same world origin and texels as the paving.
		// One plane per stone. Surface wear, joints and inlays break the sheen.
		vec2 floor_uv=(world-flagstone_bounds.xy)/flagstone_bounds.zw;
		vec3 slab=texture(flagstones,floor_uv).rgb;
		if (local_wall_cover && (any(lessThan(floor_uv,vec2(0.))) || any(greaterThanEqual(floor_uv,vec2(1.))))) slab=vec3(0.);
		float face=smoothstep(.108,.175,value)*(1.-smoothstep(.028,.073,paper.r-paper.g));
		float polish=slab.b*face;
		if (slab.r<.1 && slab.b>.55 && paper.r<=paper.g && value>.10) {
			water=slab.b;
		}
		mat=vec3(.94*polish,.80,0.);
		ior=1.82;
		vec2 tilt=(slab.rg-.5)*vec2(.43,.29);
		n=normalize(vec3(tilt+vec2(.0,-.17),1.));
		if (water>0.) {
			n=normalize(vec3(0.,-.14+(slab.g-.5)*.84,1.));
			mat=vec3(1.,.98,0.);
			ior=1.33;
		}
	}
	// Footstep rings deform only actual liquid normals. The material
	// atlas stays categorical; neither a ring nor a droplet writes IDs.
	// Blood is viscous and smaller/slower than freely rippling water.
	float wet_ring=0.;
	if (wet_impulse_count>0 && (water>0. || blood>0.)) {
		vec2 disturbance=vec2(0.);
		for (int i=0;i<16 && i<wet_impulse_count;i++) {
			vec4 impact=wet_impulses[i];
			bool viscous=impact.w<0.;
			if ((viscous && blood<=0.) || (!viscous && water<=0.)) continue;
			vec2 local=(world-impact.xy)/vec2(1.,.72);
			float radius=length(local);
			float life=viscous ? .46 : .68;
			float wave_radius=3.+impact.z*(viscous ? 30. : 48.);
			float fade=clamp(1.-impact.z/life,0.,1.)*abs(impact.w);
			if (abs(radius-wave_radius)>10.) continue;
			float front=(radius-wave_radius)/2.15;
			float back=(radius-wave_radius+4.)/2.7;
			float crest=exp2(-front*front*1.65);
			float trough=exp2(-back*back*1.5);
			float pulse=(crest-trough*.78)*fade;
			wet_ring+=pulse;
			disturbance+=local/max(1.,radius)*pulse*(viscous ? .36 : .52);
		}
		n=normalize(vec3(n.xy+clamp(disturbance,vec2(-.65),vec2(.65)),max(.55,n.z)));
		wet_ring=clamp(wet_ring,-1.,1.);
	}
	// Keep pigment, roughness and reflectance registered to the same
	// baked weather field. Leave cloth, blood, actors and mortar alone.
	// Fixed offset per plane keeps adjacent sections continuous.
	vec2 plane=surface;
	if (projected) plane+=vec2(3.,7.)*round(dot(receiver,facing))+facing*137.;
	vec2 wear_uv=(plane+vec2(128.,2048.))/vec2(2048.,3072.);
	float amount=wear;
	// Damp patches have their own feathered Wear, independent of the shaft
	// landing position or calendar; no hard-edged wear rectangles.
	float roof_wear=0., roof_scatter=0.;
	if (!stone && !cap && !lintel) {
		for (int i=0;i<15 && i<roof_puddle_count;i++) {
			vec4 pool=roof_puddles[i];
			vec2 local_pool=world-pool.xy;
			vec2 radius_pool=pool.zw*vec2(1.05,1.35);
			if (any(greaterThan(abs(local_pool),radius_pool))) continue;
			float radial=length(local_pool/radius_pool);
			roof_wear=max(roof_wear,1.25*(1.-smoothstep(.24,1.,radial)));
		}
		amount+=roof_wear;
	}
	// Trace real 3D shaft volumes through the same eye/ground rays as the
	// projected masonry. Each of the narrower streaks follows its own
	// fixed, parallel dust corridor in world coordinates.
	if (roof_daylight>0. && roof_scatter_strength>0. && roof_height>0. && roof_height<eye_height && !held_flame && !ember && !burn_flame && !bandit_flame) {
		float visible_height=(stone || cap || lintel || solid_prop || actor || hero || prop || fixture_flame || burn_flame) ? height : 0.;
		float lower=clamp(visible_height/roof_height,0.,1.);
		if (lower<1.) for (int i=0;i<3 && i<roof_count;i++) {
			vec4 fissure=roof_fissures[i];
			vec2 axis=vec2(roof_slants[i],fissure.w);
			vec2 ray_xy=(eye-world)*(roof_height/eye_height);
			vec2 origin=world-fissure.xy;
			vec2 travel=ray_xy-axis;
			float radius=fissure.z*.52;
			// Cheap segment bounds reject distant pixels before tracing.
			vec2 other=origin+travel;
			if (any(greaterThan(min(origin,other),vec2(radius))) || any(lessThan(max(origin,other),vec2(-radius)))) continue;
			float ray_length=length(vec3(ray_xy,roof_height));
			float halo=shaft_chord(origin,travel,radius,lower,ray_length);
			if (halo<=0.) continue;
			vec2 side=vec2(-axis.y,axis.x)/max(.001,length(axis));
			float center=shaft_chord(origin,travel,radius*.16,lower,ray_length);
			float left=shaft_chord(origin-side*radius*.49,travel,radius*.11,lower,ray_length);
			float right=shaft_chord(origin+side*radius*.53,travel,radius*.09,lower,ray_length);
			roof_scatter=max(roof_scatter,min(1.,halo*.16+center*.66+left*.40+right*.32));
		}
	}
	vec3 coating=texture(weather_map,wear_uv+(stone ? vec2(.37,.21) : vec2(0.))).rgb;
	if (projected) {
		vec2 offset=stride*.3/vec2(2048.,3072.);
		vec2 uv_wall=wear_uv+vec2(.37,.21);
		coating=(coating*2.+texture(weather_map,uv_wall-offset).rgb+texture(weather_map,uv_wall+offset).rgb)*.25;
	}
	float substrate=stone ? float(!ceiling)*smoothstep(.078,.167,value)*(1.-cutaway) :
		smoothstep(.04,.26,mat.r)*(1.-smoothstep(.025,.07,paper.r-paper.g));
	if (!outdoor_scene && outdoor_daylight<=0. && amount>0. && water==0. && blood==0. && !hero && !actor && !bones && !prop && !solid_prop && !fixture_flame && !burn_flame && substrate>.0) {
		float green=smoothstep(.027,.064,paper.g-paper.r);
		float moss=max(green*min(1.,amount),smoothstep(.35,.8,coating.r*amount))*substrate;
		// Walls retain dirt/weathering, but no default green growth.
		if (projected) moss=0.;
		float silt=clamp(coating.g*amount,0.,1.)*substrate;
		float dust=max(moss,silt);
		paper=mix(paper,paper*vec3(.58,.47,.36),silt);
		paper=mix(paper,vec3(.115,.166,.081)+coating.b*vec3(.082,.08,.028),moss);
		value=dot(paper,LUMA);
		float finish=mix(.22,1.08,coating.b)*(1.-smoothstep(.10,.78,dust));
		mat.r*=finish;
		mat.g=mix(.28,.91,coating.b)*(1.-.72*dust);
		ior=mix(1.32,1.85,clamp(finish,0.,1.));
	}
	if (projected) {
		float damp=smoothstep(.35,.8,coating.b)*clamp(amount,0.,1.);
		mat.r*=mix(dry_gloss,damp_gloss,damp);
		mat.g=mix(.25,.62,damp);
		ior=mix(1.38,1.56,damp);
	}
	if (hero || bones) mat.b=clamp(fract((mat.b+.012)*10.)*2.-.24,0.,1.);
	// Keep all physical illumination centered on the knight. The carried
	// sprite/weapon can turn or swing independently. Flicker modulates the
	// common energy, never the position of the sampled emitting disk.
	bool carrying=hand_lamp!=vec4(0.);
	vec2 source=player;
	vec2 delta=carrying ? world-hand_lamp.xy : world-source+vec2(0.,24.);
	if(bones && world.y<regent.y) {
		// Project the upright torso onto the floor before attenuating.
		float front=smoothstep(-96.,18.,source.y-regent.y);
		delta.y=mix(delta.y,regent.y-source.y+24.+(world.y-regent.y)*.24,front*bone_opacity);
	}
	bool wall_face=lintel || (stone && owner>=0 && owner<15 && !ceiling);
	// Floor and masonry share the same centered area emitter. At the
	// foot of a wall the distance agrees with the neighbouring paving.
	vec3 lamp_ray=vec3(source.x-receiver.x,39.-height,source.y-receiver.y);
	vec3 wall_fire=vec3(fire.x-receiver.x,39.-height,fire.y-receiver.y);
	float d=(local_wall_cover || wall_face) ? length(lamp_ray) : length(delta);
	// Expedition receivers use one physical distance on both floor and wall.
	if (carrying && !local_wall_cover && !wall_face && !hero && !actor && !bones) d=length(vec3(delta,39.-height));
	if (boss_receiver || chief_receiver) d=length(lamp_ray);
	float radius=lantern_radius();
	if (local_wall_cover) radius=length(vec2(radius,39.));
	float halo=light_falloff(d,radius);
	float sight=(hero || outdoor_scene || outdoor_daylight>0.) ? 1. : 0.;
	// A thrust can project through a thin wall. Reject blade fragments
	// that have emerged on the far side of the solid footprint.
	if (!perspective && hero && dot(lamp_gap,lamp_gap)>32.*32.) {
		vec2 ray=world+vec2(0.,24.)-player;
		vec2 inv=1./mix(ray,vec2(.0001),lessThan(abs(ray),vec2(.0001)));
		for (int i=0;i<15;i++) {
			if (player.y<walls[i].w && wall_crosses(i,player,inv)) sight=0.;
		}
	}
	if(outdoor_daylight<1. && !hero && (halo>0. || eruption_time>0.)) {
		vec2 ray=receiver-source;
		// Seven weighted samples across a finite flame. The penumbra
		// broadens beyond the blocker and stays tight at its foot.
		vec2 side=vec2(-ray.y,ray.x)/max(1.,length(ray))*((local_wall_cover?4.6:2.45)+.65*(wick.z-1.));
		sight=perspective ? area_visibility(player,receiver,owner,height)
			: local_wall_cover ? soft_visibility(source,receiver,owner,-1,vec2(39.,height))
			: .22*visible(source,receiver,owner);
		for(int j=1;j<=3 && !perspective && !local_wall_cover;j++) {
			vec2 off=side*float(j);
			float weight=j==1?.19:(j==2?.13:.07);
			sight+=weight*(visible(source+off,receiver,owner)+visible(source-off,receiver,owner));
		}
	}
	if (wall_face && !perspective) {
		float normal_distance=source.y-walls[owner].w;
		// Full exposure begins at the closest legal standing position.
		sight*=perspective ? 1. : local_wall_cover ? face_exposure[owner] : smoothstep(0.,3.,normal_distance);
	}
	float pulse=held_torch ? 1.+.09*sin(clock*7.)+.04*sin(clock*15.) : 1.;
	float wick_power=mix(.38,1.,carried_torch)*wick.z*pulse;
	if (outdoor_scene && !carrying) wick_power=0.;
	if (dungeon_touch_enabled && !carrying) wick_power=0.;
	float beam=sight*wick_power*(.65*halo*halo+.67*halo);
	if (!local_wall_cover) {
		beam += cutaway*(1.-sight)*wick_power*(.65*halo*halo+.67*halo);
	}
	// The centered world glow is occluded once per receiver/light. The
	// dedicated hero self-light retains its original equipment-only rule.
	if (!hero && beam>0.) beam*=actor_visibility(source,receiver,actor_receiver,vec2(39.,height));
	float flicker = .91+.08*sin(clock*7.)+.045*sin(clock*15.);
	vec2 coal = world-fire+vec2(0.,34.);
	float fd = wall_face ? length(wall_fire) : length(coal);
	float flame=0.;
	if (outdoor_daylight<1. && fd<140.) {
		vec2 ray=receiver-fire;
		vec2 side=vec2(-ray.y,ray.x)*4./max(1.,length(ray));
		float lit=.4*visible(fire,receiver,owner)
			+.3*(visible(fire+side,receiver,owner)+visible(fire-side,receiver,owner));
		flame=pow(1.-smoothstep(0.,140.,fd),2.)*flicker*lit*actor_visibility(fire,receiver,actor_receiver,vec2(39.,height));
	}
	if (wall_face) flame*=smoothstep(0.,3.,wall_fire.z);
	// Project lamp height and the receiving surface into the same space.
	if (wall_face) {
		// Finite light size softens grazing incidence at close range.
		float from_source=dot(source-receiver,facing);
		float from_fire=wall_fire.z;
		beam*=1.24/(1.+.004*max(0.,from_source));
		flame*=1.24/(1.+.004*max(0.,from_fire));
	} else if ((stone && !ceiling) || actor || hero || equine || bones || solid_prop) {
		vec2 foot=(stone || solid_prop || boss_receiver || chief_receiver) ? receiver : world+vec2(0.,height*.65);
		if (bones) shape=normalize(vec3(n.xy*1.35,.72));
		vec3 L=normalize(vec3(source-foot,39.-height));
		vec3 F=normalize(vec3(fire-foot,39.-height));
		float ambient=(stone || solid_prop) ? .16 : .46;
		beam*=mix(ambient,1.26,smoothstep(-.05,.95,dot(shape,L)));
		flame*=mix(ambient,1.26,smoothstep(-.05,.95,dot(shape,F)));
	}
	// The emitting disk still illuminates every non-hero receiver exactly
	// as before. On the knight, replace this one contribution only.
	if (hero) beam=0.;
	// When the sun sets, the same finite shadow-aware lamp takes over
	// from daylight. Moon fill remains independent of the carried item.
	beam*=1.-outdoor_daylight;
	beam*=brightness;
	flame*=brightness;
	vec3 firelight = vec3(1.42,.51,.127);
	float bounce = smoothstep(0.,.3,beam+flame);
	vec3 lantern = mix(vec3(1.22,.81,.45),vec3(.92,.83,.66),smoothstep(68.,220.,d));
	vec3 light = vec3(.026,.076,.085)*bounce+lantern*beam+firelight*flame;
	light += global_light*vec3(.82,.88,.86)*mix(.58,1.,max(n.z,0.));
	// Open-sky diffuse fill plus gentle directional warm sun. It reaches
	// all outdoor terrain, trees and actors equally far from the player.
	vec3 sun=normalize(outdoor_sun);
	float incidence=mix(.66,1.08,smoothstep(-.2,.95,dot(n,sun)));
	light += outdoor_daylight*vec3(.87,.92,.80)*incidence;
	if (bones) light += vec3(.0,.115,.087)*bounce*bone_opacity;
	light += (1.-outdoor_daylight)*sight*(1.-smoothstep(16.,104.,d))*(flash*vec3(.7,.57,.34)+parry*vec3(.47,.81,1.1));
	light += vec3(2.4,.36,.11)*eruption_time*3.*(1.-smoothstep(14.,72.,length(world-eruption)))*sight;
	// A zero-energy lamp cannot contribute any specular lobe. Avoid the
	// normalizations, Fresnel and exponentials for absent or fully blocked
	// sources. Active contributions retain the exact original incidence,
	// multiplication and addition order (including broad wet wall lobes).
	vec3 gloss = vec3(0.);
	if (beam!=0.) {
		vec2 incident=wall_face ? vec2(diagonal_wall(owner) ? dot(lamp_ray.xz,vec2(facing.y,-facing.x)) : (facing.x==0. ? lamp_ray.x : lamp_ray.z),lamp_ray.y)*.86 : (local_wall_cover ? lamp_ray.xz : -delta);
		gloss=shine(n,incident,mat.g,ior)*beam*vec3(1.08,.72,.39);
	}
	if (flame!=0.) {
		vec2 incident=wall_face ? wall_fire.xy*.86 : -coal;
		gloss+=shine(n,incident,mat.g,ior)*flame*firelight;
	}
	gloss *= mix(vec3(1.),vec3(1.,.72,.33),mat.b)*mat.r*specular_strength;
	if (bones) gloss*=bone_opacity;
	vec3 self_haze=vec3(0.);
	bool hero_self_lit=outdoor_daylight<1. && hero && hero_lamp_count>0 && !held_flame && !ember && sight>0. && brightness>0. && wick.z>0.;
	if (hero_self_lit) {
		vec3 self_diffuse;
		vec3 self_gloss;
		hero_self_light(world,n,mat,ior,pulse,sight,self_diffuse,self_gloss,self_haze);
		float self_weight=1.-outdoor_daylight;
		light+=self_diffuse*self_weight;
		gloss+=self_gloss*self_weight;
		self_haze*=self_weight;
	}
	if (blood>0.) {
		// Fine ripples reflect the two actual lamps, even on a matte rug.
		vec2 ripple=vec2(0.,-37.+115.*n.y);
		vec2 a=(delta+ripple)*vec2(.055,.016);
		vec2 b=(coal+ripple)*vec2(.055,.016);
		gloss+=blood*specular_strength*vec3(1.,.59,.38)*
			(beam*exp2(-dot(a,a))+flame*exp2(-dot(b,b)))*.57;
	}
	if (water>0.) {
		// Elongated reflection of the flame, broken into shallow ripples.
		float x=delta.x+9.*n.y;
		float y=delta.y-47.+81.*n.y;
		float streak=exp2(-x*x*.0036-y*y*.00026);
		gloss+=water*specular_strength*vec3(1.,.82,.52)*beam*
			(.045+streak*(.60+1.26*smoothstep(.76,.97,water)));
	}
	vec3 fixture_light=vec3(0.);
	int fixed_fixtures=outdoor_daylight>=1. ? 0 : fixture_count;
	int active_roof=!outdoor_scene && outdoor_daylight<=0. && roof_daylight>0. ? roof_count : 0;
	int static_sources=fixed_fixtures+active_roof;
	int source_total=static_sources+dynamic_fixture_count+throwable_fire_count;
	for (int i=0; i<source_total; i++) {
		bool mobile=i>=static_sources;
		bool daylight_source=!mobile && i>=fixed_fixtures;
		int source_index=clamp(i-fixed_fixtures,0,2);
		int fixture_index=clamp(i,0,7);
		bool thrown=i>=static_sources+dynamic_fixture_count;
		float throw_power=thrown ? throwable_fire_power[clamp(i-static_sources-dynamic_fixture_count,0,7)] : 1.;
		if (throw_power<=.00001) continue;
		vec4 moving=thrown ? throwable_fire_lights[clamp(i-static_sources-dynamic_fixture_count,0,7)] : dynamic_fixture_lights[clamp(i-static_sources,0,24)];
		int code=int(round(moving.w));
		int caster=mobile ? code%16-1 : -1;
		int kind=code/16;
		float moving_radius=kind==3 ? 360. : (kind==1 ? 142. : (kind==2 ? 175. : 200.));
		vec2 opening=roof_fissures[source_index].xy+roof_source_offset;
		vec4 lamp=mobile ? vec4(moving.xy-vec2(0.,moving.z),moving_radius,moving.z) : (daylight_source ? vec4(opening-vec2(0.,roof_light_height),roof_light_radius,roof_light_height) : fixtures[fixture_index]);
		vec3 ground=mobile ? vec3(moving.xy,-1.) : (daylight_source ? vec3(opening,-1.) : fixture_grounds[fixture_index]);
		vec2 offset=ground.xy-receiver;
		vec3 ray=vec3(offset.x,lamp.w-height,offset.y);
		// Attenuate from the wick's 3D position. Raising a sconce must
		// not translate the pool away from the floor underneath it.
		// Candle pools follow the visible wick, including raised clusters.
		float gap=lamp.z<100. && !wall_face && (ground.z<0. || ground.z>=15.) ? distance(world,lamp.xy) : length(ray);
		if (gap>=lamp.z) continue;
		float seen=soft_visibility(ground.xy,receiver,owner,int(ground.z),vec2(lamp.w,height));
		if(seen>0.) seen*=actor_visibility_from(ground.xy,receiver,actor_receiver,caster,vec2(lamp.w,height));
		if (wall_face) seen*=smoothstep(0.,14.,dot(offset,facing));
		float incidence=(wall_face || prop || fixture_flame || lamp.z<100.) ? 1. : mix(.27,1.,max(0.,dot(shape,normalize(vec3(offset,lamp.w-height)))));
		float strength=pow(1.-smoothstep(0.,lamp.z,gap),1.6)*seen*brightness*incidence;
		if (daylight_source) {
			// Same shadow-aware falloff, output and radius as the bonfire,
			// but steady (its mean intensity) and neutral white.
			strength*=.88*campfire_power*roof_daylight*roof_power_scale;
		} else {
			float fixture_clock=!mobile && i==campfire_fixture ? campfire_clock : clock;
			strength*=.88+.09*sin(fixture_clock*7.+lamp.x)+.04*sin(fixture_clock*15.+lamp.y);
			if ((!mobile && i==campfire_fixture) || (mobile && kind==3)) strength*=campfire_power;
			// Artificial carried lamps fade with sunlight. Actual burn
			// effects remain self-luminous, even during daytime.
			if (outdoor_scene && (!mobile || (kind>0 && kind<3))) strength*=1.-outdoor_daylight;
		}
		if (thrown) strength*=throw_power;
		bool boss_brazier=!mobile && !daylight_source && (boss_brazier_mask & (1<<fixture_index))!=0;
		if (boss_brazier) strength*=boss_brazier_power;
		if (!mobile && !daylight_source && fixture_extra_power[fixture_index]>0.) strength*=1.+fixture_extra_power[fixture_index];
		// Tripled output keeps the ordinary brazier material's warm
		// chromaticity; its longer reach is not a redder flame.
		float tint_radius=boss_brazier ? 200. : lamp.z;
		vec3 tint=daylight_source ? vec3(1.) : mix(vec3(1.34,.73,.32),firelight,clamp((tint_radius-82.)/170.,0.,1.));
		fixture_light+=strength*tint;
		light+=strength*tint;
		if (strength!=0.) gloss+=shine(n,wall_face ? vec2(diagonal_wall(owner) ? dot(ray.xz,vec2(facing.y,-facing.x)) : (facing.x==0. ? ray.x : ray.z),ray.y) : offset,mat.g,ior)*strength*tint*mat.r*specular_strength;
	}
	// Additional full-strength torches share the player falloff, wick
	// rhythm, occlusion and material response without any fixture sprite.
	float extra_exposure=0.;
	for (int i=0;outdoor_daylight<1. && i<extra_count;i++) {
		// The appended second carried world lamp is already represented by
		// its own equipped hero wick. Placed lights remain ordinary sources.
		if (hero && i==hero_carried_extra) continue;
		vec2 center=extra_lamps[i];
		vec3 ray=vec3(center.x-receiver.x,39.-height,center.y-receiver.y);
		float gap=length(ray);
		float reach=length(vec2(267.*(1.+(wick.z-1.)*.68),39.));
		if (gap>reach*1.23) continue;
		float fall=light_falloff(gap,reach);
		float seen=perspective ? area_visibility(center,receiver,owner,height)
			: soft_visibility(center,receiver,owner,-1,vec2(39.,height));
		if(seen>0.) seen*=actor_visibility(center,receiver,actor_receiver,vec2(39.,height));
		float power=brightness*wick.z*seen*(.65*fall*fall+.67*fall)*(1.-outdoor_daylight);
		if (wall_face) {
			float front=dot(center-receiver,facing);
			power*=smoothstep(0.,3.,front)*1.24/(1.+.004*max(0.,front));
		} else if (actor || hero || equine || stone || bones || solid_prop) {
			power*=mix((stone || solid_prop)?.16:.46,1.26,smoothstep(-.05,.95,dot(shape,normalize(ray.xzy))));
		}
		vec3 tint=mix(vec3(1.22,.81,.45),vec3(.92,.83,.66),smoothstep(68.,220.,gap));
		extra_exposure=max(extra_exposure,power);
		light+=power*tint+vec3(.026,.076,.085)*smoothstep(0.,.3,power);
		vec2 incident=wall_face ? vec2(diagonal_wall(owner) ? dot(ray.xz,vec2(facing.y,-facing.x)) : (facing.x==0. ? ray.x : ray.z),ray.y)*.86 : ray.xz;
		if (power!=0.) gloss+=shine(n,incident,mat.g,ior)*power*vec3(1.08,.72,.39)*mat.r*specular_strength;
	}
	if (cutaway>0.) gloss*=smoothstep(0.,.1,sight);

	// The raised crest catches the available lamp/sky light, while its
	// trailing depression darkens. No self-emissive ripple in darkness.
	if (wet_ring>0.) {
		vec3 wet_tint=blood>0. ? vec3(.64,.42,.34) : vec3(.76,.94,.96);
		gloss+=wet_ring*light*wet_tint*(blood>0. ? .21 : .32);
	}
	vec3 dye = paper/max(.07,value);
	vec3 ink = floor(value*7.+.4)/7.*clamp(dye,vec3(.18),vec3(2.1));
	// Preserve the already-authored World Map grass/road tile pigment
	// outdoors. Dungeon slabs and all projected actors retain their
	// established Vermis reduction untouched.
	bool outdoor_ground=(outdoor_scene || outdoor_daylight>0.) && !hero && !equine && !actor && !solid_prop && !stone && !prop && !fixture_flame && !burn_flame;
	if (outdoor_ground) ink=mix(ink,paper,.78);
	ink*=1.+min(0.,wet_ring)*.25;
	// Avoid a second abrupt quantization of averaged mortar at the base.
	if (projected) ink=mix(ink,paper,smoothstep(2.,6.,length(stride)));
	// Keep the low-value native garment/weapon pigments legible in the
	// reflected fill, without washing out their authored dark outlines.
	if (hero_self_lit) ink=mix(ink,paper,.55*(1.-smoothstep(.08,.25,value)));
	// The cut has no wall response. A fading surface shows ground light
	// only where the underlying geometry has a clear path to the lamp.
	vec3 c = ceiling ? vec3(0.) : ink*light*recess + gloss + self_haze + flame*vec3(.12,.03,.004);
	if (ceiling) c=ink*light*cutaway;
	if (prop || fixture_flame) {
		// A mount can ignore its support to receive light, but the
		// viewer still cannot see through the wall that supports it.
		float viewer=(outdoor_scene || outdoor_daylight>0.) ? 1. : soft_visibility(player,receiver,-1,owner,vec2(39.,height));
		// A distant obstruction can shadow the carried lantern without
		// extinguishing a visible flame or the light on its stand.
		vec3 self_lit=(max(paper,vec3(.09))+.06)*fixture_light;
		if (fixture_flame) self_lit+=paper*.85;
		// Sprite coverage already accounts for opaque foreground walls.
		// Keep burning wax and flame luminous through changes in viewer distance.
		if (lit_candle) self_lit=max(self_lit,paper*vec3(1.25,.78,.39)*brightness);
		c=max(c*max(viewer,global_light),self_lit);
	}
	if (ember) c=max(c,vec3(2.4,1.44,.46)*wick.z*pulse);
	// The actual held or projected torch/lantern flame is self-luminous
	// pigment, not a surface lit by its own remote emitter. Its brightness
	// never rises/falls with the scene's power, flicker or occlusion.
	// Cool tongues/embers keep their individual colors. Metal stays lit normally.
	if (held_flame || mounted_flame || (burn_flame && !flask_flame) || bandit_flame) c=paper*1.65;
	if (flask_flame) c=mix(c,paper*1.65,flask_fade);
	if (demon_eye) c=max(c,paper*vec3(.90,.65,.65));
	// Tiny eyeshine is reflected pigment, not an actual light source.
	// Fade out on real illumination without modifying the authored atlas.
	if (wary_eye) c=max(c,vec3(.075,.35,.095)*(1.-smoothstep(.025,.075,max(light.r,max(light.g,light.b)))));
	if (cap) c*=1.-smoothstep(LINTEL,WALL_TOP,height);
	if (perspective && wall_face) {
		// Keep the foot legible, taper the high courses into darkness.
		c*=1.-smoothstep(82.,WALL_TOP,height);
		float rim=1.-smoothstep(.5,2.5,dot(receiver-world,facing));
		c+=vec3(.16,.105,.055)*rim*beam;
	} else if (local_wall_cover && stone && owner>=0 && owner<15) {
		// Darken the solid base before adding the edge highlight. A lamp
		// on the far side must not turn the barrier into lit paving.
		if (world.y>=walls[owner].y) c*=face_exposure[owner];
		if (length(world-source)<radius*1.23+wall_height) {
			float rim=barrier_light(world,source);
			c=max(c,vec3(1.,.72,.41)*rim*wick_power*brightness);
		}
	}
	// The visible ray segment already accounts for foreground material
	// elevation. Blend the dust after shading the underlying wall/actor.
	if (roof_scatter>0.) c+=vec3(roof_scatter_strength)*roof_scatter*roof_daylight*brightness*(boss_receiver?.22:1.);
	c = max(vec3(0.),c*1.24-mix(.028,.008,hero_self_lit ? clamp(brightness*wick.z*sight,0.,1.) : 0.));
	c /= 1.+.38*c;
	// Blend the sweep over the already lit surface. A fading white
	// trace must never remove an existing specular highlight.
	vec2 local=world-trail_rect.xy;
	if (!cap && !lintel && trail_alpha>0. && !bones && all(greaterThanEqual(local,vec2(0.)))
			&& all(lessThan(local,trail_rect.zw))) {
		// Southern sword sweeps can pass over only the final visible
		// shield face. Keep the torso, weapon, arm and emissive materials
		// protected by the same hero occlusion rule as all other swings.
		ivec2 cell=ivec2(floor(local*.5));
		vec4 stroke=texelFetch(trail_sheet,cell,0);
		bool foreground_shield=hero && trail_shield_front && !held_flame && !ember
			&& texelFetch(trail_shield_mask,cell,0).r>.5;
		// Transparent padding occupies nearly all of the native trail page.
		// Its blend factor is exactly zero; never cast fifteen wall rays for it.
		if (stroke.a>.13 && ((!hero && !equine) || foreground_shield)) {
			bool blocked=false;
			vec2 ray=world+vec2(0.,24.)-player;
			vec2 inv=1./mix(ray,vec2(.0001),lessThan(abs(ray),vec2(.0001)));
			for (int i=0;i<15;i++) {
				if (player.y<walls[i].w && (i==owner || wall_crosses(i,player,inv))) blocked=true;
			}
			// The hero material means this shield pixel already survived
			// actual foreground architecture. Its local ribbon is not a
			// separate environmental ray crossing that architecture.
			if (!blocked || foreground_shield) {
				vec3 edge_color=stroke.rgb*vec3(1.42,1.31,1.12);
				c=mix(c,max(c,edge_color),trail_alpha*smoothstep(.13,.83,stroke.a));
			}
		}
	}
	float edge = smoothstep(.25,.68,length((uv-.5)*vec2(.96,1.1)/span));
	c *= 1.-edge*(outdoor_scene ? mix(.24,.16,outdoor_daylight) : mix(.8,.16,outdoor_daylight));
	c += vec3(.43,.025,.008)*injury*(edge+.12);
	vec2 q = floor(world*.5);
	float threshold = (bayer(q)*4.+bayer(floor(q*.5))+.5)/16.;
	float lum = dot(c,LUMA);
	threshold=clamp(.5+(threshold-.5)*dithering,0.,.999);
	float band = floor(sqrt(lum)*9.+threshold)/9.;
	vec3 out_ink = c/max(lum,.012)*band*band;
	if (outdoor_ground) out_ink=mix(out_ink,c,.55);
	// Keep the full dither in open light and darkness. Within a moving
	// penumbra, ease across band boundaries instead of popping a whole row.
	if (perspective && sight>0. && sight<1.) {
		float transition=smoothstep(0.,.16,min(sight,1.-sight));
		out_ink=mix(out_ink,c,.72*transition);
	}
	// Same photographic filter as the map, after the material's native
	// reduction. Do not quantize the dim blue wash a second time: that
	// crushes low-contrast roots into checkerboards. Local lamps reveal
	// their warm illumination through the shared ambient grade.
	if (outdoor_scene && !(held_flame || mounted_flame || burn_flame || bandit_flame || ember || fixture_flame)) {
		float local_energy=max(max(beam,flame),max(max(length(fixture_light),length(self_haze)),extra_exposure));
		if (hero_self_lit) local_energy=max(local_energy,.68*(1.-outdoor_daylight));
		float reveal=max(smoothstep(.04,.77,local_energy),clamp(injury,0.,1.));
		out_ink=mix(out_ink,outdoor_grade.rgb,outdoor_grade.a*(1.-reveal));
	}
	return ((highlight_enemies && actor) || route) ? vec3(1.,.026,.018) : max(vec3(0.),mix(vec3(dot(out_ink,LUMA)),out_ink,saturation));
}

void fragment() {
	vec2 RES = 1./TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV*RES);
	vec2 uv = (px+.5)/RES;
	vec2 world = camera+px*2.+1.;
	// Far zoom shows more black pixels. Skip their relief, visibility
	// samples and specular work without discarding the injury overlay.
	vec2 lamp_gap=world-player+vec2(0.,24.);
	vec2 bone_gap=world-regent;
	bool near_bones=abs(bone_gap.x)<350. && bone_gap.y> -565. && bone_gap.y<138.;
	// Flat arena lights only keep a fragment out of the expensive dark-pixel
	// path when their finite falloff can reach it. A 512-unit conservative
	// bound includes the largest flickered hand-light range plus projected
	// wall/material receiver offsets. Expedition wall projection can fold a
	// distant screen pixel back toward the virtual eye, so retain its original
	// all-fragment treatment there.
	bool near_fixture=false;
	bool near_roof=false;
	// The conservative dark-pixel path is used only by the flat
	// renderer. Perspective receivers may fold toward the virtual eye.
	if (!perspective) {
		near_fixture=extra_count>0 && (outdoor_scene || outdoor_daylight>0.);
		if (extra_count>0 && !near_fixture) {
			for (int i=0;i<extra_count && !near_fixture;i++) {
				near_fixture=distance(world,extra_lamps[i])<512.;
			}
		}
		for (int i=0; i<fixture_count && !near_fixture; i++) {
			near_fixture=distance(world,fixtures[i].xy)<fixtures[i].z+64.;
		}
		for (int i=0;i<dynamic_fixture_count && !near_fixture;i++) {
			vec4 source=dynamic_fixture_lights[i];
			near_fixture=distance(world,source.xy-vec2(0.,source.z))<264.;
		}
		for(int i=0;i<throwable_fire_count && !near_fixture;i++) {
			if (throwable_fire_power[i]<=.00001) continue;
			vec4 source=throwable_fire_lights[i];
			near_fixture=distance(world,source.xy-vec2(0.,source.z))<424.;
		}
		// Roof openings remain visible at far zoom even outside the carried light.
		if (roof_daylight>0.) { for (int i=0;i<3 && i<roof_count && !near_roof;i++) {
			vec4 aperture=roof_fissures[i];
			vec2 gap=world-aperture.xy;
			near_roof=length(gap)<roof_light_radius+64. || gap.y<0.;
		} }
	}
	// Only the zoom crop and its filter border are displayed. The
	// perspective branch now skips all flat-renderer light-list work.
	if ((perspective && any(greaterThan(abs(uv-.5),vec2(span*.5)+3./RES))) ||
			(!perspective && global_light<=0. && !highlight_enemies && !show_exit_path && !near_fixture && !near_bones && !near_roof && dot(lamp_gap,lamp_gap)>420.*420. && distance(world,fire)>180.
			&& injury<=0. && eruption_time<=0. && !(aetherial_visible && aetherial_contour(surface_at(uv).b)))) {
		COLOR=vec4(0.,0.,0.,1.);
	} else {
		vec2 h=vec2(TEXTURE_PIXEL_SIZE.x,0.), v=vec2(0.,TEXTURE_PIXEL_SIZE.y);
		vec3 tag=surface_at(uv);
		int span_id=int(round(tag.g*32.))-1-FIRST_LINTEL;
		float cover_opacity=1.;
		if (perspective && span_id>=0 && span_id<5 && (tag.b>.93 || abs(tag.b-.18)<.004)) {
			cover_opacity=passage_opacity[span_id];
		}
		// Tree ownership is encoded exactly as solid props. The full
		// tree silhouette and the under-view are lit independently first.
		if (outdoor_scene || outdoor_daylight>0.) {
			int tree_tag=int(round(tag.b*255.))-20;
			int tree_index=tree_tag+24*int(floor(round(tag.g*255.)/128.));
			if (tree_tag>=0 && tree_tag<24 && tree_index>=28 && tree_index<solid_prop_count && tree_index<48) {
				cover_opacity=tree_opacity[tree_index];
			}
		}
		// One physical shading call site, one or two independently sampled
		// layers. Compatibility drivers otherwise inline every finite ray,
		// actor mesh and BRDF twice even for opaque pixels. A pixel with no
		// fading foreground still executes exactly one shade iteration.
		int layers=cover_opacity<.999 ? 2 : 1;
		vec3 result=vec3(0.);
		for (int layer=0;layer<layers;layer++) {
			vec3 paper, dx, dy, mat;
			vec3 left=vec3(0.), right=vec3(0.), up=vec3(0.), down=vec3(0.);
			if (layer==0) {
				paper=texture(TEXTURE,uv).rgb;
				dx=texture(TEXTURE,uv-h).rgb-texture(TEXTURE,uv+h).rgb;
				dy=texture(TEXTURE,uv-v).rgb-texture(TEXTURE,uv+v).rgb;
				mat=tag;
				// Only stone uses its four material neighbours; keep the
				// same source texture, coordinates and exact sample order.
				if (mat.b>.93) {
					left=texture(material_map,uv-h).rgb;
					right=texture(material_map,uv+h).rgb;
					up=texture(material_map,uv-v).rgb;
					down=texture(material_map,uv+v).rgb;
				}
			} else {
				paper=texture(under_color,uv).rgb;
				dx=texture(under_color,uv-h).rgb-texture(under_color,uv+h).rgb;
				dy=texture(under_color,uv-v).rgb-texture(under_color,uv+v).rgb;
				mat=texture(under_material,uv).rgb;
				if (mat.b>.93) {
					left=texture(under_material,uv-h).rgb;
					right=texture(under_material,uv+h).rgb;
					up=texture(under_material,uv-v).rgb;
					down=texture(under_material,uv+v).rgb;
				}
			}
			vec3 lit=shade(paper,dx,dy,mat,left,right,up,down,uv,world,lamp_gap);
			result=layer==0 ? lit : mix(lit,result,cover_opacity);
		}
		COLOR=vec4(result,1.);
	}
}
