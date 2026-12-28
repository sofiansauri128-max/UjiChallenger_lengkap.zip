extends SceneTree
var m
func tunggu(n: int) -> void:
	for i in n: await physics_frame
func lepas_semua() -> void:
	for a in ["gas", "mundur", "kiri", "kanan"]: Input.action_release(a)
func siap(pos: Vector3, putar := Basis.IDENTITY) -> void:
	lepas_semua()
	m._pindah(pos)
	m.mobil.global_transform = Transform3D(putar, pos)
	await tunggu(150)
func balok(ukuran: Vector3, pos: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = ukuran
	c.shape = s
	b.add_child(c)
	b.position = pos
	root.add_child(b)
	return b
func coba(label: String, aksi: String, bantu: bool) -> void:
	var p0: Vector3 = m.mobil.position
	var puncak := 0.0
	var maks_loncat := 0
	Input.action_press(aksi)
	for i in 420:
		if not bantu: m.waktu_nyangkut = 0.0
		await physics_frame
		puncak = maxf(puncak, m.mobil.position.y)
		maks_loncat = maxi(maks_loncat, m.loncatan)
		if Vector2(m.mobil.position.x - p0.x, m.mobil.position.z - p0.z).length() > 6: break
	var jarak := Vector2(m.mobil.position.x - p0.x, m.mobil.position.z - p0.z).length()
	print("%s %s bantuan=%s jarak=%.1f loncat=%d tinggi_maks=%.2f tegak=%.2f" % [label, aksi, bantu, jarak, maks_loncat, puncak, m.mobil.global_basis.y.y])
	lepas_semua()
func _init() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	# kolong tersangkut di balok
	for tinggi in [0.42, 0.5, 0.6]:
		for aksi in ["gas", "mundur"]:
			for bantu in [false, true]:
				var b := balok(Vector3(1.6, tinggi, 1.2), Vector3(150, tinggi / 2, 0))
				await siap(Vector3(150, tinggi + 0.1, 0))
				await coba("balok %.2f" % tinggi, aksi, bantu)
				b.free()
	# miring di sisi
	for sudut in [90, -90, 180]:
		await siap(Vector3(150, 1.2, 40), Basis(Vector3.BACK, deg_to_rad(sudut)))
		await coba("guling %d" % sudut, "gas", true)
	# tembok: tidak boleh bisa dipanjat
	m.zona = 5; m.arena.buat()
	await siap(Vector3(-33, 0.3, 68))
	await coba("tembok", "gas", true)
	print("teks: ", m.info.text.get_slice("\n", m.info.text.get_slice_count("\n") - 1))
	m.zona = 0
	# geser kamera sambil menekan GAS
	await siap(Vector3(150, 0.3, -100))
	var sentuh := func(i: int, p: Vector2, ya: bool):
		var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = ya
		root.push_input(e, true)
	var geser := func(i: int, p: Vector2, r: Vector2):
		var e := InputEventScreenDrag.new(); e.index = i; e.position = p; e.relative = r
		root.push_input(e, true)
	var tombol_gas: Vector2 = m.tombol[2][0].position + Vector2(70, 60)
	sentuh.call(0, tombol_gas, true)
	geser.call(0, tombol_gas, Vector2(80, 0))
	print("geser di atas tombol: putar=%.2f gas=%s" % [m.putar_kamera, Input.is_action_pressed("gas")])
	sentuh.call(1, Vector2(640, 360), true)
	geser.call(1, Vector2(840, 460), Vector2(-220, 100))
	await tunggu(3)
	print("geser layar: putar=%.2f angkat=%.2f gas=%s" % [m.putar_kamera, m.angkat_kamera, Input.is_action_pressed("gas")])
	await tunggu(40)
	if DisplayServer.get_name() != "headless":
		await process_frame
		root.get_texture().get_image().save_png("res://d_geser.png")
	sentuh.call(1, Vector2(840, 460), false)
	await tunggu(300)
	print("sesudah jalan 5 dtk: putar=%.2f angkat=%.2f" % [m.putar_kamera, m.angkat_kamera])
	sentuh.call(0, tombol_gas, false)
	quit()
