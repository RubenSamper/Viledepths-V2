extends Node
# Autoprueba: recorre las 30 armas con todas las clases (reposo, ataque, clic derecho y bloqueo) y comprueba que las posturas son válidas
var cuadro := 0
var i := 0
var armas := []
var malas := []

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if cuadro == 2:
		armas = D.WP.keys()
		j.nueva_partida(0, 12345)
	if cuadro < 4 or i >= armas.size():
		return
	if j.modo == "cartas":
		j._elegir(0)
	j.modo = "play"
	j.P.hp = j.S.hp
	var f = (cuadro - 4) % 40
	if f == 0:
		j.P.cls = i % 5
		j.P.w[j.P.cur] = {"b": armas[i], "r": i % 4, "lvl": 1, "a": []}
		j._montar_arma()
	if f == 5 or f == 20:
		j.P.cd = 0
		j.P.mp = j.S.mp
		j.P.st = j.S.st
		j._atacar(j.P.w[j.P.cur], D.WP[armas[i]])
	if f == 32:
		j.P.block = 0.2
	for n in j.manos.get_children():
		if n.visible and not (n.transform.origin.is_finite() and n.transform.basis.x.is_finite()):
			malas.append(armas[i])
	if f == 39:
		var vis = j.manos.brazos.filter(func(b): return b.mano.visible).size()
		print(armas[i], " clase ", j.P.cls, ": arma ", j.manos.arma.mesh != null, ", foco ", j.manos.foco.visible, "/", j.manos.foco2.visible, ", brazos ", vis)
		i += 1
		if i == armas.size():
			print("posturas no válidas: ", malas.size())
			print("PRUEBA TERMINADA")
