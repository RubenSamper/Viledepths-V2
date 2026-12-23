extends Node
# Autoprueba: abre el mapa y el panel en varias plantas y clases
var cuadro := 0

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if cuadro == 2:
		j.nueva_partida(2, 12345)
		for k in D.BOONS.keys().slice(0, 8):
			j.P.boons[k] = 1
		j._recalc()
		j.P.eq[0] = j.botin.tirar_equipo(true)
		j.P.eq[1] = j.botin.tirar_equipo(false)
	if cuadro == 5:
		j.ver_mapa = true
		for r in j.F.rooms:
			j.vistas[r.id] = true
	if cuadro == 20:
		print("MAPA dibujado, planta ", j.planta)
		j.ver_mapa = false
		j.alternar_panel()
	if cuadro in [30, 40, 50]:
		j.hud.pestana = (cuadro - 20) / 10
	if cuadro == 55:
		print("grupo sin compañeros, pestañas ", j.hud.PANEL_C.PESTANAS)
		j.hud.pestana = 4
	if cuadro == 58:
		j.companeros = [{"nombre": "Ana", "cls": 0, "lv": 4, "w": j.P.w, "cur": 0, "eq": j.P.eq, "boons": j.P.boons},
			{"nombre": "Luis", "cls": 4, "lv": 2, "w": j.P.w, "cur": 1, "eq": [null, null, null, null, null, null, null, null, null], "boons": {}}]
	if cuadro == 60:
		j.alternar_panel()
		j.alternar_panel()
		print("PANEL dibujado, pestaña ", j.hud.pestana)
		print("PRUEBA TERMINADA")
		set_process(false)
