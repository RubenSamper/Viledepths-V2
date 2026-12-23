extends Node
# Autoprueba: mercader, altar, dones, cofre, ocultar/ver, cerrar con E y cambiar cartas
var cuadro := 0

func _tecla(j, k):
	var e = InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	j._unhandled_input(e)

func _ver(j, nombre):
	print(nombre, ": modo=", j.modo, " cartas=", j.cartas.size(), " titulo=", j.cartas_titulo)

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if cuadro == 2:
		j.nueva_partida(0, 4321)
		j.P.ash = 5000
	match cuadro:
		10: j.botin.tienda()
		15:
			_ver(j, "TIENDA")
			for i in j.cartas.size():
				if not j.cartas[i].x and j.cartas[i].i.begins_with("w_"):
					j._elegir(i)
					break
		20:
			_ver(j, "ARMA DE TIENDA")
			j._elegir(0)
		25:
			_ver(j, "VUELVE A LA TIENDA")
			_tecla(j, j.TECLAS.use)
		30:
			_ver(j, "CERRADA CON E")
			j.botin.altar()
		35:
			_ver(j, "ALTAR")
			_tecla(j, j.TECLAS.use)
		40:
			j.P.lvQ = 1
		45:
			_ver(j, "DONES")
			_tecla(j, KEY_T)
		50:
			_ver(j, "CAMBIADOS, quedan %d" % j.botin.cambios_quedan())
			_tecla(j, KEY_V)
		55:
			_ver(j, "OCULTOS")
			_tecla(j, KEY_V)
		60:
			_ver(j, "DE VUELTA")
			j._elegir(0)
		65:
			_ver(j, "ELEGIDO")
			j.botin.carta_equipo(j.botin.tirar_equipo(true))
		70:
			_ver(j, "EQUIPO")
			j._elegir(j.cartas.size() - 1)
			j.botin.altar_sangre()
		75:
			_ver(j, "ALTAR DE SANGRE")
			_tecla(j, KEY_ESCAPE)
		80:
			_ver(j, "FIN")
			print("PRUEBA TERMINADA")
			set_process(false)
