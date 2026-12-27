extends SceneTree
var m
func tunggu(n: int) -> void:
	for i in n: await physics_frame
func tekan(a: Array, ya := true) -> void:
	for x in a:
		if ya: Input.action_press(x)
		else: Input.action_release(x)
func siap(abs_on := true, tcs_on := true) -> void:
	tekan(["gas", "mundur", "kiri", "kanan", "rem_tangan"], false)
	m.zona = 0
	m._pindah(Vector3(0, 0.3, -250))
	m.mobil.steering = 0.0
	m.abs_aktif = abs_on; m.tcs_aktif = tcs_on
	await tunggu(90)
func _init() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	# 1. gigi dan RPM
	await siap()
	tekan(["gas"])
	var g := 1
	for i in 1500:
		await physics_frame
		if m.gigi != g:
			g = m.gigi
			print("t=%.1f naik ke gigi %d  laju=%.0f rpm=%.0f" % [i / 60.0, g, m.mobil.linear_velocity.length() * 3.6, m.rpm])
		if i % 300 == 299:
			print("  t=%.0f laju=%.0f rpm=%.0f z=%.0f suara=%s nada=%.2f" % [i / 60.0, m.mobil.linear_velocity.length() * 3.6, m.rpm, m.mobil.position.z, m.efek.mesin.playing, m.efek.mesin.pitch_scale])
		if m.mobil.position.z > 150: m.mobil.position.z -= 400
	tekan(["gas"], false)
	for i in 900:
		await physics_frame
		if m.gigi != g:
			g = m.gigi
			print("turun ke gigi %d  laju=%.0f" % [g, m.mobil.linear_velocity.length() * 3.6])
		if m.mobil.position.z > 150: m.mobil.position.z -= 400
	# 2a. ABS: jarak rem lurus, lalu rem sambil belok
	for belok in [false, true]:
		for on in [true, false]:
			await siap(on, true)
			tekan(["gas"]); await tunggu(420); tekan(["gas"], false)
			var v0: float = m.mobil.linear_velocity.length() * 3.6
			var p0: Vector3 = m.mobil.position
			var h0: float = m.mobil.rotation.y
			tekan(["mundur"])
			if belok: tekan(["kiri"])
			var n := 0; var tunduk := 0.0
			while m.mobil.linear_velocity.dot(m.mobil.global_basis.z) > 1.5 and n < 600:
				await physics_frame; n += 1
				tunduk = maxf(tunduk, rad_to_deg(m.badan.rotation.x))
			print("ABS=%s belok=%s v0=%.0f jarak=%.1f waktu=%.1f putar=%.0f° tunduk=%.1f° jejak=%d" % [on, belok, v0, p0.distance_to(m.mobil.position), n / 60.0, rad_to_deg(wrapf(m.mobil.rotation.y - h0, -PI, PI)), tunduk, m.efek.jejak.visible_instance_count])
	# 2b. TCS
	for belok in ["", "kiri", "kanan"]:
		for on in [true, false]:
			await siap(true, on)
			tekan(["gas"])
			if belok: tekan([belok])
			var p0: Vector3 = m.mobil.position
			var geser := 0.0
			var yaw := 0.0; var h: float = m.mobil.rotation.y
			for i in 240:
				await physics_frame
				var c = m.mobil
				yaw += wrapf(c.rotation.y - h, -PI, PI); h = c.rotation.y
				if c.linear_velocity.length() > 5: geser = maxf(geser, rad_to_deg(c.global_basis.z.angle_to(c.linear_velocity)))
			print("TCS=%s %s laju=%.0f jarak=%.1f sudut_geser_maks=%.0f° jejak=%d putar=%.0f" % [on, belok if belok else "lurus", m.mobil.linear_velocity.length() * 3.6, p0.distance_to(m.mobil.position), geser, m.efek.jejak.visible_instance_count, rad_to_deg(yaw)])
	# 3. belok tajam saat ngebut, kedua arah, lalu zig-zag
	for arah in ["kiri", "kanan", "zigzag"]:
		for mati in [false, true]:
			await siap(not mati, not mati)
			tekan(["gas"]); await tunggu(720)
			var tegak := 1.0; var miring := 0.0; var udara := 0
			for i in 360:
				if arah == "zigzag":
					tekan(["kiri"], (i / 45) % 2 == 0); tekan(["kanan"], (i / 45) % 2 == 1)
				else: tekan([arah])
				if mati and i > 180: tekan(["rem_tangan"])
				await physics_frame
				tegak = minf(tegak, m.mobil.global_basis.y.y)
				var roll: float = rad_to_deg(m.badan.rotation.z)
				if absf(roll) > absf(miring): miring = roll
				if m.roda.values().filter(func(r): return r.is_in_contact()).size() < 4: udara += 1
			print("%s bantuan_mati=%s tegak_min=%.3f miring_maks=%.1f° roda_terangkat=%d" % [arah, mati, tegak, miring, udara])
	m._pindah(Vector3.ZERO)
	print("sesudah pindah: jejak=%d gigi=%d" % [m.efek.jejak.visible_instance_count, m.gigi])
	quit()
