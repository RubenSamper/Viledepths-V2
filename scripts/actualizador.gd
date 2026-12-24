extends Node
# Se actualiza solo desde las Releases de GitHub (como la versión de Electron). Solo en el juego instalado.
const REPO := "RubenSamper/Viledepths-V2"
const INTENTADA := "user://actualizado.txt"

var j
var version := ""
var etiqueta := ""        # versión nueva encontrada
var fichero := ""         # ya descargada, esperando a estar en el menú
var _http: HTTPRequest
var _texto: Label
var _tam := 0

func _init(juego):
	j = juego

func _ready():
	version = str(ProjectSettings.get_setting("application/config/version", ""))
	if version == "" or OS.has_feature("editor") or not (OS.get_name() in ["Linux", "Windows"]):
		set_process(false)
		return
	var capa := CanvasLayer.new()
	capa.layer = 20
	add_child(capa)
	_texto = Label.new()
	_texto.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_texto.offset_top = -30
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_texto)
	_pedir("https://api.github.com/repos/%s/releases/latest" % REPO, "", _respuesta)

func _pedir(url: String, destino: String, f: Callable):
	_http = HTTPRequest.new()
	_http.download_file = destino
	add_child(_http)
	_http.request_completed.connect(f)
	_http.request(url, ["User-Agent: Viledepths"])

# "v1.2.10" es más nueva que "1.2.9"
static func es_mas_nueva(a: String, b: String) -> bool:
	var x := a.trim_prefix("v").split(".")
	var y := b.trim_prefix("v").split(".")
	for i in maxi(x.size(), y.size()):
		var n := int(x[i]) if i < x.size() else 0
		var m := int(y[i]) if i < y.size() else 0
		if n != m:
			return n > m
	return false

static func nombre_paquete() -> String:
	return "Viledepths-windows-setup.exe" if OS.get_name() == "Windows" else "Viledepths-linux.tar.gz"

func _respuesta(resultado: int, codigo: int, _cab: PackedStringArray, cuerpo: PackedByteArray):
	_http.queue_free()
	_http = null
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200:
		return   # sin internet o sin versiones publicadas: se juega con la que hay
	var r = JSON.parse_string(cuerpo.get_string_from_utf8())
	if not (r is Dictionary) or not es_mas_nueva(str(r.get("tag_name", "")), version):
		return
	etiqueta = str(r.tag_name)
	# si ya se intentó con esta y seguimos en la vieja, no se entra en bucle
	if FileAccess.get_file_as_string(INTENTADA) == etiqueta:
		_texto.text = D.t("No se pudo instalar la versión %s: descárgala de GitHub") % etiqueta
		return
	for a in r.get("assets", []):
		var url := str(a.get("browser_download_url", ""))
		if a.get("name") == nombre_paquete() and url.begins_with("https://github.com/%s/" % REPO):
			_tam = int(a.get("size", 0))
			_pedir(url, "user://" + nombre_paquete(), _descargado)
			return

func _descargado(resultado: int, codigo: int, _cab: PackedStringArray, _cuerpo: PackedByteArray):
	_http.queue_free()
	_http = null
	var ruta := "user://" + nombre_paquete()
	var f := FileAccess.open(ruta, FileAccess.READ)
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200 or f == null or f.get_length() != _tam:
		_texto.text = D.t("No se pudo descargar la actualización")
		return
	fichero = ProjectSettings.globalize_path(ruta)

func _process(_dt: float):
	if _http and _tam > 0:
		_texto.text = D.t("Descargando la versión %s… %d %%") % [etiqueta, 100 * _http.get_downloaded_bytes() / _tam]
	if fichero == "":
		return
	if j.modo != "menu" or j.coop.red.on:
		_texto.text = D.t("Versión %s lista: se instalará al volver al menú") % etiqueta
		return
	_instalar()

func _instalar():
	var paquete := fichero
	fichero = ""
	_texto.text = D.t("Instalando la versión %s…") % etiqueta
	var marca := FileAccess.open(INTENTADA, FileAccess.WRITE)
	if marca:
		marca.store_string(etiqueta)
		marca.close()
	if OS.get_name() == "Windows":
		if OS.create_process(paquete, ["/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/CLOSEAPPLICATIONS"]) > 0:
			get_tree().quit()
			return
	elif OS.execute("tar", ["-xzf", paquete, "-C", OS.get_executable_path().get_base_dir(), "--unlink-first"]) == 0:
		OS.set_restart_on_exit(true, OS.get_cmdline_args())
		get_tree().quit()
		return
	_texto.text = D.t("No se pudo instalar la actualización")
