extends SceneTree
func _init() -> void:
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 60: await physics_frame
	for kasus in [["depan", 0.0, 71.5], ["belakang", PI, 71.5]]:
		m._pindah(Vector3(-38, 0.25, kasus[2]))
		m.mobil.rotation.y = kasus[1]
		for i in 60: await physics_frame
		for i in 150:
			m.mobil.linear_velocity.z = 1.0
			await physics_frame
		await process_frame
		await process_frame
		var z := -INF
		for mi: MeshInstance3D in m.tampilan.find_children("*", "MeshInstance3D", true, false):
			if not mi.is_visible_in_tree(): continue
			for s in mi.mesh.get_surface_count():
				for v in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					z = maxf(z, (mi.global_transform * v).z)
		print(kasus[0], " jarak ke tembok = %.3f m" % (74.5 - z))
	quit()
