extends SceneTree
func _init() -> void:
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	var ap = m.tampilan.find_child("AnimationPlayer", true, false)
	for n in ap.get_animation_list():
		var a = ap.get_animation(n)
		var t = []
		for i in a.get_track_count(): t.append([str(a.track_get_path(i)).get_file(), a.track_get_key_count(i), a.track_get_key_value(i, a.track_get_key_count(i)-1)])
		print(n, " len=", a.length, " ", t)
	for n in m.PINTU:
		m._gerakkan(n)
	for i in 120: await process_frame
	await create_timer(1.2).timeout
	for b in ["door_dside_f","door_pside_f","bonnet","boot"]:
		print(b, " ", m.tampilan.find_child(b, true, false).quaternion)
	quit()
