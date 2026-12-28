extends CanvasLayer
# Tampilan sinematik: tepi layar sedikit gelap. Berada di bawah tombol.

const KODE := """shader_type canvas_item;
void fragment(){
 vec2 p=(UV-0.5)*2.0;
 COLOR=vec4(0.0,0.0,0.0,smoothstep(0.65,1.45,length(p))*0.45);}"""


func _ready() -> void:
	layer = 0
	var kotak := ColorRect.new()
	kotak.set_anchors_preset(Control.PRESET_FULL_RECT)
	kotak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := Shader.new()
	s.code = KODE
	var bahan := ShaderMaterial.new()
	bahan.shader = s
	kotak.material = bahan
	add_child(kotak)
