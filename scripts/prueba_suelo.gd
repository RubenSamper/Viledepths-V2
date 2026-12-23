extends Node
# Autoprueba: cofres que se abren con E, apoyarse sobre objetos sin rebote y dones de cada clase
var f := 0
var obj := {}
var cofre := {}
var ys := []

func _ready():
	process_priority = 100

func _tecla(j, k):
	var e = InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	j._unhandled_input(e)

func _buscar(j) -> bool:
	for s in 60:
		j.nueva_partida(0, 1000 + s)
		var c = {}
		var o = {}
		for r in j.F.rooms:
			for q in r.cols:
				if q.t == "chest" and c.is_empty():
					c = {"r": r, "c": q}
				if q.has("h") and q.h < 1.2 and q.h > 0.6 and o.is_empty():
					o = {"r": r, "c": q}
		if not c.is_empty() and not o.is_empty():
			cofre = c
			obj = o
			return true
	return false

func _tapa(j, id):
	for c in j.nivel.cofres:
		if c.id == id:
			return snappedf(c.tapa.rotation.x, 0.01)
	return "sin tapa"

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	f += 1
	if f == 2:
		print("encontrado ", _buscar(j))
	if f < 5:
		return
	j.enemigos.clear()
	if f == 5:
		j.P.x = cofre.c.x + 1.5
		j.P.z = cofre.c.z
	if f == 8:
		_tecla(j, j.TECLAS.use)
		print("tras E: modo=", j.modo, " título=", j.cartas_titulo, " tapa antes=", _tapa(j, cofre.r.id))
	if f == 90:
		print("tapa después=", _tapa(j, cofre.r.id))
		j.modo = "play"
		j.cartas = []
		j.P.x = obj.c.x
		j.P.z = obj.c.z
		j.P.y = 1.3
		j.P.vy = 0.0
		j.P.vx = 0.0
		j.P.vz = 0.0
		j.P.lvQ = 0
	if f > 110 and f <= 140:
		ys.append([snappedf(j.P.y, 0.001), snappedf(Vector2(j.P.x - obj.c.x, j.P.z - obj.c.z).length(), 0.01)])
	if f == 141:
		print("objeto ", obj.c.t, " ", obj.c.get("m", ""), " alto ", obj.c.h, " · encima: ", ys[0], " ... ", ys[-1], " apoyado=", j.P.apoyado)
		_tecla(j, j.TECLAS.jump)
		print("salto desde encima, vy=", j.P.vy)
	if f == 143:
		j.P.vy = 0.0
		j.P.y = obj.c.h
		j.P.x = obj.c.x + obj.c.r + 0.6
	if f == 200:
		print("al salir del objeto y=", snappedf(j.P.y, 0.001))
		# premio de sala
		for r in j.F.rooms:
			if r.kind in ["elite", "exit", "boss"]:
				j.botin.cofre_premio(r.id)
				print("premio ", r.kind, " tapa=", _tapa(j, r.id))
				break
		for cls in 5:
			j.nueva_partida(cls, 77)
			var mal := 0
			var propios := {}
			for n in 200:
				j.botin.cartas_dones()
				for k in j.cartas_extra.ofrecidos:
					if int(D.BOONS[k].c) == cls:
						propios[k] = true
					elif int(D.BOONS[k].c) != -1:
						mal += 1
				j.cartas = []
				j.modo = "play"
			print(D.CLS[cls].n, ": dones propios vistos ", propios.size(), ", de otra clase ", mal)
		print("PRUEBA TERMINADA")
		set_process(false)
