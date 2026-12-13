extends Node3D
## Character close-ups (front and back) for checking outfits:
##   godot --path . res://tests/char_view.tscn -- --out=DIR
var out := "user://"

func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	var we := WorldEnvironment.new(); we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR; we.environment.background_color = Color(0.35, 0.38, 0.45)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color.WHITE
	we.environment.ambient_light_energy = 0.6
	add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 25, 0); add_child(sun)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.05, 3.0); cam.fov = 45; add_child(cam); cam.current = true
	var x := -1.8
	for look in ["female", "male"]:
		for yaw in [0.0, PI]:
			var a := Apprentice.new()
			add_child(a)
			a.build(look)
			a.position.x = x
			a.rotation.y = yaw
			x += 1.2
	for i in 20: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("chars.png"))
	# Close-up of hands / neck
	cam.position = Vector3(-0.3, 1.3, 1.3); cam.fov = 40
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("chars_close_f.png"))
	cam.position = Vector3(2.1, 1.3, 1.3)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("chars_close_m.png"))
	get_tree().quit()
