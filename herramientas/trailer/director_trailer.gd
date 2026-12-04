## Graba UNA toma del trailer y cierra el juego al acabar. La elige la linea de
## comandos (`-- --toma=<id>`); la lanza herramientas/trailer/grabar_trailer.py con el
## modo pelicula de Godot, que guarda en video todo lo que se pinta.
##
## Una toma por ejecucion, y no el trailer entero de una vez: si una falla o no gusta,
## se repite sola, y el montaje (ritmo, musica, transiciones) va aparte, en ffmpeg,
## donde se cambia sin volver a grabar.
##
## Cada toma dice su tipo:
## - «tarjeta»: fondo negro y rotulos (la entrada, los sistemas, el titulo).
## - «partida»: una partida de verdad con un mago movido por guion (TomasPartida).
## - «menu»: una pantalla del menu (TomasMenu).
class_name DirectorTrailer
extends Node

## id -> como es la toma. `duracion` en segundos; `rotulo` y `sub`, el texto que va
## encima (en las de partida y menu, abajo; en las tarjetas, en el centro).
const TOMAS := {
	"prueba": {"tipo": "tarjeta", "duracion": 2.0, "rotulo": "Prueba", "tamano": 96},
	"negro_intro": {"tipo": "tarjeta", "duracion": 5.0, "rotulo": "Un proyecto de 1.º de DAM",
		"tamano": 64, "desde": 1.2, "hasta": 4.6},
	"sistemas": {"tipo": "tarjeta", "duracion": 4.0, "rotulo": "Windows · Linux · Android · Web",
		"tamano": 64, "sub": "Y con actualizaciones desde el propio juego", "desde": 0.2, "hasta": 3.7},
	"titulo": {"tipo": "titulo", "duracion": 7.0},
}

## Segundos de mas antes de que el vigia cierre una toma que no acaba sola.
const MARGEN_VIGIA: float = 5.0

var id_toma: String = ""
var version: String = ""
var _capa_rotulos: CanvasLayer


func _ready() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--toma="):
			id_toma = argumento.trim_prefix("--toma=")
		elif argumento.begins_with("--version="):
			version = argumento.trim_prefix("--version=")
	if not TOMAS.has(id_toma):
		push_error("Toma desconocida: «%s»" % id_toma)
		get_tree().quit(1)
		return
	var toma: Dictionary = TOMAS[id_toma]
	# Los rotulos, encima de todo lo del juego (HUD en la 1, pausa y avisos en la 3).
	_capa_rotulos = CanvasLayer.new()
	_capa_rotulos.layer = 100
	add_child(_capa_rotulos)
	match toma.tipo:
		"tarjeta":
			_fondo_negro()
			_poner_rotulo(toma, RotuloTrailer.Sitio.CENTRO)
		"titulo":
			_fondo_negro()
			_titulo(toma.duracion)
		_:
			push_error("Tipo de toma desconocido: «%s»" % toma.tipo)
			get_tree().quit(1)
			return
	get_tree().create_timer(toma.duracion, true, false, true).timeout.connect(_acabar)
	# Si algo se cuelga a mitad, que no se quede grabando para siempre.
	get_tree().create_timer(toma.duracion + MARGEN_VIGIA, true, false, true).timeout.connect(
		func() -> void: get_tree().quit(2))


func _acabar() -> void:
	get_tree().quit()


func _fondo_negro() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 90
	var negro := ColorRect.new()
	negro.color = Color.BLACK
	negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(negro)
	add_child(capa)


func _poner_rotulo(toma: Dictionary, sitio: RotuloTrailer.Sitio) -> void:
	if not toma.has("rotulo"):
		return
	_capa_rotulos.add_child(RotuloTrailer.new(toma.rotulo, toma.get("tamano", 80),
		toma.get("desde", 0.3), toma.get("hasta", toma.duracion - 0.3), toma.get("sub", ""), sitio))


## El cierre: «VACÍO» enorme, la version y el equipo.
func _titulo(duracion: float) -> void:
	_capa_rotulos.add_child(TituloTrailer.new(version, duracion))
