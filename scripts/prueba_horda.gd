extends Node
# Autoprueba de la Horda: las 20 oleadas con un jugador inmortal que mata todo
var listo := false

func _process(_dt):
	var j = get_parent()
	if listo:
		return
	listo = true
	j.meta.guardar_disco = false
	j.modo_horda = true
	for semilla in [3, 4, 5]:
		j.nueva_partida(0, semilla)
		var F = j.F
		print("mapa %d: %s, trampas %d, puentes %d, montes %d, objetos %d" % [semilla, F.nombre, F.traps.size(), F.get_meta("puentes").size(), F.get_meta("montes").size(), F.rooms[0].cols.size()])
	var ultima := 0
	var maximo := 0
	for f in 40000:
		if j.modo == "fin":
			break
		if j.modo == "cartas":
			j._elegir(0)
			if j.modo == "cartas":
				j.cerrar_cartas()
		j.P.hp = j.S.hp
		j.P.down = false
		j._process(0.05)
		maximo = maxi(maximo, j.enemigos.size())
		if f % 20 == 0:
			for e in j.enemigos.values():
				e.st = j.MOVE if e.st == j.SPAWN else e.st
				j.ia.datos.erase(e.id)
				j._matar(e)
		if j.horda.h.w != ultima:
			ultima = j.horda.h.w
			print("oleada %d (planta %d, nivel %d)" % [ultima, j.planta, j.P.lv])
	print("fin: modo %s, oleada %d, máx enemigos %d" % [j.modo, j.horda.h.w, maximo])
	print("PRUEBA TERMINADA")
