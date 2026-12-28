extends SceneTree
# Sisi segitiga panel yang memotong bagian lain: tertutup vs terbuka
var m
func _tri(mi) -> PackedVector3Array:
	var out := PackedVector3Array()
	var xf: Transform3D = m.tampilan.global_transform.affine_inverse() * mi.global_transform
	for s in mi.mesh.get_surface_count():
		var a = mi.mesh.surface_get_arrays(s)
		var v = a[Mesh.ARRAY_VERTEX]
		for i in a[Mesh.ARRAY_INDEX]: out.append(xf * v[i])
	return out
func _init() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 30: await physics_frame
	var bagian := {"door_dside_f":"pintu_kiri","door_pside_f":"pintu_kanan","bonnet":"kap","boot":"bagasi"}
	var badan := PackedVector3Array()
	for mi in m.tampilan.find_child("bodyshell", true, false).find_children("*", "MeshInstance3D", true, false):
		badan.append_array(_tri(mi))
	var sel := {}
	for i in range(0, badan.size(), 3):
		var k := AABB(badan[i], Vector3.ZERO).expand(badan[i+1]).expand(badan[i+2])
		var a := Vector3i((k.position*5).floor()); var b := Vector3i((k.end*5).floor())
		for x in range(a.x,b.x+1):
			for y in range(a.y,b.y+1):
				for z in range(a.z,b.z+1):
					var key := Vector3i(x,y,z)
					if not sel.has(key): sel[key] = []
					sel[key].append(i)
	for n in bagian:
		var p: AnimationPlayer = m.pemutar[bagian[n]]
		var hasil := []
		for t in [0.0, 0.25, 0.5, 0.75, 1.0]:
			p.play(bagian[n]); p.seek(t * p.current_animation_length, true); p.pause()
			var jumlah := 0
			for mi in m.tampilan.find_child(n, true, false).find_children("*", "MeshInstance3D", true, false):
				var tr := _tri(mi)
				for i in range(0, tr.size(), 3):
					var a := tr[i]; var b := tr[i+1]
					for j in sel.get(Vector3i(((a+b)*2.5).floor()), []):
						if Geometry3D.segment_intersects_triangle(a, b, badan[j], badan[j+1], badan[j+2]) != null:
							jumlah += 1
							break
			hasil.append(jumlah)
		p.seek(0.0, true)
		print(n, " potongan(0..1)=", hasil)
	quit()
