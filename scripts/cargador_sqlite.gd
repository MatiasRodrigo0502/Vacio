## Pone a mano la clase SQLite (complemento godot-sqlite) en el juego exportado de
## Windows y de Linux.
##
## En el editor el complemento carga solo (addons/godot-sqlite). En el juego exportado
## no: Godot dejaria la biblioteca al lado del ejecutable, y la release, el lanzador,
## el instalador y los parches de Linux reparten solo Vacio.exe o Vacio.x86_64; sin
## ella, el juego arrancaria con errores y sin base de datos. Por eso sus presets no
## exportan el .gdextension y meten la biblioteca dentro (include_filter). Aqui se
## saca a la carpeta de datos y se carga.
##
## Se guarda en una carpeta por su md5: con el lanzador pueden abrirse dos versiones
## a la vez, y una biblioteca cargada no se puede sobrescribir.
class_name CargadorSqlite
extends RefCounted

const DLL := "res://addons/godot-sqlite/bin/libgdsqlite.windows.template_release.x86_64.dll"
const SO := "res://addons/godot-sqlite/bin/libgdsqlite.linux.template_release.x86_64.so"
const CARPETA := "user://sqlite"
## rwxr-xr-x. GDScript no tiene numeros en octal (0o755 no compila).
const PERMISO_EJECUTAR := 0b111_101_101


## Si la clase SQLite existe al acabar.
static func cargar() -> bool:
	if ClassDB.class_exists("SQLite"):
		return true
	var origen := ""
	var sistema := ""
	var nombre := ""
	if OS.has_feature("windows"):
		origen = DLL
		sistema = "windows"
		nombre = "libgdsqlite.dll"
	elif OS.has_feature("linuxbsd"):
		origen = SO
		sistema = "linux"
		nombre = "libgdsqlite.so"
	if origen.is_empty() or not FileAccess.file_exists(origen):
		return false
	var bytes := FileAccess.get_file_as_bytes(origen)
	if bytes.is_empty():
		return false
	var carpeta := CARPETA.path_join(FileAccess.get_md5(origen))
	var biblioteca := carpeta.path_join(nombre)
	var extension := carpeta.path_join("gdsqlite.gdextension")
	DirAccess.make_dir_recursive_absolute(carpeta)
	# Si ya esta, no se toca: puede estar cargada por otro juego abierto.
	if not FileAccess.file_exists(biblioteca) or FileAccess.get_file_as_bytes(biblioteca).size() != bytes.size():
		var archivo := FileAccess.open(biblioteca, FileAccess.WRITE)
		if archivo == null:
			return false
		archivo.store_buffer(bytes)
		archivo.close()
		if sistema == "linux":
			FileAccess.set_unix_permissions(biblioteca, PERMISO_EJECUTAR)
	var texto := FileAccess.open(extension, FileAccess.WRITE)
	if texto == null:
		return false
	# La ruta de la biblioteca, relativa al .gdextension.
	texto.store_string("[configuration]\nentry_symbol = \"sqlite_library_init\"\n"
		+ "compatibility_minimum = \"4.7\"\n\n[libraries]\n"
		+ "%s.release.x86_64 = \"%s\"\n%s.debug.x86_64 = \"%s\"\n" % [sistema, nombre, sistema, nombre])
	texto.close()
	GDExtensionManager.load_extension(extension)
	return ClassDB.class_exists("SQLite")
