extends Node3D
## Renders the apprentice (KayKit's Mage) in several animation poses:
##   godot --path . res://tests/char_gallery.tscn -- --out=DIR
var out := "."
const POSES := [["Idle_A", 0.3], ["Walking_A", 0.3], ["Running_A", 0.2], ["Jump_Idle", 0.3], ["Throw", 0.6],
	["Interact", 0.5], ["PickUp", 0.6], ["Hit_A", 0.3], ["Cheering", 0.5]]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.22, 0.2, 0.28)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color.WHITE
	we.environment.ambient_light_energy = 0.5
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	add_child(sun)
	for pi in POSES.size():
		var ap := Apprentice.new()
		add_child(ap)
		ap.build()
		ap.position = Vector3((pi % 5 - 2) * 1.5, 0, -(pi / 5) * 2.4)
		ap.anim.play(POSES[pi][0])
		ap.anim.seek(POSES[pi][1], true)
		ap.anim.pause()
		var l := Label3D.new()
		l.text = "%s %.2f" % POSES[pi]
		l.font_size = 28
		l.pixel_size = 0.005
		l.position = ap.position + Vector3(0, -0.15, 0.5)
		add_child(l)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.2, 6.5)
	cam.fov = 55
	add_child(cam)
	cam.look_at(Vector3(0, 0.7, -1.1))
	cam.current = true
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("char_gallery.png"))
	get_tree().quit()
