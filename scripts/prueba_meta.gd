extends Node
# Autoprueba de guardado, reliquias, logros y final (usa archivos aparte: no toca tu progreso)
var listo := false

func _process(_dt):
	var j = get_parent()
	if listo:
		return
	listo = true
	j.meta.archivo = "user://prueba_meta.dat"
	j.meta.partida = "user://prueba_partida.dat"
	j.meta.d = {"bones": 100000, "up": {}, "best": 0, "wins": 0, "dmax": 0, "logros": {}, "cf": {}, "compras": 0}
	j.nueva_partida(0, 777)
	var antes = [j.S.hp, j.S.dmg, j.vidas, j.S.fl]
	var compradas := 0
	for k in D.META:
		while j.meta.comprar(k):
			compradas += 1
	j.nueva_partida(0, 777)
	print("reliquias compradas %d; vida %d->%d, daño %.2f->%.2f, vidas %d->%d, frascos %d->%d, ceniza inicial %d" % [compradas, antes[0], j.S.hp, antes[1], j.S.dmg, antes[2], j.vidas, antes[3], j.S.fl, j.P.ash])
	j._cargar_planta(4)
	j.P.lv = 12
	j.P.w[0] = {"b": "maza", "r": 3, "lvl": 7, "a": ["fuego"]}
	j.P.boons = {"vigor": 2}
	j.limpias[1] = true
	j.P.abiertos[1] = true
	j._recalc()
	j.meta.guardar()
	j.nueva_partida(0, 777)
	j._cargar_planta(4)
	j.P.lv = 12
	j.P.w[0] = {"b": "maza", "r": 3, "lvl": 7, "a": ["fuego"]}
	j.limpias[1] = true
	j.meta.guardar()
	j.P = {}
	j.planta = 1
	var ok = j.meta.continuar()
	print("continuar %s: clase %d planta %d nivel %d arma %s +%d limpias %s" % [ok, j.P.cls, j.planta, j.P.lv, j.P.w[0].b, j.P.w[0].lvl, j.limpias.keys()])
	for i in 5:
		j.meta.reloj = 0
		j.meta.tick(0.1)
	print("logros: ", j.meta.d.logros.keys())
	j.planta = 9
	j._victoria()
	print("victoria: modo %s, dificultad máx %d" % [j.modo, j.meta.dificultad_max()])
	j._elegir(1)
	print("tras terminar: modo %s, hay partida %s, huesos %d" % [j.modo, j.meta.hay_partida(), j.meta.d.bones])
	j.menu_reliquias()
	j.cerrar_cartas()
	j.menu_logros()
	j.cerrar_cartas()
	print("menús: modo ", j.modo)
	DirAccess.remove_absolute(j.meta.archivo)
	print("PRUEBA TERMINADA")
