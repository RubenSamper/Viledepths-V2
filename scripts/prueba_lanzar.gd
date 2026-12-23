extends Node
# Lanza con cada arma arrojadiza y comprueba que lo que vuela es el objeto y que avanza.
const CASOS := [["cuchillos", 1], ["cuchillos", 2], ["arrojadiza", 1], ["arrojadiza", 2], ["jabalinas", 1], ["lanza", 2], ["geoda", 1], ["ballesta", 1], ["disco", 1], ["disco", 2], ["hueso", 1], ["calaveras", 1], ["hielo", 1], ["grimorio", 1]]
var i := 0
var f := 0
var cuadro := 0
var visto := ""

func _ready():
	Engine.max_fps = 60

func _boton(b: int, on: bool):
	var e = InputEventMouseButton.new()
	e.button_index = b
	e.pressed = on
	Input.parse_input_event(e)

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if cuadro == 2:
		j.nueva_partida(0, 12345)
	if cuadro < 60 or i >= CASOS.size():
		return
	j.modo = "play"
	var b = CASOS[i][0]
	var boton = CASOS[i][1]
	if f == 0:
		j.armas.limpiar()
		for p in j.proys:
			p.m.queue_free()
		j.proys.clear()
		j.P.w[j.P.cur] = {"b": b, "r": 1, "lvl": 1, "a": []}
		j.P.atk = null
		j.P.carga = null
		j._montar_arma()
		visto = ""
	if f == 2:
		j.P.cd = 0.0
		j.P.altCd = 0.0
		j.P.swap = 0.0
		j.P.mp = j.S.mp
		j.P.st = j.S.st
		_boton(boton, true)
	if f == 8:
		_boton(boton, false)
	for p in j.proys:
		if visto == "" and p.own == "yo":
			visto = "%s, %d piezas" % ["OBJETO" if p.objeto else "bola", p.m.get_child_count()]
	if visto == "" and not j.armas.discos.is_empty():
		visto = "DISCO, %d piezas" % j.armas.discos[0].m.get_child_count()
	f += 1
	if f == 90:
		print("%-11s boton %d: %s" % [b, boton, visto if visto != "" else "NADA"])
		f = 0
		i += 1
		if i == CASOS.size():
			for k in ["flecha", "dardo", "orbe"]:
				j._proyectil("foe", Vector3(j.P.x, 3, j.P.z), Vector3(8, 0, 0), 0.0, {"k": k})
				var p = j.proys.back()
				print("enemigo %-6s: %s" % [k, "OBJETO" if p.objeto else "bola"])
			print("PRUEBA TERMINADA")
