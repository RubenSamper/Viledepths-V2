extends Node
# Autoprueba: abrir y ejecutar prueba.tscn. Recorre todas las clases y plantas, hace aparecer enemigos y sale.
var paso := 0
var cuadro := 0
var clase := 0

func _ready():
	var salida := []
	for f in range(1, 10):
		var g = Gen.generar(12345, f)
		salida.append("MAPA %d %d %d %d %d %s" % [f, g.W, g.H, g.rooms.size(), g.traps.size(), g.nombre])
	print("\n".join(salida))

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if cuadro == 2:
		j.nueva_partida(clase, 12345)
		j._cargar_planta([1, 3, 5, 6, 9][clase])
		for i in D.ET.size():
			var p = j._lugar(j.F.rooms[0])
			j._crear(i, p.x, p.y, 0, 0)
	if cuadro > 2 and j.modo == "play" and not j.P.down:
		j.P.hp = j.S.hp
		if cuadro % 20 == 0:
			for e in j.enemigos.values():
				j._golpear(e, 5, j.P.w[0], 2, false)
			j._atacar(j.P.w[j.P.cur], D.WP[j.P.w[j.P.cur].b])
			j._habilidad()
	if j.modo == "cartas":
		j._elegir(0)
	if cuadro == 200:
		print("CLASE %d OK: enemigos vivos %d, fps %d" % [clase, j.enemigos.size(), Engine.get_frames_per_second()])
		clase += 1
		cuadro = 0
		if clase == 5:
			print("PRUEBA TERMINADA")
			set_process(false)
