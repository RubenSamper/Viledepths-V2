extends Node
# Autoprueba: cada jefe pasa por sus tres fases, usa sus ataques y suelta la onda del mazazo
var cuadro := 0
var i := 0
var paso := 0
var e
var vistos := {}
var mazazo := false
var especiales := false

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
	j.P.down = false
	var k: String = D.J.BOSSK[i]
	paso += 1
	if paso == 1:
		j.enemigos.values().map(func(x): x.m.queue_free())
		j.enemigos.clear()
		j.ondas.clear()
		var f = j._adelante()
		var sala: int = j._sala_de(j.P.x, j.P.z)
		for t in D.ET.size():
			if D.ET[t].k == k:
				e = j._crear(t, j.P.x + f.x * 3, j.P.z + f.z * 3, 0, sala)
		vistos = {}
		mazazo = false
		especiales = false
		return
	vistos[e.st] = true
	# a ratos se le aleja para que tire de su patrón, y a ratos se le acerca para el mazazo
	if e.st == j.MOVE:
		var f = j._adelante()
		var lejos: float = 8.0 if (paso / 600) % 2 == 0 else 2.5
		e.x = j.P.x + f.x * lejos
		e.z = j.P.z + f.z * lejos
	if j.ondas.size() > 0:
		if j.ondas.any(func(o): return o.max == 15.0):
			mazazo = true
		if j.ondas.any(func(o): return o.max == 17.0):
			especiales = true
	# se le baja la vida para forzar la segunda y la tercera fase
	if paso == 400:
		e.hp = e.vida * 0.6
		j.ia._fase(e)
	if paso == 900:
		e.hp = e.vida * 0.3
		j.ia._fase(e)
	if paso >= 4800:
		var n := []
		for s in [["mazo", j.WIND], ["carga", j.RUSH], ["salvas", j.CAST], ["invoca", j.SUM], ["lluvia", j.RAIN]]:
			if vistos.has(s[1]):
				n.append(s[0])
		print(k, ": fase ", j.ia.d_(e).fase, ", ataques ", n, ", onda del mazazo ", mazazo, ", onda de fase 3 ", especiales, ", patrón ", e.T.pat)
		paso = 0
		i += 1
		if i == D.J.BOSSK.size():
			print("PRUEBA TERMINADA")
			set_process(false)
