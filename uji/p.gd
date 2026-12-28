extends SceneTree
# Angka kinerja di lantai datar (z negatif -> positif, tanpa rintangan).
var m
func tunggu(n: int) -> void:
	for i in n: await physics_frame
func siap(x := 0.0, z := -290.0) -> void:
	for a in ["gas", "mundur", "kiri", "rem_tangan"]: Input.action_release(a)
	m._pindah(Vector3(x, 0.25, z))
	await tunggu(90)
func kmj() -> float:
	return m.mobil.linear_velocity.length() * 3.6
func _init() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await tunggu(5)
	await siap()
	print("diam: laju=%.2f km/j tinggi=%.3f beban depan/belakang=%.0f/%.0f" % [kmj(), m.mobil.position.y, m.roda.wheel_lf.beban, m.roda.wheel_lr.beban])
	Input.action_press("gas")
	var t := 0
	while kmj() < 100.0 and t < 900: await physics_frame; t += 1
	print("0-100 = %.1f dtk, gigi %d, x=%.2f" % [t / 60.0, m.gigi, m.mobil.position.x])
	Input.action_release("gas")
	var z: float = m.mobil.position.z
	var tunduk := 0.0
	Input.action_press("mundur"); t = 0
	while kmj() > 2.0 and t < 600:
		await physics_frame; t += 1
		tunduk = maxf(tunduk, rad_to_deg(m.mobil.rotation.x))
	print("100-0 = %.1f m, tunduk %.1f derajat, x=%.2f" % [m.mobil.position.z - z, tunduk, m.mobil.position.x])
	await siap()
	Input.action_press("gas")
	while m.mobil.position.z < 285.0: await physics_frame
	print("ujung lintasan = %.0f km/j gigi %d" % [kmj(), m.gigi])
	await siap(150.0, -200.0)
	Input.action_press("gas")
	while kmj() < 70.0: await physics_frame
	Input.action_press("kiri")
	var g := 0.0; var guling := 0.0
	var lama: Vector3 = m.mobil.linear_velocity
	for i in 240:
		if kmj() > 75.0: Input.action_release("gas")
		else: Input.action_press("gas")
		await physics_frame
		if i > 120:
			var a: Vector3 = (m.mobil.linear_velocity - lama) * 60.0
			g += absf(a.dot(m.mobil.global_basis.x)) / 9.8 / 119.0
			guling = maxf(guling, rad_to_deg(acos(clampf(m.mobil.global_basis.y.y, -1, 1))))
		lama = m.mobil.linear_velocity
	print("belok: %.2f g, guling %.1f derajat, tegak %.2f" % [g, guling, m.mobil.global_basis.y.y])
	for tcs in [true, false]:
		await siap()
		m.tcs_aktif = tcs
		Input.action_press("gas")
		var s := 0.0
		for i in 90:
			await physics_frame
			s = maxf(s, m.roda.wheel_lr.slip)
		print("tcs=%s slip maks=%.2f laju 1,5 dtk=%.0f" % [tcs, s, kmj()])
	await siap(-150.0, -200.0)
	Input.action_press("gas")
	while kmj() < 60.0: await physics_frame
	Input.action_press("kiri"); Input.action_press("rem_tangan")
	await tunggu(60)
	print("rem tangan: putar=%.0f derajat/dtk tegak=%.2f" % [rad_to_deg(m.mobil.angular_velocity.y), m.mobil.global_basis.y.y])
	quit()
