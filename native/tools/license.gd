extends SceneTree
func _initialize():
	var out=FileAccess.open(ProjectSettings.globalize_path("res://../../release/v0.8/Godot-LICENSE.txt").simplify_path(),FileAccess.WRITE)
	out.store_line("Godot Engine 4.7.2  |  https://godotengine.org/license/")
	out.store_line(Engine.get_license_text())
	out.store_line("\nThird-party components\n")
	for component in Engine.get_copyright_info():
		out.store_line(component.name)
		for part in component.parts:
			out.store_line("  "+part.license)
			for line in part.copyright:out.store_line("  "+line)
	out.store_line("\nLicenses\n")
	var licenses=Engine.get_license_info()
	for id in licenses:
		out.store_line(id)
		out.store_line(licenses[id])
	out.close()
	quit()
