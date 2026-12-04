## Las misiones diarias y semanales (autoload «Misiones»). Pedidas por Matias el
## 2026-12-01: «misiones, como por ejemplo que al matar a 100 murcielagos te de 5
## diamantes [...] unas diarias que cambien cada 24 horas y otras semanales que
## cambien cada 7 dias». Eligio que cambien a las 00:00 del ordenador (las semanales,
## el lunes), tres de cada y que se cobren con «Reclamar».
##
## Cada mision es un .tres (Mision) en resources/misiones/diarias o semanales. De
## cada carpeta salen POR_TIPO, elegidas con una semilla sacada del periodo: todo el
## equipo tiene las mismas el mismo dia, como los pisos, que tambien son fijos.
##
## LAS ELEGIDAS SE GUARDAN al empezar el periodo y no se vuelven a calcular en cada
## arranque: con el lanzador se puede cambiar de version a mitad de dia, y una version
## con otras misiones cambiaria las del dia y tiraria el progreso. Solo se cambia la
## que falte (su .tres ya no esta), por la siguiente del mismo orden barajado.
##
## Lo que pasa en la partida lo cuenta ContadorMisiones, que crea Principal. Aqui solo
## se lleva la cuenta y se guarda, en su propio archivo (no en el de Coleccion: un
## archivo por unidad de trabajo).
extends Node

## Al llegar una al objetivo. Una sola vez por mision y periodo: el progreso solo
## sube y se corta en el objetivo.
signal completada(mision: Mision)
## Cualquier cambio: progreso, cobro o misiones nuevas.
signal cambiado

const TIPOS: Array[String] = ["diarias", "semanales"]
const POR_TIPO := 3
const ARCHIVO := "user://misiones.cfg"
const CARPETA := "res://resources/misiones"
const DIA := 86400
## Cada cuanto se mira si ha cambiado el dia con el juego abierto.
const CADA_CUANTO_MIRAR: float = 5.0
const ESPERA_GUARDAR: float = 1.0

## Tipo -> {id: Mision}, lo que hay en su carpeta.
var _catalogo: Dictionary = {}
## Tipo -> {"periodo": String, "elegidas": Array, "progreso": {id: int}, "cobradas": Array}
var _estado: Dictionary = {}
var _archivo: String = ARCHIVO
var _archivo_cambiado: bool = false
## Para las pruebas: una fecha fija en lugar del reloj ({} = el reloj).
var _fecha_prueba: Dictionary = {}
var _guardado: Timer
## La cuenta (Cuentas) de lo que hay en memoria, o 0 si es lo del .cfg. Se guarda
## siempre ahi, aunque ya haya entrado otra.
var _cuenta_cargada: int = 0


func _ready() -> void:
	# Tambien en la pausa: lo que se completa justo antes de pausar se guarda.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for tipo in TIPOS:
		var de_tipo := {}
		for ruta in _listar(CARPETA.path_join(tipo)):
			var mision := load(ruta) as Mision
			if mision != null:
				de_tipo[mision.id()] = mision
		_catalogo[tipo] = de_tipo
	_guardado = Timer.new()
	_guardado.one_shot = true
	_guardado.wait_time = ESPERA_GUARDAR
	_guardado.timeout.connect(guardar)
	add_child(_guardado)
	var mirar := Timer.new()
	mirar.wait_time = CADA_CUANTO_MIRAR
	mirar.timeout.connect(_al_dia_todas)
	add_child(mirar)
	mirar.start()
	Cuentas.va_a_cambiar.connect(_guardar_pendiente)
	Cuentas.cuenta_cambiada.connect(_cargar)
	_cargar()


# --- Lo que se consulta ------------------------------------------------------

func activas(tipo: String) -> Array[Mision]:
	_al_dia(tipo)
	var lista: Array[Mision] = []
	for id: String in _estado[tipo].elegidas:
		lista.append(_catalogo[tipo][id])
	return lista


func progreso(mision: Mision) -> int:
	var tipo := _tipo_de(mision)
	return int(_estado[tipo].progreso.get(mision.id(), 0)) if _estado.has(tipo) else 0


func completa(mision: Mision) -> bool:
	return progreso(mision) >= mision.objetivo


func cobrada(mision: Mision) -> bool:
	var tipo := _tipo_de(mision)
	return _estado.has(tipo) and _estado[tipo].cobradas.has(mision.id())


## Las completas sin cobrar, de los dos tipos (el numero del boton de la portada).
func por_reclamar() -> int:
	var cuantas := 0
	for tipo in TIPOS:
		for mision in activas(tipo):
			if completa(mision) and not cobrada(mision):
				cuantas += 1
	return cuantas


## «2026-12-01»: el dia, o en las semanales el lunes de esa semana.
func periodo(tipo: String) -> String:
	var hoy := _inicio_del_dia()
	if tipo == "semanales":
		var dia_semana: int = Time.get_datetime_dict_from_unix_time(hoy).weekday
		# weekday: 0 es domingo. El domingo es de la semana del lunes anterior.
		hoy -= ((dia_semana + 6) % 7) * DIA
	return Time.get_date_string_from_unix_time(hoy)


func segundos_para_cambio(tipo: String) -> int:
	var inicio := Time.get_unix_time_from_datetime_string(periodo(tipo))
	var dura := DIA * (7 if tipo == "semanales" else 1)
	return maxi(int(inicio) + dura - _ahora_unix(), 0)


# --- Lo que cambia -------------------------------------------------------------

## Lo que cuenta ContadorMisiones. En «matar», solo las que cuentan ese enemigo.
func contar(evento: StringName, cuanto: int = 1, tipo_enemigo: TipoEnemigo = null) -> void:
	if cuanto <= 0:
		return
	for tipo in TIPOS:
		for mision in activas(tipo):
			if mision.evento != evento:
				continue
			if evento == &"matar" and not mision.cuenta(tipo_enemigo):
				continue
			_poner(tipo, mision, progreso(mision) + cuanto)


## En las de «piso», el piso mas hondo al que se ha llegado (no se suma).
func llegar_a_piso(numero: int) -> void:
	for tipo in TIPOS:
		for mision in activas(tipo):
			if mision.evento == &"piso" and numero > progreso(mision):
				_poner(tipo, mision, numero)


## Cobra una completa. Se guarda al momento (las dos cosas: el dinero y que esta
## cobrada), para que cerrar el juego justo despues no la deje cobrar otra vez.
func reclamar(mision: Mision) -> bool:
	var tipo := _tipo_de(mision)
	if not _estado.has(tipo) or not _estado[tipo].elegidas.has(mision.id()):
		return false
	if not completa(mision) or cobrada(mision):
		return false
	_estado[tipo].cobradas.append(mision.id())
	Coleccion.ganar(mision.monedas, mision.diamantes)
	Coleccion.guardar()
	guardar()
	cambiado.emit()
	return true


# --- Pruebas y guardado --------------------------------------------------------

## Para las pruebas: lee y guarda en otro archivo, empezando de lo que haya alli.
func usar_archivo(ruta: String) -> void:
	_archivo = ruta
	_archivo_cambiado = true
	_cargar()


## Si una prueba ha cambiado el archivo: entonces cuenta aunque Principal no cuelgue
## de la raiz (ContadorMisiones).
func archivo_cambiado() -> bool:
	return _archivo_cambiado


## Para las pruebas: una fecha fija, como la de Time.get_datetime_dict_from_system().
## Con {} vuelve al reloj.
func usar_fecha(fecha: Dictionary) -> void:
	_fecha_prueba = fecha
	_al_dia_todas()


func guardar() -> void:
	if _cuenta_cargada != 0 and Cuentas.base() != null:
		_guardar_en_base(_cuenta_cargada)
	else:
		_guardar_en_archivo()


## La primera cuenta del ordenador se queda con las misiones del .cfg (ver
## Coleccion.importar_archivo).
func importar_archivo(cuenta: int) -> void:
	if not FileAccess.file_exists(_archivo):
		return
	_estado = _leer_archivo()
	_guardar_en_base(cuenta)


## Antes de cambiar de cuenta: lo que espera para guardarse es de la que se va.
func _guardar_pendiente() -> void:
	if not _guardado.is_stopped():
		_guardado.stop()
		guardar()


## Al cerrar la ventana, lo que espera su segundo para guardarse se guarda ya: si no,
## las monedas del ultimo enemigo se perderian (Sonido.salir cierra a los 0,2 s).
func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_CLOSE_REQUEST and _guardado != null:
		_guardar_pendiente()


func _guardar_en_archivo() -> void:
	var datos := ConfigFile.new()
	for tipo in TIPOS:
		var estado: Dictionary = _estado[tipo]
		datos.set_value(tipo, "periodo", estado.periodo)
		datos.set_value(tipo, "elegidas", estado.elegidas)
		datos.set_value(tipo, "progreso", estado.progreso)
		datos.set_value(tipo, "cobradas", estado.cobradas)
	datos.save(_archivo)


## Solo las elegidas, en su orden (el de las filas): el progreso de las demas ya no
## sirve para nada.
func _guardar_en_base(cuenta: int) -> void:
	var db: Object = Cuentas.base()
	db.query("BEGIN")
	db.query_with_bindings("DELETE FROM periodos WHERE cuenta = ?", [cuenta])
	db.query_with_bindings("DELETE FROM misiones WHERE cuenta = ?", [cuenta])
	for tipo in TIPOS:
		if not _estado.has(tipo):
			continue
		var estado: Dictionary = _estado[tipo]
		db.query_with_bindings("INSERT INTO periodos (cuenta, tipo, periodo) VALUES (?, ?, ?)",
			[cuenta, tipo, String(estado.periodo)])
		for id: Variant in estado.elegidas:
			db.query_with_bindings(
				"INSERT INTO misiones (cuenta, tipo, id, progreso, cobrada) VALUES (?, ?, ?, ?, ?)",
				[cuenta, tipo, String(id), int(estado.progreso.get(id, 0)), 1 if estado.cobradas.has(id) else 0])
	db.query("COMMIT")


func _cargar() -> void:
	_cuenta_cargada = 0 if _archivo_cambiado else Cuentas.actual()
	_estado = _leer_base(_cuenta_cargada) if _cuenta_cargada != 0 else _leer_archivo()
	_al_dia_todas()
	cambiado.emit()


func _leer_base(cuenta: int) -> Dictionary:
	var db: Object = Cuentas.base()
	var leido := {}
	for tipo in TIPOS:
		db.query_with_bindings("SELECT periodo FROM periodos WHERE cuenta = ? AND tipo = ?", [cuenta, tipo])
		var de_periodo := String(db.query_result[0].periodo) if not db.query_result.is_empty() else ""
		db.query_with_bindings(
			"SELECT id, progreso, cobrada FROM misiones WHERE cuenta = ? AND tipo = ? ORDER BY rowid", [cuenta, tipo])
		var elegidas: Array = []
		var progreso_guardado: Dictionary = {}
		var cobradas: Array = []
		for fila: Dictionary in db.query_result:
			var id := String(fila.id)
			elegidas.append(id)
			progreso_guardado[id] = int(fila.progreso)
			if int(fila.cobrada) != 0:
				cobradas.append(id)
		leido[tipo] = {"periodo": de_periodo, "elegidas": elegidas, "progreso": progreso_guardado, "cobradas": cobradas}
	return leido


func _leer_archivo() -> Dictionary:
	var datos := ConfigFile.new()
	datos.load(_archivo)
	var estado := {}
	for tipo in TIPOS:
		var elegidas: Array = []
		for id: Variant in datos.get_value(tipo, "elegidas", []):
			elegidas.append(String(id))
		var progreso_guardado: Dictionary = {}
		var leido: Variant = datos.get_value(tipo, "progreso", {})
		if leido is Dictionary:
			for id: Variant in leido:
				progreso_guardado[String(id)] = int(leido[id])
		var cobradas: Array = []
		for id: Variant in datos.get_value(tipo, "cobradas", []):
			cobradas.append(String(id))
		estado[tipo] = {"periodo": String(datos.get_value(tipo, "periodo", "")), "elegidas": elegidas,
			"progreso": progreso_guardado, "cobradas": cobradas}
	return estado


func _al_dia_todas() -> void:
	for tipo in TIPOS:
		_al_dia(tipo)


## Si ha cambiado el periodo, misiones nuevas y todo a cero (lo no cobrado se
## pierde, como en casi todos los juegos). Si no, que las elegidas existan.
func _al_dia(tipo: String) -> void:
	var ahora := periodo(tipo)
	var estado: Dictionary = _estado.get(tipo, {})
	if estado.get("periodo", "") != ahora:
		_estado[tipo] = {"periodo": ahora, "elegidas": _elegir(tipo, ahora, []), "progreso": {}, "cobradas": []}
		_guardar_luego()
		cambiado.emit()
		return
	var quedan: Array = estado.elegidas.filter(func(id: String) -> bool: return _catalogo[tipo].has(id))
	var faltan := mini(POR_TIPO, _catalogo[tipo].size())
	if quedan.size() != estado.elegidas.size() or quedan.size() < faltan:
		estado.elegidas = _elegir(tipo, ahora, quedan)
		_guardar_luego()
		cambiado.emit()


## Las que quedan, y hasta POR_TIPO las siguientes del orden barajado del periodo.
func _elegir(tipo: String, de_periodo: String, quedan: Array) -> Array:
	var elegidas := quedan.duplicate()
	for id in _barajado(tipo, de_periodo):
		if elegidas.size() >= POR_TIPO:
			break
		if not elegidas.has(id):
			elegidas.append(id)
	return elegidas


## Los ids de la carpeta, ordenados y barajados con la semilla del periodo.
func _barajado(tipo: String, de_periodo: String) -> Array:
	var ids: Array = _catalogo[tipo].keys()
	ids.sort()
	var azar := RandomNumberGenerator.new()
	azar.seed = hash("%s|%s" % [tipo, de_periodo])
	for i in range(ids.size() - 1, 0, -1):
		var j := azar.randi_range(0, i)
		var guarda: Variant = ids[i]
		ids[i] = ids[j]
		ids[j] = guarda
	return ids


func _poner(tipo: String, mision: Mision, valor: int) -> void:
	var antes := progreso(mision)
	var nuevo := mini(valor, mision.objetivo)
	if nuevo == antes:
		return
	_estado[tipo].progreso[mision.id()] = nuevo
	_guardar_luego()
	cambiado.emit()
	if antes < mision.objetivo and nuevo >= mision.objetivo:
		completada.emit(mision)


func _guardar_luego() -> void:
	if _guardado != null and _guardado.is_inside_tree() and _guardado.is_stopped():
		_guardado.start()


func _tipo_de(mision: Mision) -> String:
	return mision.resource_path.get_base_dir().get_file()


## La fecha y hora de ahora, en el reloj del ordenador (o la de la prueba), como
## segundos. Se tratan como si fueran UTC: solo se usan para restar entre ellas.
func _ahora_unix() -> int:
	var ahora := _fecha_prueba if not _fecha_prueba.is_empty() else Time.get_datetime_dict_from_system()
	return Time.get_unix_time_from_datetime_dict(ahora)


func _inicio_del_dia() -> int:
	return _ahora_unix() - posmod(_ahora_unix(), DIA)


## Como Coleccion._listar: en el juego exportado, DirAccess ve «x.tres.remap».
func _listar(carpeta: String) -> PackedStringArray:
	var rutas := PackedStringArray()
	var dir := DirAccess.open(carpeta)
	if dir == null:
		push_warning("No se ha podido abrir la carpeta %s" % carpeta)
		return rutas
	var nombres := dir.get_files()
	nombres.sort()
	for nombre in nombres:
		var limpio := nombre.trim_suffix(".remap")
		if limpio.get_extension().to_lower() == "tres":
			rutas.append(carpeta.path_join(limpio))
	return rutas
