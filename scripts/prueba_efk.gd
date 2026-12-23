extends Node
# Autoprueba: comprueba que el plugin de Effekseer carga en esta versión de Godot
var f := 0

func _ready():
	if not ClassDB.class_exists("EffekseerEmitter3D"):
		print("carga manual: ", GDExtensionManager.load_extension("res://addons/effekseer/effekseer.gdextension"))

func _process(_dt):
	f += 1
	if f != 10:
		return
	for c in ["EffekseerSystem", "EffekseerEffect", "EffekseerEmitter3D"]:
		print(c, ": ", ClassDB.class_exists(c))
	if ClassDB.class_exists("EffekseerEmitter3D"):
		var e = ClassDB.instantiate("EffekseerEmitter3D")
		add_child(e)
		print("emisor creado: ", e != null)
	print("PRUEBA TERMINADA")
	set_process(false)
