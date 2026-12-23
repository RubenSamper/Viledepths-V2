extends Node
# Recorre las pantallas de la interfaz; con ventana guarda capturas en res://registro/capturas
var f := 0
var paso := 0
var pasos := []

func _ready():
	DirAccess.make_dir_recursive_absolute("res://registro/capturas")

func _clic_texto(j, donde: Vector2):
	var e = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = donde * j.hud.s
	j._unhandled_input(e)

func _tecla(j, k: int):
	var e = InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	j._unhandled_input(e)

func _foto(n: String):
	print("pantalla ", n, " modo=", get_parent().modo, " capa=", get_parent().hud.capa, " zonas=", get_parent().hud.zonas.size())
	if DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png("res://registro/capturas/ui_%s.png" % n)

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	f += 1
	if f % 30 != 0:
		return
	paso += 1
	match paso:
		1:
			_foto("1_titulo")
			j.hud.pantalla = "elegir"
		2:
			_foto("2_elegir")
			_clic_texto(j, Vector2(344, 90))
			print("clase elegida ", j.hud.clase)
		3:
			_foto("3_elegir_hereje")
			j.meta.d.erase("guia")
			_clic_texto(j, Vector2(140, 668))
		4:
			_foto("4_historia")
			_tecla(j, KEY_ENTER)
		5:
			_foto("5_ayuda")
			_tecla(j, KEY_ENTER)
		6:
			_foto("6_juego")
			j.enemigos.clear()
			_tecla(j, KEY_ESCAPE)
		7:
			_foto("7_pausa")
			j.opciones.menu()
		8:
			_foto("8_opciones")
			j.cerrar_cartas()
			j.modo = "fin"
		9:
			_foto("9_fin")
			j.modo = "menu"
			j.hud.pantalla = "titulo"
		10:
			_foto("10_titulo")
			j.menu_reliquias()
		11:
			_foto("11_reliquias")
			j.cerrar_cartas()
			j.menu_logros()
		12:
			_foto("12_logros")
			j.cerrar_cartas()
			j.opciones.menu()
			j.opciones.controles()
		13:
			_foto("13_teclas")
			j.opciones.restablecer()
			j.cerrar_cartas()
			j.hud.abrir("ayuda")
			j.hud.capa = "manual"
		14:
			_foto("14_manual")
			_tecla(j, KEY_ESCAPE)
			print("tras el manual modo=", j.modo)
			print("PRUEBA TERMINADA")
			set_process(false)
			if DisplayServer.get_name() != "headless":
				get_tree().quit()
