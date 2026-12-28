extends SceneTree
var m
func jalan(n: int, aksi: Array, label: String) -> void:
	for a in aksi: Input.action_press(a)
	for i in n: await physics_frame
	await process_frame
	var c = m.mobil
	var kontak := 0
	for r in m.roda.values(): kontak += int(r.is_in_contact())
	print("%-10s pos=%.1v laju=%.1f km/j depan=%.2f arahx=%.2f tegak=%.2f roda=%d" % [label, c.position, c.linear_velocity.length()*3.6, c.linear_velocity.dot(c.global_basis.z), c.global_basis.z.x, c.global_basis.y.y, kontak])
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("res://%s.png" % label)
	for a in aksi: Input.action_release(a)
func _init() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await jalan(120, [], "diam")
	await jalan(360, ["gas"], "gas")
	await jalan(90, ["gas","kiri"], "kiri")
	await jalan(180, ["mundur"], "rem")
	await jalan(240, ["mundur"], "mundur")
	Input.action_press("kamera"); await process_frame; await process_frame; Input.action_release("kamera")
	await jalan(120, ["rem_tangan"], "sopir")
	quit()
