extends CanvasLayer
# Tampilan layar: hanya ikon, speedometer, dan pemberitahuan singkat.

const PUTIH := Color(1, 1, 1, 0.95)
const AKSEN := Color("ff6a1a")

# Ikon garis, kanvas 48x48.
const IKON := {
	"kotor": '<path d="M9 36c4-9 9-3 13-8s8 1 11-4 7 3 7 9v7H9z"/><circle cx="17" cy="15" r="3"/><circle cx="31" cy="12" r="2"/>',
	"kiri": '<path d="M29 11 16 24l13 13"/>',
	"kanan": '<path d="M19 11l13 13-13 13"/>',
	"gas": '<path d="M14 25l10-10 10 10M14 35l10-10 10 10"/>',
	"mundur": '<circle cx="24" cy="24" r="11"/><path d="M9 12a19 19 0 0 0 0 24M39 12a19 19 0 0 1 0 24"/>',
	"rem_tangan": '<circle cx="24" cy="24" r="12"/><path d="M8 12a20 20 0 0 0 0 24M40 12a20 20 0 0 1 0 24M21 31V17h5a4.5 4.5 0 0 1 0 9h-5"/>',
	"kamera": '<path d="M7 16h8l3-5h12l3 5h8v22H7z"/><circle cx="24" cy="26" r="7"/>',
	"ulang": '<path d="M12 18a14 14 0 1 1-1 10M11 8v11h11"/>',
	"menu": '<path d="M10 14h28M10 24h28M10 34h28"/>',
	"tutup": '<path d="M13 13l22 22M35 13 13 35"/>',
	"warna": '<path d="M24 7C18 15 12 22 12 29a12 12 0 0 0 24 0c0-7-6-14-12-22z"/>',
	"kilap": '<path d="M21 8l4 13 13 4-13 4-4 13-4-13-13-4 13-4zM37 7v10M32 12h10"/>',
	"model": '<path d="M6 32v-7l7-2 6-9h13l7 9 3 2v7h-4M19 32h10M13 23h26"/><circle cx="14" cy="33" r="4"/><circle cx="34" cy="33" r="4"/>',
	"lampu": '<path d="M22 12c-8 0-13 5-13 12s5 12 13 12zM29 16h10M29 24h10M29 32h10"/>',
	"zona": '<path d="M24 42C15 31 11 25 11 19a13 13 0 0 1 26 0c0 6-4 12-13 23z"/><circle cx="24" cy="19" r="4"/>',
	"pintu_kiri": '<path d="M38 8v32H10V23L23 8zM15 23h18V13h-8zM28 30h5"/>',
	"pintu_kanan": '<path d="M10 8v32h28V23L25 8zM33 23H15V13h8zM15 30h5"/>',
	"kap": '<path d="M5 34h38M9 34v-6h30v6M11 28 34 12"/>',
	"bagasi": '<path d="M5 34h38M9 34v-6h30v6M37 28 14 12"/>',
}

var tombol := {}
var menu_buka := false
var pudar := 0.0
var skala := 1.0
var meter := Control.new()
var pesan := Label.new()
var latar_menu := Panel.new()
var data := {"kmj": 0, "gigi": "1", "rpm": 800.0, "rusak": 0.0}

const MENU := ["warna", "kilap", "model", "zona", "abs", "pintu_kiri", "pintu_kanan", "kap", "bagasi", "tcs", "lampu", "kotor"]


func _ready() -> void:
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0.04, 0.05, 0.07, 0.72)
	gaya.set_corner_radius_all(28)
	gaya.border_color = Color(1, 1, 1, 0.12)
	gaya.set_border_width_all(2)
	latar_menu.add_theme_stylebox_override("panel", gaya)
	latar_menu.visible = false
	add_child(latar_menu)
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.draw.connect(_gambar_meter)
	add_child(meter)
	for nama in ["kiri", "kanan", "gas", "mundur", "rem_tangan", "kamera", "ulang", "menu"] + MENU:
		_buat_tombol(nama)
	pesan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pesan.add_theme_font_size_override("font_size", 30)
	pesan.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	pesan.add_theme_constant_override("outline_size", 8)
	add_child(pesan)
	get_viewport().size_changed.connect(atur)
	atur()


func _diameter(nama: String) -> float:
	match nama:
		"gas": return 176.0
		"mundur": return 140.0
		"kiri", "kanan": return 150.0
		"rem_tangan": return 112.0
	return 88.0


func _tekstur(nama: String, d: float, tekan: bool) -> ImageTexture:
	var r := d / 2.0 - 2.0
	var isi := 'fill="#ff6a1a" fill-opacity="0.55"' if tekan else 'fill="#0a0d12" fill-opacity="0.42"'
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><circle cx="%f" cy="%f" r="%f" %s stroke="#ffffff" stroke-opacity="%s" stroke-width="2.5"/>' % [d, d, d / 2, d / 2, r, isi, "0.9" if tekan else "0.35"]
	if IKON.has(nama):
		var s := d * 0.56 / 48.0
		svg += '<g transform="translate(%f %f) scale(%f)" fill="none" stroke="#ffffff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">%s</g>' % [d * 0.22, d * 0.22, s, IKON[nama]]
	svg += "</svg>"
	var g := Image.new()
	g.load_svg_from_string(svg)
	return ImageTexture.create_from_image(g)


func _buat_tombol(nama: String) -> void:
	var d := _diameter(nama)
	var t := TouchScreenButton.new()
	t.texture_normal = _tekstur(nama, d, false)
	t.texture_pressed = _tekstur(nama, d, true)
	var bulat := CircleShape2D.new()
	bulat.radius = d / 2.0
	t.shape = bulat
	if nama == "menu":
		t.pressed.connect(_ganti_menu)
	else:
		t.action = nama
	if nama in ["abs", "tcs"]:    # lambang dasbor memang berupa huruf
		var huruf := Label.new()
		huruf.text = nama.to_upper()
		huruf.size = Vector2(d, d)
		huruf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		huruf.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		huruf.add_theme_font_size_override("font_size", 24)
		t.add_child(huruf)
	t.visible = not nama in MENU
	add_child(t)
	tombol[nama] = t


func _ganti_menu() -> void:
	menu_buka = not menu_buka
	latar_menu.visible = menu_buka
	for nama in MENU:
		tombol[nama].visible = menu_buka
	var ikon := "tutup" if menu_buka else "menu"
	tombol.menu.texture_normal = _tekstur(ikon, 88.0, false)
	tombol.menu.texture_pressed = _tekstur(ikon, 88.0, true)


# Pojok kiri atas tombol ditentukan dari titik tengahnya.
func _taruh(nama: String, tengah: Vector2) -> void:
	var t: TouchScreenButton = tombol[nama]
	t.scale = Vector2(skala, skala)
	t.position = tengah - Vector2.ONE * _diameter(nama) * skala / 2.0


func atur() -> void:
	var l := get_viewport().get_visible_rect().size
	skala = clampf(minf(l.x / 1280.0, l.y / 720.0), 0.6, 1.6)
	var k := skala
	_taruh("kiri", Vector2(115 * k, l.y - 120 * k))
	_taruh("kanan", Vector2(290 * k, l.y - 120 * k))
	_taruh("gas", Vector2(l.x - 118 * k, l.y - 165 * k))
	_taruh("mundur", Vector2(l.x - 300 * k, l.y - 105 * k))
	_taruh("rem_tangan", Vector2(l.x - 265 * k, l.y - 262 * k))
	_taruh("menu", Vector2(l.x - 66 * k, 66 * k))
	_taruh("ulang", Vector2(l.x - 170 * k, 66 * k))
	_taruh("kamera", Vector2(l.x - 274 * k, 66 * k))
	for i in MENU.size():
		_taruh(MENU[i], Vector2(l.x - (482 - (i % 5) * 104) * k, (182 + (i / 5) * 104) * k))
	latar_menu.position = Vector2(l.x - 542 * k, 124 * k)
	latar_menu.size = Vector2(536, 326) * k
	meter.position = Vector2(l.x / 2.0, l.y - 112 * k)
	meter.scale = Vector2(k, k)
	pesan.position = Vector2(0, l.y * 0.2 + 140 * k)
	pesan.size = Vector2(l.x, 40)


func kena(posisi: Vector2) -> bool:
	for t: TouchScreenButton in tombol.values():
		var r: float = t.texture_normal.get_width() * skala / 2.0
		if t.visible and posisi.distance_to(t.position + Vector2(r, r)) <= r:
			return true
	return menu_buka and Rect2(latar_menu.position, latar_menu.size).has_point(posisi)


func tampilkan(teks: String) -> void:
	pesan.text = teks
	pudar = 2.0


func perbarui(kmj: int, gigi: String, rpm: float, rusak: float, abs_aktif: bool, tcs_aktif: bool, delta: float) -> void:
	data = {"kmj": kmj, "gigi": gigi, "rpm": rpm, "rusak": rusak}
	tombol.abs.modulate = PUTIH if abs_aktif else Color(1, 1, 1, 0.35)
	tombol.tcs.modulate = PUTIH if tcs_aktif else Color(1, 1, 1, 0.35)
	pudar = maxf(pudar - delta, 0.0)
	pesan.modulate.a = minf(pudar, 1.0)
	meter.queue_redraw()


func _teks(isi: String, y: float, ukuran: int, warna: Color) -> void:
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(isi, HORIZONTAL_ALIGNMENT_LEFT, -1, ukuran).x
	meter.draw_string_outline(f, Vector2(-w / 2, y), isi, HORIZONTAL_ALIGNMENT_LEFT, -1, ukuran, 6, Color(0, 0, 0, 0.5))
	meter.draw_string(f, Vector2(-w / 2, y), isi, HORIZONTAL_ALIGNMENT_LEFT, -1, ukuran, warna)


func _gambar_meter() -> void:
	# Gaya minimalis: gigi, angka besar dengan nol pudar, dan batang rpm.
	var isi := clampf(data.rpm / 6500.0, 0.0, 1.0)
	for i in 20:
		var nyala := i < isi * 20.0
		var warna := Color("ff2d55") if i >= 16 else PUTIH
		warna.a = 0.95 if nyala else 0.2
		meter.draw_rect(Rect2(-90 + i * 9, 58, 6, 10), warna)
	var f := ThemeDB.fallback_font
	var angka := "%03d" % data.kmj
	var depan := angka.length() - str(data.kmj).length()
	if data.kmj == 0:
		depan = 3
	var x := -f.get_string_size(angka, HORIZONTAL_ALIGNMENT_LEFT, -1, 80).x / 2.0
	for i in angka.length():
		meter.draw_string_outline(f, Vector2(x, 45), angka[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 80, 5, Color(0, 0, 0, 0.35))
		meter.draw_string(f, Vector2(x, 45), angka[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 80, Color(1, 1, 1, 0.35 if i < depan else 1.0))
		x += f.get_string_size(angka[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 80).x
	_teks(data.gigi, -28, 34, PUTIH)
	_teks("km/h", 90, 16, Color(1, 1, 1, 0.7))
	# Batang kerusakan muncul hanya kalau mobil rusak.
	if data.rusak > 0.0:
		meter.draw_rect(Rect2(-70, -128, 140, 8), Color(0, 0, 0, 0.5))
		meter.draw_rect(Rect2(-70, -128, 140 * data.rusak, 8), AKSEN.lerp(Color("ff2d2d"), data.rusak))
