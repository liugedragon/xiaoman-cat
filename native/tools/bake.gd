extends SceneTree

func read(f:FileAccess) -> PackedByteArray:
	return f.get_buffer(f.get_32())

func _initialize():
	var src="../study_build/sources/sculpt.bin" if "--study" in OS.get_cmdline_user_args() else "../sources/sculpt.bin"
	var f=FileAccess.open(ProjectSettings.globalize_path("res://").path_join(src),FileAccess.READ)
	if not f:
		quit(1)
		return
	for key in ["cat","guard"]:
		var arr=[]
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX]=read(f).to_vector3_array()
		arr[Mesh.ARRAY_NORMAL]=read(f).to_vector3_array()
		arr[Mesh.ARRAY_TEX_UV]=read(f).to_vector2_array()
		arr[Mesh.ARRAY_TEX_UV2]=read(f).to_vector2_array()
		arr[Mesh.ARRAY_COLOR]=read(f).to_color_array()
		arr[Mesh.ARRAY_BONES]=read(f).to_int32_array()
		arr[Mesh.ARRAY_WEIGHTS]=read(f).to_float32_array()
		arr[Mesh.ARRAY_INDEX]=read(f).to_int32_array()
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		var er=ResourceSaver.save(mesh,"res://actors/"+key+".res",ResourceSaver.FLAG_COMPRESS)
		print(key," vertices ",arr[0].size()," result ",er)
		if er!=OK:
			quit(1)
			return
	quit()
