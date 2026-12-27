extends SceneTree
var m
func tunggu(n: int) -> void:
	for i in n: await physics_frame
func asli_sama() -> bool:
	return m.rusak._data.is_empty()
func tabrak(label: String, pos: Vector3, hadap: float, v: float, dinding: bool, arah_v := Vector3.ZERO) -> void:
	m.zona = 0; m.arena.buat(); m.rusak.perbaiki(); m._atur_bahan()
	var b: StaticBody3D
	if dinding:
		b = StaticBody3D.new()
		var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(14, 3, 1); c.shape = s
		b.add_child(c)
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s.size; mi.mesh = bm; b.add_child(mi)
		b.position = Vector3(150, 1.5, 20); root.add_child(b)
	m._pindah(pos)
	m.mobil.global_transform = Transform3D(Basis(Vector3.UP, hadap), pos)
	await tunggu(60)
	m.mobil.linear_velocity = (arah_v if arah_v != Vector3.ZERO else Basis(Vector3.UP, hadap).z) * v
	m.laju_lama = m.mobil.linear_velocity
	var lama := 0.0
	for i in 90:
		var t0 := Time.get_ticks_usec()
		var n: int = m.rusak.riwayat.size()
		await physics_frame
		await process_frame
		if m.rusak.riwayat.size() > n: lama = maxf(lama, (Time.get_ticks_usec() - t0) / 1000.0)
	print("%s v=%.0f km/j: benturan=%d total=%.0f%% mesh_diubah=%d waktu=%.0f ms asap=%s" % [label, v * 3.6, m.rusak.riwayat.size(), m.rusak.total * 100, m.rusak._data.size(), lama, m.asap.emitting])
	for r in m.rusak.riwayat: print("    titik=%.2v arah=%.2v keras=%.1f" % [r[0], r[1], r[2]])
	if DisplayServer.get_name() != "headless":
		m.putar_kamera = 2.4; m.angkat_kamera = 0.2
		await tunggu(40)
		await process_frame
		root.get_texture().get_image().save_png("res://r_%s.png" % label)
	if b: b.free()
func _init() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await tunggu(30)
	if DisplayServer.get_name() != "headless":
		await tabrak("depan", Vector3(150, 0.2, 12), 0.0, 22.0, true)
		quit(); return
	await tabrak("pelan", Vector3(150, 0.2, 16.5), 0.0, 1.5, true)
	await tabrak("sedang", Vector3(150, 0.2, 14), 0.0, 8.0, true)
	await tabrak("depan", Vector3(150, 0.2, 12), 0.0, 22.0, true)
	await tabrak("belakang", Vector3(150, 0.2, 14), PI, -12.0, true)
	await tabrak("samping", Vector3(150, 0.2, 17.8), PI / 2, 12.0, true, Vector3.BACK)
	await tabrak("serong", Vector3(147, 0.2, 14), 0.5, 15.0, true)
	# benturan kedua (cache sudah ada)
	await tabrak("depan", Vector3(150, 0.2, 12), 0.0, 22.0, true)
	var w := StaticBody3D.new()
	var c := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(14, 3, 1); c.shape = bs
	w.add_child(c); w.position = Vector3(150, 1.5, 20); root.add_child(w)
	for k in 2:
		m._pindah(Vector3(150, 0.2, 13)); await tunggu(40)
		m.mobil.linear_velocity = Vector3(0, 0, 20); m.laju_lama = m.mobil.linear_velocity
		var lama := 0.0
		for i in 60:
			var t0 := Time.get_ticks_usec(); var n: int = m.rusak.riwayat.size()
			await physics_frame; await process_frame
			if m.rusak.riwayat.size() > n: lama = maxf(lama, (Time.get_ticks_usec() - t0) / 1000.0)
		print("ulang tabrak: total=%.0f%% asap=%s waktu=%.0f ms" % [m.rusak.total * 100, m.asap.emitting, lama])
	w.free()
	var geser := 0.0
	for mi in m.rusak._data:
		for j in m.rusak._data[mi].s.size():
			var sur = m.rusak._data[mi].s[j]
			for i in sur.awal.size():
				geser = maxf(geser, sur.a[Mesh.ARRAY_VERTEX][i].distance_to(sur.awal[i]))
	print("penyok terdalam: %.2f m" % geser)
	# ganti model dan perbaiki
	await tabrak("depan", Vector3(150, 0.2, 12), 0.0, 22.0, true)
	m.indeks = 1; m._pasang_model(); await tunggu(5)
	print("ganti model: riwayat=%d mesh_diubah=%d" % [m.rusak.riwayat.size(), m.rusak._data.size()])
	Input.action_press("ulang"); for i in 4: await process_frame
	Input.action_release("ulang")
	print("sesudah ULANG: total=%.0f mesh_diubah=%d riwayat=%d" % [m.rusak.total, m.rusak._data.size(), m.rusak.riwayat.size()])
	quit()
