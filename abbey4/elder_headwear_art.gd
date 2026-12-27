extends RefCounted

## Native headwear fitted to the Elder's forward stoop and its actual
## moving head/shoulder anchors. Reuse shared adult material plates
## without transforming, scaling or modifying the Elder's body or cane.
const Garments=preload("res://garment_art.gd")
const Crown=preload("res://female_headwear_art.gd")
const Bascinet=preload("res://bascinet_art.gd")
const DecorativeHat=preload("res://decorative_hat_art.gd")
const Wicker=preload("res://beekeeper_art.gd")
const Rig=preload("res://wardrobe.gd")
const FineArmor=preload("res://fine_armor_art.gd")
const BASES:=["","hood_up","hood_down","cap"]
const OUTER:=["","helmet","nasal","reinforced_helm","mitre","beekeeper_hat"]+Bascinet.IDS+DecorativeHat.IDS
const CROWNS:=["","hennin","embroidered_cap"]
const MAIL_MATERIAL:=Color(.29,.83,.04,1.)
const DARK_METAL:=Color(.025,.39,.04,1.)
const METAL_RAMP:="nstmplh"
const LINEN=[Color("817766"),Color("a69a85"),Color("c4b8a0"),Color("ded1b9")]

static func covers_hair(look:Dictionary)->bool:
	return str(look.get("hood","")) in ["hood_up","cap"] or str(look.get("coif_layer",""))!="" or str(look.get("head","")) not in [""]+DecorativeHat.IDS or str(look.get("headwear",""))!="" or bool(look.get("veil",false))

static func covers_face(look:Dictionary)->bool:
	return str(look.get("head","")) in ["helmet","reinforced_helm","beekeeper_hat"]+Bascinet.IDS

# Same precedence as the adult's separate Head base/coif/outer stack.
# Female crowns are single-piece headwear with their integrated linens.
static func apply_choice(look:Dictionary,key:String,value:Variant)->void:
	look[key]=value
	if key=="headwear" and value!="":
		look.head=""
		look.hood=""
		look.coif_layer=""
		look.veil=false
	elif key=="head" and value!="":
		look.headwear=""
		look.veil=false
		if value in ["mitre","golden_crown"]:
			look.hood=""
			look.coif_layer=""
		elif value=="beekeeper_hat":
			look.coif_layer=""
			if look.hood=="cap":look.hood=""
	elif key=="coif_layer" and value!="":
		look.headwear=""
		look.veil=false
		if look.head in ["mitre","beekeeper_hat","golden_crown"]:look.head=""
	elif key=="hood" and value!="":
		look.headwear=""
		if look.head in ["mitre","golden_crown"]:look.head=""
		if value=="cap":
			look.veil=false
			if look.head=="beekeeper_hat":look.head=""
	elif key=="veil" and bool(value):
		look.head=""
		look.coif_layer=""
		look.headwear=""
		if look.hood=="cap":look.hood=""

static func paint(rig:RefCounted,n:Vector2,shoulder:Vector2,fore:Vector2)->void:
	var look:Dictionary=rig.look
	if bool(look.get("cynocephalus",false)):return
	var base:=str(look.get("hood","")) if look.get("head","")!="golden_crown" else ""
	var outer:=str(look.get("head",""))
	var crown:=str(look.get("headwear","")) if outer!="golden_crown" else ""
	var coif:=str(look.get("coif_layer",""))=="coif" and outer!="golden_crown"
	var veiled:=bool(look.get("veil",false))
	var cape:=base in ["hood_up","hood_down"]
	var raised:=base=="hood_up" and not coif and outer in ["","beekeeper_hat"] and crown.is_empty()
	var hood_dye:Color=look.get("hood_color",Color("625040"))
	if cape:cowl_cape(rig,n,shoulder,fore,hood_dye,base=="hood_down")
	if not crown.is_empty():
		Crown.paint(rig,crown,n,shoulder,fore,look.get("headwear_color",Color("793b46")))
		return
	if coif:paint_coif(rig,n,fore)
	if outer in Bascinet.IDS:
		Bascinet.paint(rig.pixels,rig.relief,rig.ANCHOR,n,fore,outer,str(look.get("crest","")),false,false,Bascinet.selected_finish(look))
	elif outer in ["helmet","reinforced_helm"]:
		var rows:Array=Rig.BACK if fore.y<-.4 else Rig.PROFILE if absf(fore.x)>.95 else Rig.QUARTER if absf(fore.x)>.35 else Rig.HELM
		metal_stamp(rig,n,rows,fore)
		if outer==FineArmor.HELMET:FineArmor.paint_stamp(rig.pixels,rig.relief,rig.ANCHOR,n,rows,1 if fore.x>=0 else -1,1.,"helmet",fore,false,false)
	elif outer=="nasal":
		metal_stamp(rig,n+Vector2.UP*3,Rig.NASAL,fore)
		if fore.y>=-.4:
			var bar:=n+Vector2(roundf(fore.x*3.),0)
			for y in range(-1,3):rig.dot(bar+Vector2(0,y),Color(Rig.PALETTE["p" if y==0 else "m"]),MAIL_MATERIAL)
	elif outer=="mitre":
		Garments.headcover(rig.pixels,rig.relief,rig.ANCHOR,{"neck":n,"fore":fore,"shoulder":shoulder},"mitre")
	elif outer in DecorativeHat.IDS:
		DecorativeHat.paint(rig.pixels,rig.relief,rig.ANCHOR,n,fore,outer,look.get("decorative_hat_color",DecorativeHat.DEFAULT_DYE))
	elif base=="cap" and not coif and outer!="beekeeper_hat":
		leather_cap(rig,n,fore)
	if raised:hood_shell(rig,n,fore,hood_dye,not veiled,outer=="beekeeper_hat")
	if outer=="beekeeper_hat":Wicker.paint(rig.pixels,rig.relief,rig.ANCHOR,n,fore,raised,true)
	if veiled and outer.is_empty() and not coif:veil(rig,n,shoulder,fore,look.get("veil_color",Color("393735")))

static func metal_stamp(rig:RefCounted,center:Vector2,rows:Array,fore:Vector2)->void:
	var flip:=1 if fore.x>=0. else -1
	var height:=rows.size()
	for y in height:
		var row:String=rows[y]
		var width:=row.length()
		for x in width:
			var code:=row[x]
			if code==".":continue
			var p:=center+Vector2((x-width/2)*flip,y-height/2)
			var rank:=METAL_RAMP.find(code)
			var material:=MAIL_MATERIAL if "stmplh".contains(code) else DARK_METAL
			# Preserve the visor and mail dark gaps, but keep the light
			# fixed upper-left even when the anatomical plate mirrors.
			if rank>=1 and flip<0:code=METAL_RAMP[clampi(rank+roundi((float(x)/maxi(1,width-1)-.5)*2.),1,METAL_RAMP.length()-1)]
			rig.dot(p,Color(Rig.PALETTE[code]),material)

static func paint_coif(rig:RefCounted,n:Vector2,fore:Vector2)->void:
	metal_stamp(rig,n,Rig.MAIL_BACK if fore.y<-.4 else Rig.MAIL_OPEN,fore)
	if absf(fore.x)>.95:
		metal_stamp(rig,n+Vector2(-2.*signf(fore.x),1.),["tmt","sts","tst","sns","nsn"],fore)

static func leather_cap(rig:RefCounted,n:Vector2,fore:Vector2)->void:
	var rows:Array=Rig.CAP
	var flip:=1 if fore.x>=0. else -1
	for y in rows.size():
		var row:String=rows[y]
		for x in row.length():
			if row[x]==".":continue
			var sx:=(x-3)*flip
			var level:=clampi(int(row[x])+int(sx<0)-int(sx>1),0,4)
			rig.dot(n+Vector2(sx,y-4),Garments.hood_shade(Color("855338"),level,false),rig.LEATHER)

static func cowl_cape(rig:RefCounted,n:Vector2,shoulder:Vector2,fore:Vector2,dye:Color,folded:bool)->void:
	var start:=roundi(n.y)+3
	var finish:=roundi(shoulder.y)+3
	finish=maxi(start+3,finish)
	for y in range(start,finish+1):
		var t:=float(y-start)/float(finish-start)
		var cx:=roundi(lerpf(n.x,shoulder.x,t))
		var w:=2+roundi(sin(t*PI*.85)*2.)
		for x in range(-w,w+1):
			var tone:=2+int(x<0)-int(abs(x)==w)
			if folded and t<.6 and abs(x)<=1: tone=3 if fore.y<-.4 else 1
			if y==finish:tone=1
			rig.dot(Vector2(cx+x,y),Garments.hood_shade(dye,tone),rig.CLOTH_MAT)

static func hood_shell(rig:RefCounted,n:Vector2,fore:Vector2,dye:Color,point:bool,closed:=false)->void:
	var rear:=fore.y<-.4
	var center:=roundi(fore.x*1.35)
	for y in range(-5,5):
		var w:=2 if y==-5 else 3 if y==-4 or (absf(fore.x)>.95 and y<-2) else 4
		var extension:=Garments.hood_point_extension(fore,y,true) if point else 0
		for x in range(-w-(extension if fore.x>0. else 0),w+(extension if fore.x<0. else 0)+1):
			var aperture:=2 if y>=-2 and y<=2 else 1
			if not closed and not rear and y>=-3 and y<=3 and abs(x-center)<=aperture:continue
			var tone:=2+int(x<0)-int(abs(x)==w)
			tone=Garments.hood_point_tone(fore,x,y,w,tone)
			rig.dot(n+Vector2(x,y),Garments.hood_shade(dye,tone),rig.CLOTH_MAT)

static func veil(rig:RefCounted,n:Vector2,shoulder:Vector2,fore:Vector2,dye:Color)->void:
	var head:=n.round()
	var rear:=fore.y<-.4
	var center:=roundi(fore.x*1.6)
	var finish:=maxi(6,roundi(shoulder.y-head.y)+4)
	for y in range(-6,finish+1):
		var t:=clampf(float(y-3)/maxi(1,finish-3),0.,1.)
		var cx:=roundi(lerpf(head.x,shoulder.x,t))
		var w:=2+int(y>=-5)+int(y>=-4)
		if y>=4:w=4-int(y==finish)
		var aperture:=2 if y in [-2,-1,0,1,2] else 1 if y<=3 else 3
		for x in range(-w,w+1):
			if not rear and y>=-3 and abs(x-center)<=aperture:continue
			var tone:=2+int(x<0)-int(abs(x)==w)
			var lining:bool=not rear and y>=-4 and abs(x-center)==aperture+1
			rig.dot(Vector2(cx+x,head.y+y),LINEN[clampi(tone,0,3)] if lining else Garments.hood_shade(dye,tone,false),rig.VEIL_LINING_MAT if lining else rig.CLOTH_MAT)
