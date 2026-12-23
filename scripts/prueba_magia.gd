extends Node
# Autoprueba: recorre los hechizos, los lanza y cuenta las partículas de las manos
var cuadro := 0
var i := 0
var paso := 0
const BASTONES := ["fuego", "hielo", "rayo", "luz", "vacio", "drenar", "calaveras", "baculo", "grimorio", "espada"]

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if cuadro == 2:
		j.nueva_partida(2, 12345)
	if cuadro < 10 or i >= BASTONES.size():
		return
	if j.modo == "cartas":
		j._elegir(0)
	j.modo = "play"
	j.P.hp = j.S.hp
	paso += 1
	var b: String = BASTONES[i]
	if paso == 1:
		j.P.w[j.P.cur] = {"b": b, "r": 0, "lvl": 1, "a": []}
		j._montar_arma()
	if paso == 90:
		print(b, ": partículas en las manos ", j.manos.magia.vivas.size())
		j.P.cd = 0
		j.P.mp = j.S.mp
		j._atacar(j.P.w[j.P.cur], D.WP[b])
	if paso == 92:
		print("  al lanzar ", j.manos.magia.vivas.size())
	if paso == 100 and b == "calaveras":
		var v = 0
		for g in j.manos.craneos:
			v += g.filter(func(n): return n.visible and n.mesh != null and n.transform.origin.is_finite()).size()
		print("  calaveras a la vista ", v, ", foco ", j.manos.foco.visible)
	if paso == 125:
		paso = 0
		i += 1
		if i == BASTONES.size():
			const Efk = preload("res://scripts/efk.gd")
			for n in Efk.ESCALA:
				j.efectos.efk(n, Vector3(j.P.x, 0.05, j.P.z))
				print("efecto ", n, ": ", Efk._efecto(n) != null)
			print("PRUEBA TERMINADA")
