## Pone a mano la clase SQLite (complemento godot-sqlite) en el juego exportado de
## Windows.
##
## En el editor el complemento carga solo (addons/godot-sqlite). En el .exe no: Godot
## dejaria la .dll al lado del .exe, y la release, el lanzador y el instalador reparten
## solo Vacio.exe; sin la .dll, el juego arrancaria con errores y sin base de datos.
## Por eso el preset de Windows no exporta el .gdextension y mete la .dll dentro
## del .exe (include_filter). Aqui se saca a la carpeta de datos y se carga.
##
## Se guarda en una carpeta por su md5: con el lanzador pueden abrirse dos versiones
## a la vez, y una .dll cargada no se puede sobrescribir.
class_name CargadorSqlite
extends RefCounted

const DLL := "res://addons/godot-sqlite/bin/libgdsqlite.windows.template_release.x86_64.dll"
const CARPETA := "user://sqlite"


## Si la clase SQLite existe al acabar.
static func cargar() -> bool:
	if ClassDB.class_exists("SQLite"):
		return true
	if not OS.has_feature("windows") or not FileAccess.file_exists(DLL):
		return false
	var bytes := FileAccess.get_file_as_bytes(DLL)
	if bytes.is_empty():
		return false
	var carpeta := CARPETA.path_join(FileAccess.get_md5(DLL))
	var dll := carpeta.path_join("libgdsqlite.dll")
	var extension := carpeta.path_join("gdsqlite.gdextension")
	DirAccess.make_dir_recursive_absolute(carpeta)
	# Si ya esta, no se toca: puede estar cargada por otro juego abierto.
	if not FileAccess.file_exists(dll) or FileAccess.get_file_as_bytes(dll).size() != bytes.size():
		var archivo := FileAccess.open(dll, FileAccess.WRITE)
		if archivo == null:
			return false
		archivo.store_buffer(bytes)
		archivo.close()
	var texto := FileAccess.open(extension, FileAccess.WRITE)
	if texto == null:
		return false
	# La ruta de la biblioteca, relativa al .gdextension.
	texto.store_string("[configuration]\nentry_symbol = \"sqlite_library_init\"\n"
		+ "compatibility_minimum = \"4.7\"\n\n[libraries]\n"
		+ "windows.release.x86_64 = \"libgdsqlite.dll\"\nwindows.debug.x86_64 = \"libgdsqlite.dll\"\n")
	texto.close()
	GDExtensionManager.load_extension(extension)
	return ClassDB.class_exists("SQLite")
