extends RefCounted
# Form = (cos heading, sin heading, half-length, half-thickness).
# The wall's registered Rect2 is its conservative world AABB, never its
# physical footprint. All new operations use this common local rectangle.
static func aabb(center:Vector2,form:Vector4)->Rect2:
	var axes:=Vector2(absf(form.x),absf(form.y))
	var half:=axes*form.z+Vector2(axes.y,axes.x)*form.w
	return Rect2(center-half,half*2.)

static func local(point:Vector2,box:Rect2,form:Vector4)->Vector2:
	var q:=point-box.get_center()
	return Vector2(q.dot(Vector2(form.x,form.y)),q.dot(Vector2(-form.y,form.x)))

static func world(point:Vector2,box:Rect2,form:Vector4)->Vector2:
	return box.get_center()+point.x*Vector2(form.x,form.y)+point.y*Vector2(-form.y,form.x)

static func local_box(form:Vector4)->Rect2:
	return Rect2(Vector2(-form.z,-form.w),Vector2(form.z,form.w)*2.)

static func distance(point:Vector2,box:Rect2,form:Vector4)->float:
	var q:=local(point,box,form)
	var rect:=local_box(form)
	return q.distance_to(q.clamp(rect.position,rect.end))

static func segment_fraction(a:Vector2,b:Vector2,box:Rect2,form:Vector4,margin:=0.)->float:
	var source:=local(a,box,form)
	var axis:=local(b,box,form)-source
	axis.x=axis.x if absf(axis.x)>.0001 else .0001
	axis.y=axis.y if absf(axis.y)>.0001 else .0001
	var rect:=local_box(form).grow(margin)
	var t0:Vector2=(rect.position-source)/axis
	var t1:Vector2=(rect.end-source)/axis
	var lo:=t0.min(t1)
	var hi:=t0.max(t1)
	var entry:=maxf(0.,maxf(lo.x,lo.y))
	return entry if entry<=minf(1.,minf(hi.x,hi.y)) else INF
