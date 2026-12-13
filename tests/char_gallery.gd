extends Node3D
## Renders a labelled lineup of possible apprentice looks, front and back.
##   godot --path . res://tests/char_gallery.tscn -- --out=DIR
var out := "user://"

const FP := ["Female_Peasant_Body", "Female_Peasant_Arms", "Female_Peasant_Legs", "Female_Peasant_Feet"]
const FR := ["Female_Ranger_Body", "Female_Ranger_Body_Belts", "Female_Ranger_Arms", "Female_Ranger_Arms_Bracer",
	"Female_Ranger_Legs", "Female_Ranger_Feet_Boots"]
const MP := ["Male_Peasant_Body", "Male_Peasant_Arms", "Male_Peasant_Legs", "Male_Peasant_Feet"]
const MR := ["Male_Ranger_Body", "Male_Ranger_Arms", "Male_Ranger_Arms_Bracer", "Male_Peasant_Legs", "Male_Peasant_Feet"]
const BROWN := Color(0.42, 0.25, 0.13)
const BLACK := Color(0.16, 0.12, 0.1)
const AUBURN := Color(0.6, 0.25, 0.12)
const BLONDE := Color(0.95, 0.78, 0.45)

var rows := [
	[
		["A  Peasant\nlong hair", {"body": "Superhero_Female_FullBody", "outfit": FP, "hair": "Hair_Long", "hair_color": BROWN}],
		["B  Peasant\nbuns", {"body": "Superhero_Female_FullBody", "outfit": FP, "hair": "Hair_Buns", "hair_color": AUBURN}],
		["C  Peasant\nshort hair", {"body": "Superhero_Female_FullBody", "outfit": FP, "hair": "Hair_BuzzedFemale", "hair_color": BLACK}],
		["D  Ranger\nlong hair", {"body": "Superhero_Female_FullBody", "outfit": FR, "hair": "Hair_Long", "hair_color": BLONDE}],
		["E  Ranger\nhooded", {"body": "Superhero_Female_FullBody", "outfit": FR + ["Female_Ranger_Head_Hood", "Female_Ranger_Acc_Pauldrons"], "hair": [], "hair_color": BROWN}],
	],
	[
		["F  Peasant\nparted hair", {"body": "Superhero_Male_FullBody", "outfit": MP, "hair": "Hair_SimpleParted", "hair_color": BLACK}],
		["G  Peasant\nbuzzed + beard", {"body": "Superhero_Male_FullBody", "outfit": MP, "hair": ["Hair_Buzzed", "Hair_Beard"], "hair_color": AUBURN}],
		["H  Peasant\nbuzzed hair", {"body": "Superhero_Male_FullBody", "outfit": MP, "hair": "Hair_Buzzed", "hair_color": BROWN}],
		["I  Ranger\nparted hair", {"body": "Superhero_Male_FullBody", "outfit": MR, "hair": "Hair_SimpleParted", "hair_color": BLONDE}],
		["J  Ranger\narmored + beard", {"body": "Superhero_Male_FullBody", "outfit": MR + ["Male_Ranger_Acc_Pauldron"], "hair": ["Hair_Buzzed", "Hair_Beard"], "hair_color": BLACK}],
	],
]

func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	ThemeDB.fallback_font = load("res://assets/fonts/NotoSans.ttf")
	var we := WorldEnvironment.new(); we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR; we.environment.background_color = Color(0.18, 0.15, 0.24)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color.WHITE
	we.environment.ambient_light_energy = 0.55
	add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-30, 20, 0); add_child(sun)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.0, 5.6); cam.fov = 38; add_child(cam); cam.current = true
	for ri in rows.size():
		var chars := []
		var x := -2.6
		for entry in rows[ri]:
			var a := Apprentice.new()
			add_child(a)
			var t0 := Time.get_ticks_msec()
			a.build_from(entry[1])
			print("built %s in %d ms" % [entry[0].split("\n")[0], Time.get_ticks_msec() - t0])
			a.position.x = x
			chars.append(a)
			var l := Label3D.new()
			l.text = entry[0]
			l.font = ThemeDB.fallback_font
			l.font_size = 64
			l.outline_size = 12
			l.pixel_size = 0.0026
			l.position = Vector3(x, -0.25, 0.3)
			add_child(l)
			chars.append(l)
			x += 1.3
		for side in ["front", "back"]:
			for c in chars:
				if c is Apprentice:
					c.rotation.y = 0.0 if side == "front" else PI
			for i in 15: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join("gallery_%s_%s.png" % ["female" if ri == 0 else "male", side]))
		for c in chars:
			c.queue_free()
		await get_tree().process_frame
	get_tree().quit()
