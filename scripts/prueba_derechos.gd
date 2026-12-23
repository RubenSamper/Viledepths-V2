extends Node
# Autoprueba: clic derecho de cada hechizo
const LISTA := ["fuego", "hielo", "rayo", "baculo", "grimorio", "calaveras", "drenar", "hueso", "vacio", "colonia", "luz", "geoda"]
var cuadro := 0
var i := 0
var paso := 0

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if cuadro == 2:
		j.nueva_partida(0, 12345)
	if cuadro < 10 or i >= LISTA.size():
		return
	if j.modo == "cartas":
		j._elegir(0)
	j.modo = "play"
	j.P.hp = j.S.hp * 0.5
	paso += 1
	var b: String = LISTA[i]
	var W = j.P.w[j.P.cur]
	if paso == 1:
		j.P.w[j.P.cur] = {"b": b, "r": 0, "lvl": 1, "a": []}
		j._montar_arma()
		j.P.cd = 0
		j.P.altCd = 0
		j.P.atk = null
		j.P.swap = 0
	elif paso == 3:
		# un enemigo delante para los que necesitan objetivo
		var f = j._adelante()
		j.enemigos.values().map(func(e): e.m.queue_free())
		j.enemigos.clear()
		var e = j._crear(0, j.P.x + f.x * 4, j.P.z + f.z * 4, 0, 0)
		e.st = j.MOVE
		e.hp = 99999.0
		# vacío y colonia: primero el ataque principal
		if b == "vacio" or b == "colonia":
			j.P.mp = j.S.mp
			j._atacar(W, D.WP[b])
	elif paso == 40:
		j.P.mp = j.S.mp
		j.P.cd = 0
		j.P.altCd = 0
		j.P.atk = null
		var mp: float = j.P.mp
		if b == "geoda":
			j.armas.clic_derecho(W, D.WP[b])
		else:
			j.armas.hechizo(W, D.WP[b])
		print(b, ": maná ", roundi(mp - j.P.mp), ", recarga ", snappedf(j.P.altCd, 0.1), ", daño hecho ", roundi(99999.0 - j.enemigos.values()[0].hp) if j.enemigos.size() else -1)
		paso = 0
		i += 1
		if i == LISTA.size():
			print("PRUEBA TERMINADA")
