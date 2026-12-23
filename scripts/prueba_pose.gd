extends Node
# Autoprueba: la electricidad es un chorro continuo que dura hasta quedarse sin maná
var cuadro := 0
var golpes := 0
var e

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if cuadro == 2:
		j.nueva_partida(0, 12345)
	if cuadro < 10:
		return
	if j.modo == "cartas":
		j._elegir(0)
	j.modo = "play"
	j.P.hp = j.S.hp
	var W = j.P.w[j.P.cur]
	if cuadro == 10:
		j.P.w[j.P.cur] = {"b": "rayo", "r": 0, "lvl": 1, "a": []}
		j._montar_arma()
		j.P.mp = j.S.mp
		var f = j._adelante()
		j.enemigos.values().map(func(x): x.m.queue_free())
		j.enemigos.clear()
		e = j._crear(0, j.P.x + f.x * 4, j.P.z + f.z * 4, 0, 0)
		e.st = j.MOVE
		e.hp = 99999.0
		print("maná inicial ", roundi(j.P.mp))
		return
	W = j.P.w[j.P.cur]
	e.x = j.P.x + j._adelante().x * 4
	e.z = j.P.z + j._adelante().z * 4
	e.st = j.MOVE
	if j.P.cd <= 0 and j.P.swap <= 0:
		var mp: float = j.P.mp
		j._atacar(W, D.WP.rayo)
		if j.P.mp < mp:
			golpes += 1
		elif mp < D.WP.rayo.mana:
			print("sin maná tras ", golpes, " descargas, daño ", roundi(99999.0 - e.hp), ", combo ", j.P.combo)
			print("PRUEBA TERMINADA")
			set_process(false)
