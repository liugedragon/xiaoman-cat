## Diagnostic adapter for the 36-bone Bengal transfer. No changes to game actors.
extends RefCounted
var path=ProjectSettings.globalize_path("res://../checks/bengal/")
var actor
var details
var action="sit"

func read(f):
	return f.get_buffer(f.get_32())

func _bake():
	var f=FileAccess.open(path+"hybrid_plus.bin",FileAccess.READ)
	for key in ["coat","guard"]:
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
		var custom=read(f).to_float32_array()
		var packed=PackedByteArray()
		packed.resize(custom.size())
		for i in packed.size():packed[i]=clampi(roundi(custom[i]*255.),0,255)
		arr[Mesh.ARRAY_CUSTOM0]=packed
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var er=ResourceSaver.save(mesh,path+"bengal_plus_"+key+".res",ResourceSaver.FLAG_COMPRESS)
		print(key," vertices ",arr[0].size()," result ",er)
		assert(er==OK)
	f.close()

func bind(cat):
	actor=cat
	if OS.get_cmdline_user_args().has("--bake") or not FileAccess.file_exists(path+"bengal_plus_coat.res"):
		_bake()
	actor.change_style(6)
	actor.rig.get_node("Coat").mesh=load(path+"bengal_plus_coat.res")
	actor.fur.mesh=load(path+"bengal_plus_guard.res")
	assert(actor.rig.get_node("Coat").mesh.surface_get_array_len(0)==42739)
	print("Bengal transfer active: ",actor.rig.get_node("Coat").mesh.resource_path)
	details=load("res://actors/details.gd").new()
	details.setup(actor)

func tick():
	details.sync(action,1./60.)
