extends SceneTree
var m
var maks := {}
func _cek() -> void:
	var balik: Transform3D = m.mobil.global_transform.affine_inverse()
	var pusat := {}
	for n in m.roda:
		pusat[n] = m.roda[n].position + m.roda[n].get_child(0).position
	var jumlah := 0
	for mi: MeshInstance3D in m.tampilan.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or not m.BAGIAN_LUAR.has(str(mi.get_parent().name)): continue
		var xf: Transform3D = balik * mi.global_transform
		for s in mi.mesh.get_surface_count():
			for v in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = xf * v
				for n in pusat:
					var d: Vector3 = p - pusat[n]
					if d.length_squared() > 0.2: continue
					var st: float = m.mobil.steering if m.roda[n].use_as_steering else 0.0
					var q := d.rotated(Vector3.UP, -st)
					if absf(q.x) < 0.15 and Vector2(q.y, q.z).length() < 0.362: jumlah += 1
	maks.n = max(maks.get("n", 0), jumlah)
func jalan(n: int, aksi: Array, label: String) -> void:
	for a in aksi: Input.action_press(a)
	maks.clear()
	var angkat := 0.0
	var total := 0.0
	for i in n:
		await process_frame
		angkat = maxf(angkat, m.badan.position.y - 0.55)
		total += m.badan.position.y - 0.55
		if i % 6 == 0: _cek()
	print("%-8s titik_tembus=%d angkat_maks=%.3f rata=%.3f laju=%.0f" % [label, maks.get("n", 0), angkat, total / n, m.mobil.linear_velocity.length() * 3.6])
	for a in aksi: Input.action_release(a)
func _init() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 120: await physics_frame
	await jalan(30, [], "diam")
	await jalan(180, ["gas"], "gas")
	await jalan(90, ["gas", "kiri"], "kiri")
	await jalan(120, ["mundur"], "rem")
	await jalan(120, ["kanan"], "kanan")
	m._pindah(Vector3(54, 0.3, 14)); await jalan(240, ["gas"], "rusak")
	m.rusak.perbaiki(); m.lepas.perbaiki(); m._pindah(Vector3(-38, 0.3, 45)); await jalan(300, ["gas"], "tabrak")
	print("bentuk ", m.bentuk_bodi.size())
	quit()
