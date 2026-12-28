extends RefCounted
# Kamera kejar bergaya game besar: tertinggal saat gas/rem, FOV melebar saat
# ngebut, mengintip ke dalam tikungan, miring halus, dan bergetar saat benturan.

const FOV_DIAM := 55.0
const FOV_NGEBUT := 72.0
const JARAK := 5.36

var arah := Vector3.FORWARD    # arah pandang mendatar yang sudah dihaluskan
var dorong := 0.0              # jarak tambahan karena percepatan (m)
var miring := 0.0
var intip := 0.0
var fov := FOV_DIAM
var getar := 0.0               # 0..1
var waktu := 0.0
var _v_lama := Vector3.ZERO
var _mulai := true


func reset() -> void:
	_mulai = true
	getar = 0.0


func bentur(keras: float) -> void:
	getar = clampf(getar + keras / 18.0, 0.0, 1.0)


# Posisi kamera relatif terhadap mobil, dan titik yang dilihat (juga relatif).
func hitung(mobil: Node3D, v: Vector3, putar: float, angkat: float, delta: float) -> Array:
	var b := mobil.global_basis
	var depan := Vector3(b.z.x, 0, b.z.z).normalized()
	if _mulai:
		_mulai = false
		arah = depan
		_v_lama = v
		dorong = 0.0
		miring = 0.0
		intip = 0.0
		fov = FOV_DIAM
	var datar := Vector3(v.x, 0, v.z)
	var laju := datar.length()
	# Saat menikung/drift, kamera condong mengikuti arah gerak, bukan hidung mobil.
	var tuju := depan
	if laju > 3.0 and datar.dot(depan) > 0.0:
		tuju = depan.slerp(datar / laju, 0.45 * smoothstep(3.0, 15.0, laju))
	arah = arah.slerp(tuju, 1.0 - exp(-5.0 * delta)).normalized()
	var a := (v - _v_lama) / maxf(delta, 0.001)
	_v_lama = v
	dorong = lerpf(dorong, clampf(a.dot(depan) * 0.06, -0.55, 0.7), 1.0 - exp(-3.0 * delta))
	var samping := clampf(a.dot(b.x), -10.0, 10.0)
	miring = lerpf(miring, samping * 0.0035, 1.0 - exp(-3.0 * delta))
	var yaw: float = (mobil as RigidBody3D).angular_velocity.y
	intip = lerpf(intip, clampf(yaw * 1.1, -1.0, 1.0) * smoothstep(2.0, 10.0, laju), 1.0 - exp(-3.0 * delta))
	var ngebut := smoothstep(5.0, 45.0, laju)
	fov = lerpf(fov, lerpf(FOV_DIAM, FOV_NGEBUT, ngebut), 1.0 - exp(-3.0 * delta))
	var sudut := deg_to_rad(9.0) + angkat
	var belakang := -arah.rotated(Vector3.UP, putar) * cos(sudut) + Vector3.UP * sin(sudut)
	var posisi := Vector3.UP * 0.65 + belakang * (JARAK - 0.35 * ngebut + dorong)
	var lihat := Vector3.UP * 0.8 + depan.cross(Vector3.DOWN) * -intip + arah * 0.8 * cos(putar)
	return [posisi, lihat]


# Getaran ditambahkan paling akhir, sesudah kamera diarahkan.
func goyang(kamera: Camera3D, laju: float, delta: float) -> void:
	waktu += delta
	getar = maxf(getar - delta * 1.8, 0.0)
	var kuat := getar * getar * 0.035 + smoothstep(30.0, 52.0, laju) * 0.0022
	kamera.rotate_object_local(Vector3.RIGHT, sin(waktu * 47.0) * sin(waktu * 13.0) * kuat)
	kamera.rotate_object_local(Vector3.UP, sin(waktu * 39.0 + 1.7) * kuat * 0.7)
	kamera.rotate_object_local(Vector3.BACK, miring + sin(waktu * 31.0) * kuat * 0.5)
