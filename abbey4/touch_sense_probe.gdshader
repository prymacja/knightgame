shader_type canvas_item;
render_mode unshaded;

// One pixel, rendered only without a carried wick. Evaluate the same
// physical sources and finite visibility helper as the production light
// shader. Post-light colors, slash trails, sparks and damage flashes are
// deliberately not inputs to this environmental exposure measurement.
#include "res://lantern_visibility.gdshaderinc"
uniform int contact_count=0;
uniform vec3 contact_samples[52];
uniform float global_light=0.;
uniform float campfire_power=1.65;
uniform int campfire_fixture=-1;
uniform int fixture_count=0;
uniform int boss_brazier_mask=0;
uniform float boss_brazier_power=3.;
uniform vec4 fixtures[8];
uniform float fixture_extra_power[8];
uniform vec3 fixture_grounds[8];
uniform int roof_count=0;
uniform vec4 roof_fissures[3];
uniform float roof_daylight=0.;
uniform float roof_light_radius=360.;
uniform float roof_light_height=30.;
uniform vec2 roof_source_offset=vec2(0.);
uniform float roof_power_scale=1.;
uniform int dynamic_fixture_count=0;
uniform vec4 dynamic_fixture_lights[25];
uniform int throwable_fire_count=0;
uniform vec4 throwable_fire_lights[8];
uniform float throwable_fire_power[8];
uniform int extra_count=0;
uniform vec2 extra_lamps[9];

float exposure_at(vec2 player,float height) {
	float energy=0.;
	int active_roof=roof_daylight>0. ? roof_count : 0;
	int static_sources=fixture_count+active_roof;
	int total=static_sources+dynamic_fixture_count+throwable_fire_count;
	vec2 surface=player-vec2(0.,height);
	for (int i=0;i<total+extra_count;i++) {
		bool extra=i>=total;
		bool mobile=i>=static_sources;
		bool daylight_source=!mobile && i>=fixture_count;
		int source_index=clamp(i-fixture_count,0,2);
		int fixture_index=clamp(i,0,7);
		bool thrown=i>=static_sources+dynamic_fixture_count;
		int throw_index=clamp(i-static_sources-dynamic_fixture_count,0,7);
		vec4 moving=thrown ? throwable_fire_lights[throw_index] : dynamic_fixture_lights[clamp(i-static_sources,0,24)];
		int code=int(round(moving.w));
		int caster=mobile ? code%16-1 : -1;
		int kind=code/16;
		float radius=kind==3 ? 360. : (kind==1 ? 142. : (kind==2 ? 175. : 200.));
		vec2 opening=roof_fissures[source_index].xy+roof_source_offset;
		vec4 lamp=mobile ? vec4(moving.xy-vec2(0.,moving.z),radius,moving.z) : (daylight_source ? vec4(opening-vec2(0.,roof_light_height),roof_light_radius,roof_light_height) : fixtures[fixture_index]);
		vec3 ground=mobile ? vec3(moving.xy,-1.) : (daylight_source ? vec3(opening,-1.) : fixture_grounds[fixture_index]);
		float gap;
		float reach=0.;
		if (extra) {
			vec2 center=extra_lamps[i-total];
			gap=length(vec3(center-player,39.-height));
			reach=length(vec2(267.*(1.+(wick.z-1.)*.68),39.));
			if (gap>reach*1.23) continue;
			ground=vec3(center,-1.);
			lamp.w=39.;
			caster=-1;
		} else {
			vec2 offset=ground.xy-player;
			vec3 ray=vec3(offset.x,lamp.w-height,offset.y);
			gap=lamp.z<100. && (ground.z<0. || ground.z>=15.) ? distance(surface,lamp.xy) : length(ray);
			if (gap>=lamp.z) continue;
		}
		// One visibility call site, one direct fixture ray or the exact
		// eight rim samples of an extra area emitter, in original order.
		vec2 offset=extra ? vec2(5.88471,1.17054) : vec2(0.);
		float seen=0.;
		for (int k=0;k<(extra?8:1);k++) {
			seen+=soft_visibility(ground.xy+offset,player,-1,int(ground.z),vec2(lamp.w,height));
			offset=vec2(offset.x-offset.y,offset.x+offset.y)*.70710678;
		}
		if (extra) seen*=.125;
		if (seen<=0.) continue;
		seen*=actor_visibility_from(ground.xy,player,-1,caster,vec2(lamp.w,height));
		if (extra) {
			float fall=light_falloff(gap,reach);
			energy+=brightness*wick.z*seen*(.65*fall*fall+.67*fall);
			continue;
		}
		float strength=pow(1.-smoothstep(0.,lamp.z,gap),1.6)*seen*brightness;
		if (daylight_source) {
			strength*=.88*campfire_power*roof_daylight*roof_power_scale;
		} else {
			// Mean wick output avoids a binary mode switch oscillating
			// with ordinary flame flicker. Actual displayed lighting is unchanged.
			strength*=.88;
			if ((!mobile && i==campfire_fixture) || (mobile && kind==3)) strength*=campfire_power;
			if (thrown) strength*=throwable_fire_power[throw_index];
			if (!mobile && (boss_brazier_mask & (1<<fixture_index))!=0) strength*=boss_brazier_power;
			if (!mobile && fixture_extra_power[fixture_index]>0.) strength*=1.+fixture_extra_power[fixture_index];
		}
		energy+=strength;
	}
	return energy;
}

void fragment() {
	// One native-pixel-scale threshold avoids triggering on an
	// unrenderably faint sliver; use nominal, not flickering output.
	// All source/receiver occlusion still uses the real light model.
	float overlapped=global_light>0.001 ? 1. : 0.;
	for(int i=0;i<contact_count;i++) {
		vec3 sample_point=contact_samples[i];
		if(exposure_at(sample_point.xy,sample_point.z)>=.005) {
			overlapped=1.;
			break;
		}
	}
	COLOR=vec4(overlapped,0.,0.,1.);
}
