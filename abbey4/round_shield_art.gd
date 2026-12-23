extends RefCounted

# A separate 32-by-32 inventory drawing, not a rescaled character sprite.
# Hard-alpha iron, oak and raised boss pixels share the existing engraved
# material ramps but have richer grain than the 15-row body counterpart.
static func icon_image()->Image:
	var image:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var wood:PackedColorArray=[Color("362319"),Color("51331e"),Color("765236"),Color("9b7347"),Color("c69b64")]
	var iron:PackedColorArray=[Color("192020"),Color("35413d"),Color("62716a"),Color("a7aea0"),Color("d9d4b8")]
	for y in range(2,30):
		for x in range(2,30):
			var at:=Vector2(x-15.5,y-15.5)
			var r:=at.length()
			if r>13.7: continue
			var light:=at.dot(Vector2(-.65,-.75))
			var hash_value:=posmod(x*73+y*37+x*y*11,97)
			var ink:Color
			if r>12.95:
				ink=iron[1] if light>3 else iron[0]
			elif r>=11.4:
				ink=iron[3] if light>4.5 else (iron[2] if light>-.5 else iron[1])
				if hash_value<15: ink=ink.darkened(.24)
				if hash_value>90 and light>0.: ink=iron[4]
			else:
				var seam:=posmod(x+1+(1 if y>21 else 0),6)
				var board:=clampi((x-3)/6,0,4)
				var level:=clampi(2+([1,0,1,-1,0][board])+(1 if light>6 else (-1 if light< -4 else 0)),1,4)
				ink=wood[level]
				if seam==0: ink=wood[0]
				elif seam==1 and light>0.: ink=wood[mini(4,level+1)]
				elif (hash_value<11 and seam>1) or (posmod(y+board*3,11)==0 and seam in [2,3]): ink=wood[maxi(1,level-1)]
				if x in [9,20] and posmod(y,7) in [0,1] and r>6.: ink=wood[maxi(0,level-1)]
			# Eight rivets remain discrete bright/dark hammered native pixels.
			for i in 8:
				var rivet:Vector2=Vector2(15.5,15.5)+Vector2.from_angle(float(i)*TAU/8.)*12.1
				if Vector2(x,y).distance_to(rivet.round())<.2:
					ink=iron[4] if light>0. else iron[2]
			# Central raised steel boss: dark socket, narrow beveled edge,
			# stepped light-facing dome and a tiny specular cluster.
			var b:=at.length()
			if b<=5.4:
				if b>4.5: ink=iron[0]
				elif b>3.7: ink=iron[2] if light>0. else iron[1]
				elif b>=2.7: ink=iron[3] if light>2. else iron[2]
				else: ink=iron[4] if light>1.3 else (iron[3] if light>-.9 else iron[2])
				if x==14 and y==13: ink=iron[4]
			image.set_pixel(x,y,ink)
	return image
