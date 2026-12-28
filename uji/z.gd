extends SceneTree
func _init() -> void:
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 60: await physics_frame
	var lama := [0, 420, 660, 420, 480, 300, 420]
	for z in range(1, 7):
		m.zona = z; m.arena.buat(); m._pindah(m.arena.ZONA[z][1])
		for i in 60: await physics_frame
		Input.action_press("gas")
		var udara := 0; var maks_y := 0.0; var min_tegak := 1.0
		for i in lama[z]:
			await physics_frame
			if m.roda.values().all(func(r): return not r.is_in_contact()): udara += 1
			maks_y = maxf(maks_y, m.mobil.position.y)
			min_tegak = minf(min_tegak, m.mobil.global_basis.y.y)
			if i == ((230 if z != 2 else 385)) and DisplayServer.get_name() != "headless":
				await process_frame
				root.get_texture().get_image().save_png("res://z%d.png" % z)
		Input.action_release("gas")
		print(m.arena.ZONA[z][0], " z=%.0f x=%.1f tinggi=%.2f tegak_min=%.2f laju=%.0f udara=%d" % [m.mobil.position.z, m.mobil.position.x - m.arena.ZONA[z][1].x, maks_y, min_tegak, m.mobil.linear_velocity.length() * 3.6, udara])
	quit()
