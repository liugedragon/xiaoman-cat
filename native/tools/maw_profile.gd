extends SceneTree
const X=[0.,.02,.04,.06,.08,.1,.11,.12]
const GS=[.046,.033,.023,.017,.013,.011,.007,.003,.0,-.003,-.006,-.01,-.014,-.018,-.022,-.027,-.032,-.042,-.055,-.067,-.083]
func _initialize():
	if not OS.get_cmdline_user_args().has("--qa"):quit(1);return
	for type in ["tom","cat","bengal","spotted_body"]:
		var mesh=load("res://actors/"+type+".res")
		var arr=mesh.surface_get_arrays(0)
		var p:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
		var bones:PackedInt32Array=arr[Mesh.ARRAY_BONES]
		var ws:PackedFloat32Array=arr[Mesh.ARRAY_WEIGHTS]
		var targets:=[]
		for g in GS:
			for x in X:targets.append(Vector2(x,g-.196+.163*x+.006*smoothstep(.0,.061,x)))
		var zvals=PackedFloat32Array()
		zvals.resize(targets.size())
		var n:=0
		var w:=1.
		for f in range(0,idx.size(),3):
			var a=p[idx[f]]-Vector3(0.,1.244,.817)
			if a.z<.114 or a.x<-.05 or a.x>.16 or a.y>-.061 or a.y<-.301:continue
			var b=p[idx[f+1]]-Vector3(0.,1.244,.817)
			var c=p[idx[f+2]]-Vector3(0.,1.244,.817)
			var x0=minf(a.x,minf(b.x,c.x))
			var x1=maxf(a.x,maxf(b.x,c.x))
			var y0=minf(a.y,minf(b.y,c.y))
			var y1=maxf(a.y,maxf(b.y,c.y))
			n+=1
			for j in targets.size():
				var v:Vector2=targets[j]
				if v.x<x0 or v.x>x1 or v.y<y0 or v.y>y1:continue
				var m=Vector2(b.x-a.x,b.y-a.y)
				var r=Vector2(c.x-a.x,c.y-a.y)
				var d=v-Vector2(a.x,a.y)
				var det=m.cross(r)
				if absf(det)<1.e-11:continue
				var u=d.cross(r)/det
				var q=m.cross(d)/det
				if u<0. or q<0. or u+q>1.:continue
				var z=a.z+(b.z-a.z)*u+(c.z-a.z)*q
				if z>zvals[j]:
					zvals[j]=z
					if z>.21:
						var weight=ws[idx[f]*4] if bones[idx[f]*4]==4 else 0.
						w=minf(w,weight)
		print(type," tris ",n," w ",w," ",X)
		for g in GS.size():
			var row=[]
			for j in X.size():row.append(roundi(1000.*zvals[g*X.size()+j]))
			print(GS[g]," ",row)
	quit()
