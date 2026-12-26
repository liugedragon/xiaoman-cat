extends RefCounted
var path=ProjectSettings.globalize_path("res://../checks/bengal/")
var actor
var material:Material
var furmaterial:Material
func read(f):
	return f.get_buffer(f.get_32())
func _mesh(tag:String):
	var f=FileAccess.open(path+tag+".bin",FileAccess.READ)
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=read(f).to_vector3_array()
	a[Mesh.ARRAY_NORMAL]=read(f).to_vector3_array()
	a[Mesh.ARRAY_TEX_UV]=read(f).to_vector2_array()
	a[Mesh.ARRAY_BONES]=read(f).to_int32_array()
	a[Mesh.ARRAY_WEIGHTS]=read(f).to_float32_array()
	a[Mesh.ARRAY_INDEX]=read(f).to_int32_array()
	if f.get_position()<f.get_length():a[Mesh.ARRAY_COLOR]=read(f).to_color_array()
	if f.get_position()<f.get_length():a[Mesh.ARRAY_TEX_UV2]=read(f).to_vector2_array()
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	if tag=="bengal":
		var tool=SurfaceTool.new()
		tool.create_from(mesh,0)
		tool.generate_tangents()
		mesh=tool.commit()
	print("saving ",tag," ",ResourceSaver.save(mesh,path+tag+".res",ResourceSaver.FLAG_COMPRESS))
	return mesh

func _tex(id):
	var pic=Image.load_from_file(path+id+".jpg")
	pic.generate_mipmaps()
	return ImageTexture.create_from_image(pic)

func bind(cat):
	actor=cat
	var coat=actor.rig.get_node("Coat")
	coat.mesh=_mesh("bengal")
	material=StandardMaterial3D.new()
	material.albedo_texture=_tex("diffuse")
	material.normal_enabled=true
	material.normal_scale=.47
	material.normal_texture=_tex("normal")
	material.roughness_texture=_tex("orm")
	material.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	material.roughness=.97
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	coat.material_override=material
	actor.fur.hide()
	for c in actor.skull.get_children():
		if c.mesh is SphereMesh and c!=actor.tongue:
			c.visible=false

func tick():
	pass
