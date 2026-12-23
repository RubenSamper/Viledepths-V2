extends Node
# Autoprueba de armas: cada una ataca y usa el clic derecho contra un grupo de enemigos
var lista := []
var i := -1
var cuadro := 0
var antes := 0.0

func _ready():
	lista = D.WP.keys()

func _vida_total(j) -> float:
	var v = 0.0
	for e in j.enemigos.values():
		v += e.hp
	return v

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if i < 0 or cuadro > 120:
		if i >= 0:
			print("ARMA %s: daño %d" % [lista[i], roundi(antes - _vida_total(j))])
		i += 1
		cuadro = 0
		if i >= lista.size():
			print("PRUEBA TERMINADA")
			set_process(false)
			return
		j.nueva_partida(D.WP[lista[i]].c, 12345)
		j.P.w[0] = {"b": lista[i], "r": 0, "lvl": 1}
		j._montar_arma()
		return
	j.modo = "play"
	j.P.hp = j.S.hp
	j.P.st = j.S.st
	j.P.mp = j.S.mp
	var W = j.P.w[0]
	var wd = D.WP[W.b]
	if cuadro == 2:
		j.P.yaw = 0.0
		for n in 4:
			var e = j._crear(0, j.P.x + (n - 1.5) * 0.8, j.P.z - 3.0, 0, 0)
			e.vida = 100000.0
			e.hp = e.vida
			j._estado(e, j.MOVE)
			e.cd = 99.0
		antes = _vida_total(j)
	if cuadro < 3:
		return
	for e in j.enemigos.values():
		e.st = j.STAG
		e.st_t = 0.0
	if cuadro % 30 == 3 and j.P.cd <= 0:
		j._atacar(W, wd)
	if cuadro % 40 == 20:
		j.P.altCd = 0.0
		if wd.get("alt", "") == "abanico":
			j.armas.abanico(W, wd)
		elif wd.get("alt", "") in ["cargado", "garfio"]:
			j.armas.cargando(0.5, W, wd, true)
		elif wd.has("alt"):
			j.armas.clic_derecho(W, wd)
		elif wd.t != "melee":
			j.armas.hechizo(W, wd)
	if cuadro % 40 == 25 and wd.get("alt", "") in ["cargado", "garfio"]:
		j.armas.cargando(0.1, W, wd, false)
