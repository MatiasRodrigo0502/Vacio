## Las cuentas de los jugadores de este ordenador, en una base SQLite (user://vacio.db).
## En Windows y Linux (Matias, 2026-12-04: «hazlo solo para Windows», y luego «añade
## esto en la version de Linux»): en los demas sistemas no hay complemento,
## disponible() es falso y Coleccion y Misiones siguen con
## sus .cfg de siempre.
##
## Una cuenta es un nick y una contrasena, y lleva todo lo suyo: partidas, dinero,
## skins, armas y misiones. Va antes que Coleccion y Misiones en la lista de autoloads:
## al arrancar, ellas ya tienen que saber quien ha entrado para cargar lo suyo.
##
## La clase SQLite no se nombra como tipo en ningun sitio (Object y
## ClassDB.instantiate): donde no existe, un script que la nombrara no compilaria.
extends Node

## Al entrar en una cuenta o salir de ella. Coleccion y Misiones guardan lo de la
## anterior y cargan lo de la nueva.
signal cuenta_cambiada
## Justo antes de cambiar de cuenta: lo que Coleccion y Misiones tengan sin guardar es
## de la que se va, y se guarda ahi (ganar algo y cambiar de cuenta en el mismo
## momento no se lo puede llevar la otra).
signal va_a_cambiar

const BASE := "user://vacio.db"
const AJUSTES := "user://ajustes.cfg"
const LARGO_NICK := 16
const MINIMO_CONTRASENA := 4
## Vueltas de SHA-256 sobre la contrasena. Godot no trae bcrypt: repetir el resumen
## hace que probar contrasenas a ciegas contra una base copiada cueste mas.
const VUELTAS := 10000
## Para cambiar las tablas en otra version sin perder lo guardado.
const VERSION_BASE := 1

const TABLAS: Array[String] = [
	"CREATE TABLE IF NOT EXISTS cuentas (id INTEGER PRIMARY KEY, nombre TEXT NOT NULL UNIQUE COLLATE NOCASE, sal TEXT NOT NULL, clave TEXT NOT NULL, sesion TEXT, creada TEXT)",
	"CREATE TABLE IF NOT EXISTS partidas (id INTEGER PRIMARY KEY, cuenta INTEGER NOT NULL REFERENCES cuentas(id), fecha TEXT, version TEXT, mago TEXT, resultado TEXT, piso INTEGER, victoria INTEGER, segundos REAL, jugadores INTEGER, trucos INTEGER)",
	"CREATE TABLE IF NOT EXISTS dinero (cuenta INTEGER PRIMARY KEY REFERENCES cuentas(id), monedas INTEGER NOT NULL DEFAULT 0, diamantes INTEGER NOT NULL DEFAULT 0)",
	"CREATE TABLE IF NOT EXISTS objetos (cuenta INTEGER NOT NULL REFERENCES cuentas(id), id TEXT NOT NULL, PRIMARY KEY (cuenta, id))",
	"CREATE TABLE IF NOT EXISTS puestos (cuenta INTEGER NOT NULL REFERENCES cuentas(id), mago TEXT NOT NULL, skin TEXT NOT NULL, PRIMARY KEY (cuenta, mago))",
	"CREATE TABLE IF NOT EXISTS arma (cuenta INTEGER PRIMARY KEY REFERENCES cuentas(id), id TEXT NOT NULL)",
	"CREATE TABLE IF NOT EXISTS garantias (cuenta INTEGER NOT NULL REFERENCES cuentas(id), gacha TEXT NOT NULL, sin_maximo INTEGER NOT NULL, PRIMARY KEY (cuenta, gacha))",
	"CREATE TABLE IF NOT EXISTS periodos (cuenta INTEGER NOT NULL REFERENCES cuentas(id), tipo TEXT NOT NULL, periodo TEXT NOT NULL, PRIMARY KEY (cuenta, tipo))",
	"CREATE TABLE IF NOT EXISTS misiones (cuenta INTEGER NOT NULL REFERENCES cuentas(id), tipo TEXT NOT NULL, id TEXT NOT NULL, progreso INTEGER NOT NULL DEFAULT 0, cobrada INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (cuenta, tipo, id))",
	"CREATE TABLE IF NOT EXISTS version_base (numero INTEGER NOT NULL)",
]

## La conexion (un objeto SQLite), o null si no hay base.
var _db: Object = null
var _cuenta: int = 0
var _nick: String = ""
## Donde se guarda la sesion. Las pruebas lo cambian (usar_base) para no tocar la de
## quien las lanza.
var _ajustes: String = AJUSTES


func _ready() -> void:
	if (OS.has_feature("windows") or OS.has_feature("linuxbsd")) and CargadorSqlite.cargar():
		_abrir(BASE)
		entrar_con_sesion()


func _exit_tree() -> void:
	cerrar()


func disponible() -> bool:
	return _db != null


func actual() -> int:
	return _cuenta


func nick_actual() -> String:
	return _nick


## La conexion abierta, para que Coleccion y Misiones lean y escriban sus tablas.
func base() -> Object:
	return _db


func cuantas_cuentas() -> int:
	if _db == null:
		return 0
	_db.query("SELECT count(*) AS n FROM cuentas")
	return int(_db.query_result[0].n)


## Crea la cuenta y entra en ella. Devuelve "" si va bien; si no, el porque, para
## ensenarlo tal cual.
func crear(nick: String, contrasena: String) -> String:
	if _db == null:
		return "No se puede usar la base de datos."
	nick = nick.strip_edges()
	if nick.is_empty():
		return "Escribe un nick."
	if nick.length() > LARGO_NICK:
		return "El nick es demasiado largo (%d como mucho)." % LARGO_NICK
	if contrasena.length() < MINIMO_CONTRASENA:
		return "La contraseña necesita al menos %d caracteres." % MINIMO_CONTRASENA
	if not _buscar(nick).is_empty():
		return "Ese nick ya existe."
	var primera := cuantas_cuentas() == 0
	va_a_cambiar.emit()
	var sal := Crypto.new().generate_random_bytes(16).hex_encode()
	var ahora := Time.get_datetime_string_from_system(false, true)
	if not _db.query_with_bindings("INSERT INTO cuentas (nombre, sal, clave, creada) VALUES (?, ?, ?, ?)",
			[nick, sal, _resumen(sal, contrasena), ahora]):
		return "No se ha podido crear la cuenta."
	var id := int(_db.last_insert_rowid)
	_db.query_with_bindings("INSERT INTO dinero (cuenta) VALUES (?)", [id])
	# Lo jugado antes de que hubiera cuentas, para la primera que se crea.
	if primera:
		Coleccion.importar_archivo(id)
		Misiones.importar_archivo(id)
	_poner_dentro(id, nick)
	return ""


## Entra en una cuenta. El mismo mensaje para nick y contrasena: decir cual falla
## diria que nicks existen.
func entrar(nick: String, contrasena: String) -> String:
	if _db == null:
		return "No se puede usar la base de datos."
	var fila := _buscar(nick.strip_edges())
	if fila.is_empty() or _resumen(String(fila.sal), contrasena) != String(fila.clave):
		return "Nick o contraseña incorrectos."
	_poner_dentro(int(fila.id), String(fila.nombre))
	return ""


## Cierra la sesion: la siguiente vez que se abra el juego se pide entrar.
func salir() -> void:
	va_a_cambiar.emit()
	if _db != null and _cuenta != 0:
		_db.query_with_bindings("UPDATE cuentas SET sesion = NULL WHERE id = ?", [_cuenta])
	var ajustes := ConfigFile.new()
	ajustes.load(_ajustes)
	if ajustes.has_section("cuenta"):
		ajustes.erase_section("cuenta")
		ajustes.save(_ajustes)
	_cuenta = 0
	_nick = ""
	cuenta_cambiada.emit()


## Entra con la sesion guardada en ajustes.cfg, si la hay y casa con la base.
func entrar_con_sesion() -> bool:
	if _db == null:
		return false
	var ajustes := ConfigFile.new()
	ajustes.load(_ajustes)
	var id := int(ajustes.get_value("cuenta", "id", 0))
	var token := String(ajustes.get_value("cuenta", "token", ""))
	if id == 0 or token.is_empty():
		return false
	_db.query_with_bindings("SELECT nombre, sesion FROM cuentas WHERE id = ?", [id])
	if _db.query_result.is_empty():
		return false
	var fila: Dictionary = _db.query_result[0]
	if fila.sesion == null or String(fila.sesion) != token.sha256_text():
		return false
	va_a_cambiar.emit()
	_cuenta = id
	_nick = String(fila.nombre)
	cuenta_cambiada.emit()
	return true


# --- Partidas y ranking ------------------------------------------------------

## Apunta una partida terminada en la cuenta de ahora. La llama RegistroPartida con su
## diccionario, cuando guarda el .json. Sin cuenta, nada.
func apuntar_partida(partida: Dictionary) -> void:
	if _db == null or _cuenta == 0:
		return
	_db.query_with_bindings("INSERT INTO partidas (cuenta, fecha, version, mago, resultado, piso, victoria, segundos, jugadores, trucos) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
		[_cuenta, String(partida.get("empezada", "")), String(partida.get("version", "")),
		String(partida.get("mago", "")), String(partida.get("resultado", "")),
		int(partida.get("piso_alcanzado", 0)), 1 if partida.get("resultado", "") == "victoria" else 0,
		float(partida.get("segundos", 0.0)), int(partida.get("jugadores", 1)),
		1 if partida.get("trucos", false) else 0])


## La mejor partida de cada cuenta: ganar primero, luego el piso mas hondo, luego el
## menor tiempo (Matias, 2026-12-04). Sin las de trucos ni las cooperativas: con
## atajos o con companeros no se compara con las de uno solo.
func ranking() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	if _db == null:
		return lista
	_db.query("""
		WITH validas AS (
			SELECT p.*, c.nombre FROM partidas p JOIN cuentas c ON c.id = p.cuenta
			WHERE p.trucos = 0 AND p.jugadores <= 1),
		mejores AS (
			SELECT *, ROW_NUMBER() OVER (PARTITION BY cuenta
				ORDER BY victoria DESC, piso DESC, segundos ASC, id ASC) AS n FROM validas)
		SELECT cuenta, nombre, mago, piso, victoria, segundos, fecha FROM mejores WHERE n = 1
		ORDER BY victoria DESC, piso DESC, segundos ASC, id ASC""")
	for fila: Dictionary in _db.query_result:
		lista.append({"puesto": lista.size() + 1, "nick": String(fila.nombre), "mago": String(fila.mago),
			"piso": int(fila.piso), "victoria": int(fila.victoria) != 0, "segundos": float(fila.segundos),
			"fecha": String(fila.fecha), "es_yo": int(fila.cuenta) == _cuenta})
	return lista


## Las partidas de la cuenta de ahora, de la mas nueva a la mas vieja.
func historial(limite: int = 50) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	if _db == null or _cuenta == 0:
		return lista
	_db.query_with_bindings("SELECT fecha, mago, resultado, piso, segundos, trucos, jugadores FROM partidas WHERE cuenta = ? ORDER BY fecha DESC, id DESC LIMIT ?",
		[_cuenta, limite])
	for fila: Dictionary in _db.query_result:
		lista.append({"fecha": String(fila.fecha), "mago": String(fila.mago), "resultado": String(fila.resultado),
			"piso": int(fila.piso), "segundos": float(fila.segundos), "trucos": int(fila.trucos) != 0,
			"jugadores": int(fila.jugadores)})
	return lista


## Para las pruebas: otra base y otro archivo para la sesion, sin nadie dentro.
func usar_base(ruta: String) -> void:
	va_a_cambiar.emit()
	cerrar()
	_ajustes = "user://prueba_ajustes_cuentas.cfg"
	_cuenta = 0
	_nick = ""
	if CargadorSqlite.cargar():
		_abrir(ruta)
	cuenta_cambiada.emit()


func cerrar() -> void:
	if _db != null:
		_db.close_db()
		_db = null


func _abrir(ruta: String) -> void:
	_db = ClassDB.instantiate("SQLite")
	if _db == null:
		return
	_db.path = ruta
	# Sin esto, el complemento escribe en la consola cada vez que abre o cierra.
	_db.verbosity_level = 0
	if not _db.open_db():
		_db = null
		return
	_db.foreign_keys = true
	for tabla in TABLAS:
		_db.query(tabla)
	_db.query("SELECT count(*) AS n FROM version_base")
	if int(_db.query_result[0].n) == 0:
		_db.query_with_bindings("INSERT INTO version_base (numero) VALUES (?)", [VERSION_BASE])


func _buscar(nick: String) -> Dictionary:
	_db.query_with_bindings("SELECT id, nombre, sal, clave FROM cuentas WHERE nombre = ? COLLATE NOCASE", [nick])
	return _db.query_result[0] if not _db.query_result.is_empty() else {}


## Entra y guarda la sesion: un token al azar en ajustes.cfg y su resumen en la base.
## Asi la contrasena no se escribe en ningun archivo, y el .cfg copiado a otro
## ordenador no sirve sin esta base.
func _poner_dentro(id: int, nick: String) -> void:
	va_a_cambiar.emit()
	var token := Crypto.new().generate_random_bytes(32).hex_encode()
	_db.query_with_bindings("UPDATE cuentas SET sesion = ? WHERE id = ?", [token.sha256_text(), id])
	var ajustes := ConfigFile.new()
	ajustes.load(_ajustes)
	ajustes.set_value("cuenta", "id", id)
	ajustes.set_value("cuenta", "token", token)
	ajustes.save(_ajustes)
	_cuenta = id
	_nick = nick
	cuenta_cambiada.emit()


## Un .cfg ya importado a la primera cuenta pasa a <nombre>.importado.
func apartar_importado(ruta: String) -> void:
	var desde := ProjectSettings.globalize_path(ruta)
	var hasta := desde + ".importado"
	if FileAccess.file_exists(hasta):
		DirAccess.remove_absolute(hasta)
	DirAccess.rename_absolute(desde, hasta)


func _resumen(sal: String, contrasena: String) -> String:
	var datos := (sal + contrasena).to_utf8_buffer()
	for i in VUELTAS:
		var contexto := HashingContext.new()
		contexto.start(HashingContext.HASH_SHA256)
		contexto.update(datos)
		datos = contexto.finish()
	return datos.hex_encode()
