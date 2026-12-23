extends RefCounted
# Efectos de Effekseer (muestras CC0 de Effekseer 1.80, ver efectos_efk/LEEME.txt).
# Si el plugin no está cargado o el efecto no abre, no pasa nada.
const CARPETA := "res://efectos_efk/"
# tamaño de cada efecto en el mundo: aquí se agranda o se encoge
const ESCALA := {"fuego": 0.35, "hielo": 0.3, "rayo": 0.3, "luz": 0.25, "santo": 0.3, "oscuro": 0.25, "meteoro": 0.35, "escudo": 0.25, "vacio": 0.3}
# proyectil -> efecto al chocar
const IMPACTO := {"fuego": "fuego", "hielo": "hielo", "calaveras": "oscuro"}
const MAX_VIVOS := 24

static var _cache := {}
static var _vivos := []

static func _efecto(nombre: String):
	if _cache.has(nombre):
		return _cache[nombre]
	var e = null
	var ruta := CARPETA + nombre + ".efkefc"
	if ClassDB.class_exists("EffekseerEmitter3D"):
		if ResourceLoader.exists(ruta):
			e = load(ruta)
		elif FileAccess.file_exists(ruta):
			e = ClassDB.instantiate("EffekseerEffect")
			e.call("import", ruta, true)
	_cache[nombre] = e
	return e

static func poner(padre: Node3D, nombre: String, pos: Vector3, escala := 1.0):
	var e = _efecto(nombre)
	if e == null:
		return null
	_vivos = _vivos.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())
	if _vivos.size() >= MAX_VIVOS:
		return null
	var n: Node3D = ClassDB.instantiate("EffekseerEmitter3D")
	n.set("effect", e)
	n.position = pos
	n.scale = Vector3.ONE * float(ESCALA.get(nombre, 0.3)) * escala
	padre.add_child(n)
	n.connect("finished", n.queue_free)
	# por si algún efecto no avisa al terminar
	padre.get_tree().create_timer(5.0).timeout.connect(func():
		if is_instance_valid(n):
			n.queue_free())
	n.call("play")
	_vivos.append(n)
	return n
