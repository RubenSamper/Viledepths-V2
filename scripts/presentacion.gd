extends CanvasLayer
# La presentación tras el logo de Godot: el sello del juego, el título y la firma. Se salta con cualquier tecla.
const DURA := 6.2
const SALIDA := 0.9

var j
var t := 0.0
var lienzo := Control.new()
var icono: Texture2D
var brasas := []
var _sonidos := [[0.5, "dark"], [1.9, "boom"], [3.5, "holy"]]

func _init(juego):
	j = juego
	layer = 30

func _ready():
	icono = load("res://icon.svg")
	for i in 90:
		brasas.append([randf(), randf(), randf_range(0.03, 0.12), randf_range(1.0, 3.0), randf() * TAU])
	lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	lienzo.mouse_filter = Control.MOUSE_FILTER_STOP
	lienzo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	lienzo.draw.connect(_pintar)
	add_child(lienzo)

func _process(dt):
	t += minf(dt, 0.05)
	if not _sonidos.is_empty() and t >= _sonidos[0][0]:
		Snd.sfx(_sonidos.pop_front()[1])
	if t >= DURA:
		queue_free()
		return
	lienzo.queue_redraw()

func _input(ev):
	var pulsado: bool = (ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton) and ev.pressed
	if pulsado and t > 0.3 and t < DURA - SALIDA:
		t = DURA - SALIDA
		_sonidos.clear()
	if ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton:
		get_viewport().set_input_as_handled()

static func _tramo(x: float, a: float, b: float) -> float:
	return smoothstep(0.0, 1.0, clampf((x - a) / (b - a), 0.0, 1.0))

func _centrado(texto: String, y: float, tam: int, c: Color, fuente: Font):
	var W := lienzo.size.x
	lienzo.draw_string(fuente, Vector2(0, y), texto, HORIZONTAL_ALIGNMENT_CENTER, W, tam, c)

func _pintar():
	var W := lienzo.size.x
	var H := lienzo.size.y
	var k := H / 720.0
	var todo := 1.0 - _tramo(t, DURA - SALIDA, DURA)
	lienzo.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.015, 0.012, todo))
	var centro := Vector2(W / 2, H * 0.38)
	var luz := _tramo(t, 0.4, 2.0) * todo
	# resplandor detrás del sello, que late
	var late := 1.0 + 0.04 * sin(t * 3.0)
	for i in 24:
		var r := (330.0 - i * 12.0) * k * late
		lienzo.draw_circle(centro, r, Color(1.0, 0.45, 0.1, 0.009 * luz))
	for b in brasas:
		var y: float = fposmod(b[1] - t * b[2], 1.0)
		var x: float = b[0] * W + sin(t * 1.3 + b[4]) * 18.0 * k
		lienzo.draw_circle(Vector2(x, y * H), b[3] * k, Color(1.0, 0.62, 0.22, 0.55 * luz * y))
	var lado := 250.0 * k * (1.16 - 0.16 * _tramo(t, 0.5, 2.6))
	lienzo.draw_texture_rect(icono, Rect2(centro - Vector2.ONE * lado / 2, Vector2.ONE * lado), false, Color(1, 1, 1, _tramo(t, 0.5, 1.7) * todo))
	# destello al aparecer el título
	var destello := maxf(0.0, 1.0 - absf(t - 1.95) / 0.3)
	lienzo.draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.75, 0.45, 0.16 * destello * todo))
	var titulo: Font = j.hud.titulo
	var nombre := "VILEDEPTHS"
	var tam := int(86 * k)
	var hueco := 12.0 * k
	var anchos := []
	var total := -hueco
	for ch in nombre:
		var a := titulo.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		anchos.append(a)
		total += a + hueco
	var x := (W - total) / 2
	for i in nombre.length():
		var a := _tramo(t, 1.9 + i * 0.07, 2.4 + i * 0.07)
		lienzo.draw_string(titulo, Vector2(x, H * 0.70 + (1.0 - a) * 16.0 * k), nombre[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0.96, 0.88, 0.7, a * todo))
		x += anchos[i] + hueco
	var raya := total / 2 * _tramo(t, 2.7, 3.6)
	lienzo.draw_line(Vector2(W / 2 - raya, H * 0.745), Vector2(W / 2 + raya, H * 0.745), Color(0.85, 0.66, 0.32, 0.8 * todo), 2.0)
	_centrado("Un juego de Rubén Samper", H * 0.81, int(24 * k), Color(0.85, 0.8, 0.69, _tramo(t, 3.4, 4.3) * todo), titulo)
