extends RefCounted
# Traducción al inglés: los textos se escriben en español y se traducen justo al dibujarlos.
# datos/en.json guarda cada frase (también las que llevan %d o %s) con su versión en inglés.
var idioma := ""     # "" = aún no elegido, "es" o "en"
var faltan := {}     # frases que no se han podido traducir (para las pruebas)
var _dic := {}
var _mayus := {}
var _patrones := []  # [literal, RegEx, huecos, traducción]
var _antes := []     # claves que van delante de algo («Juegas como »)
var _detras := []    # claves que van detrás (« se ha ido»)
var _cache := {}
var _hueco: RegEx
var _letras: RegEx
var _espanol: RegEx

func _init():
	_hueco = RegEx.create_from_string("%%|%\\+?(\\.\\d)?[sdf]")
	_letras = RegEx.create_from_string("\\p{L}")
	_espanol = RegEx.create_from_string("[áéíóúñ¿¡]|(?i)\\b(de|la|el|los|las|que|con|para|por|tu|tus|una|del|sin)\\b")
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://datos/en.json"))
	if not d is Dictionary:
		return
	_dic = d
	for k in _dic:
		var en: String = _dic[k]
		_mayus[k.to_upper()] = en.to_upper()
		if _hueco.search(k) != null:
			_patron(k, en)
		else:
			if k.ends_with(" "):
				_antes.append(k)
			if k.begins_with(" "):
				_detras.append(k)
	_patrones.sort_custom(func(a, b): return a[0] > b[0])
	_antes.sort_custom(func(a, b): return a.length() > b.length())
	_detras.sort_custom(func(a, b): return a.length() > b.length())

func _escapar(s: String) -> String:
	for c in ["\\", "^", "$", ".", "|", "?", "*", "+", "(", ")", "[", "]", "{", "}"]:
		s = s.replace(c, "\\" + c)
	return s

func _patron(k: String, en: String):
	var re := "(?s)^"
	var desde := 0
	var literal := ""
	var huecos := 0
	for m in _hueco.search_all(k):
		var trozo := k.substr(desde, m.get_start() - desde)
		literal += trozo
		re += _escapar(trozo)
		var h := m.get_string()
		if h == "%%":
			re += "%"
		else:
			huecos += 1
			re += "([+\\-−]?\\d+)" if h.ends_with("d") else ("([+\\-−]?[\\d.,]+)" if h.ends_with("f") else "(.+?)")
		desde = m.get_end()
	literal += k.substr(desde)
	re += _escapar(k.substr(desde)) + "$"
	if huecos == 0:
		_dic[k.replace("%%", "%")] = en.replace("%%", "%")
		return
	if _letras.search_all(literal).size() < 2:
		return
	_patrones.append([literal.length(), RegEx.create_from_string(re), huecos, en])

func t(s: String) -> String:
	if idioma != "en" or s.is_empty():
		return s
	if _cache.has(s):
		return _cache[s]
	var r := _traducir(s)
	if r == s and not _dic.has(s) and _espanol.search(s) != null:
		faltan[s] = true
	if _cache.size() > 4000:
		_cache.clear()
	_cache[s] = r
	return r

func _traducir(s: String) -> String:
	if _dic.has(s):
		return _dic[s]
	if _letras.search(s) == null:
		return s
	for p in _patrones:
		var m: RegExMatch = p[1].search(s)
		if m == null:
			continue
		var sal := ""
		var desde := 0
		var n := 0
		var en: String = p[3]
		for h in _hueco.search_all(en):
			sal += en.substr(desde, h.get_start() - desde)
			if h.get_string() == "%%":
				sal += "%"
			else:
				n += 1
				sal += t(m.get_string(n))
			desde = h.get_end()
		return sal + en.substr(desde)
	for sep in ["\n", "·"]:
		if s.contains(sep):
			return sep.join(Array(s.split(sep)).map(_con_margenes))
	for k in _antes:
		if s.begins_with(k) and s.length() > k.length():
			return _dic[k] + t(s.substr(k.length()))
	for k in _detras:
		if s.ends_with(k) and s.length() > k.length():
			return t(s.left(s.length() - k.length())) + _dic[k]
	for sep in [". ", ": "]:
		var i := s.find(sep)
		if i > 0 and i + 2 < s.length():
			var a := s.left(i)
			var b := s.substr(i + 2)
			var ta := t(a + sep[0])
			if ta == a + sep[0]:
				ta = t(a) + sep[0]
			return ta + " " + t(b)
	if s != s.strip_edges():
		return _con_margenes(s)
	if _mayus.has(s):
		return _mayus[s]
	return s

func _con_margenes(s: String) -> String:
	var nucleo := s.strip_edges()
	if nucleo.is_empty() or nucleo == s:
		return t(s) if not nucleo.is_empty() else s
	var i := s.find(nucleo)
	return s.left(i) + t(nucleo) + s.substr(i + nucleo.length())
