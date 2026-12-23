extends Node
# Autoprueba: opciones, cambio de teclas, «Probar armas» (sin morir ni guardar) y mando
var cuadro := 0
var huesos := 0

func _tecla(k: int):
	var e = InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	get_parent()._unhandled_input(e)

func _boton(b: int):
	var e = InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = true
	get_parent()._unhandled_input(e)

func _process(_dt):
	var j = get_parent()
	cuadro += 1
	if cuadro == 2:
		j.meta.guardar_disco = false
		huesos = j.meta.d.bones
		_tecla(KEY_O)
		print("opciones: modo ", j.modo, ", cartas ", j.cartas.size())
		var v = j.opciones.volumen
		j._elegir(0)
		print("volumen ", v, " -> ", j.opciones.volumen)
		j._elegir(3)
		j._elegir(0)
		_tecla(KEY_Z)
		print("avanzar ahora en Z: ", j.TECLAS.fwd == KEY_Z)
		_tecla(KEY_ESCAPE)
		print("cerrado: modo ", j.modo)
	if cuadro == 5:
		_tecla(KEY_P)
		_tecla(KEY_1)
		print("práctica: ", j.opciones.activa, ", armería ", j.cartas.size())
		j._elegir(7)
		print("arma elegida ", j.P.w[j.P.cur].b, ", modo ", j.modo)
	if cuadro == 90:
		var hp = j.P.hp
		j.P.inv = 0
		j._herir(99999, null, true)
		print("sin morir: ", j.P.hp == j.S.hp and not j.P.down)
		j.meta.d.bones += 500
		j.modo = "menu"
	if cuadro == 93:
		print("al salir: práctica ", j.opciones.activa, ", huesos intactos ", j.meta.d.bones == huesos)
		_boton(JOY_BUTTON_DPAD_RIGHT)
		_boton(JOY_BUTTON_A)
		print("mando en título: modo ", j.modo, ", clase ", j.P.cls)
	if cuadro == 96:
		_boton(JOY_BUTTON_A)
		print("saltar con mando: ", j.P.y > 0)
		_boton(JOY_BUTTON_BACK)
		print("mapa con mando: ", j.ver_mapa)
		_boton(JOY_BUTTON_START)
		print("pausa con mando: ", j.modo)
		print("PRUEBA TERMINADA")
