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
	# Carteles entre bloques: dan respiro y cuentan de que va el siguiente.
	"cartel_pisos": {"tipo": "tarjeta", "duracion": 2.6, "rotulo": "12 pisos", "tamano": 110,
		"sub": "Un castillo maldito", "desde": 0.1, "hasta": 2.4},
	"cartel_magos": {"tipo": "tarjeta", "duracion": 2.6, "rotulo": "4 magos", "tamano": 110,
		"sub": "Cada uno con su ataque especial", "desde": 0.1, "hasta": 2.4},
	# Partidas: `preparar` va tapado de negro y el montaje se lo salta.
	"zona_calabozos": {"tipo": "partida", "duracion": 5.5, "preparar": 1.5, "piso": 2,
		"mago": "1_mago_oscuro", "rotulo": "Calabozos", "sub": "Pisos 1 a 3", "tamano": 64},
	"zona_cloacas": {"tipo": "partida", "duracion": 5.5, "preparar": 1.5, "piso": 5,
		"mago": "2_mago_rojo", "rotulo": "Cloacas", "sub": "Pisos 4 a 6", "tamano": 64},
	"zona_cripta": {"tipo": "partida", "duracion": 5.5, "preparar": 1.5, "piso": 8,
		"mago": "3_mago_blanco", "rotulo": "Cripta", "sub": "Pisos 7 a 9", "tamano": 64},
	"zona_trono": {"tipo": "partida", "duracion": 5.5, "preparar": 1.5, "piso": 11,
		"mago": "4_mago_verde", "rotulo": "Salón del trono", "sub": "Pisos 10 a 12", "tamano": 64},
	"mago_oscuro": {"tipo": "partida", "duracion": 6.5, "preparar": 1.5, "piso": 6, "especial": [2.8],
		"mago": "1_mago_oscuro", "rotulo": "Mago oscuro", "sub": "Agujero negro", "tamano": 64},
	"mago_rojo": {"tipo": "partida", "duracion": 6.5, "preparar": 1.5, "piso": 3, "especial": [2.8],
		"mago": "2_mago_rojo", "rotulo": "Mago rojo", "sub": "Meteoro", "tamano": 64},
	"mago_blanco": {"tipo": "partida", "duracion": 6.5, "preparar": 1.5, "piso": 9, "especial": [2.6],
		"mago": "3_mago_blanco", "rotulo": "Mago blanco", "sub": "Escudo burbuja", "tamano": 64},
	"mago_verde": {"tipo": "partida", "duracion": 6.5, "preparar": 1.5, "piso": 4, "especial": [2.8],
		"mago": "4_mago_verde", "rotulo": "Mago verde", "sub": "Proyectiles de veneno", "tamano": 64},
	"pelea": {"tipo": "partida", "duracion": 7.0, "preparar": 1.5, "piso": 10, "indice": 1, "mago": "2_mago_rojo",
		"rotulo": "Salas generadas", "sub": "Enemigos distintos en cada capa", "tamano": 64},
	"secreta": {"tipo": "partida", "duracion": 11.0, "preparar": 1.5, "piso": 5, "sala": "secreta",
		"mago": "1_mago_oscuro", "rotulo": "Salas secretas", "sub": "Rompe la pared y abre el cofre",
		"tamano": 64, "hasta": 6.0},
	"cooperativo": {"tipo": "partida", "duracion": 7.0, "preparar": 1.5, "piso": 7,
		"mago": "1_mago_oscuro", "companeros": ["2_mago_rojo", "3_mago_blanco"],
		"rotulo": "Cooperativo", "sub": "Hasta 3 jugadores en red local", "tamano": 64},
	"jefe": {"tipo": "partida", "duracion": 18.0, "preparar": 1.5, "piso": 12, "sala": "jefe",
		"mago": "2_mago_rojo", "rotulo": "El jefe final", "sub": "Tres fases, cada una peor",
		"tamano": 64, "desde": 8.0, "hasta": 11.5, "altura": 0.66},
	# Menu: `preparar` es lo que tarda en montarse (el montaje lo salta).
	"portada": {"tipo": "menu", "pantalla": "portada", "duracion": 7.0, "preparar": 0.5},
	"ranking": {"tipo": "menu", "pantalla": "ranking", "duracion": 5.0, "preparar": 0.5,
		"rotulo": "Cuentas y ranking", "sub": "Guardado en SQLite", "tamano": 64, "altura": 0.81},
	# Sin rotulo: el panel ya dice «MISIONES» en grande y lo llena todo.
	"misiones": {"tipo": "menu", "pantalla": "misiones", "duracion": 5.0, "preparar": 0.5},
	"gacha": {"tipo": "menu", "pantalla": "gacha", "skin": "rojo_smas", "duracion": 14.0, "preparar": 0.3,
		"rotulo": "Gacha de skins y armas", "sub": "Con su cinemática", "tamano": 64, "desde": 9.0,
		"hasta": 13.5, "altura": 0.88},
}

## Segundos de mas antes de que el vigia cierre una toma que no acaba sola.
const MARGEN_VIGIA: float = 5.0

var id_toma: String = ""
var _capa_rotulos: CanvasLayer


func _ready() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--toma="):
			id_toma = argumento.trim_prefix("--toma=")
	if not TOMAS.has(id_toma):
		push_error("Toma desconocida: «%s»" % id_toma)
		get_tree().quit(1)
		return
	var toma: Dictionary = TOMAS[id_toma]
	# Sin la musica del juego: cada toma tendria la de su piso y al montar se oirian
	# trozos de canciones distintas debajo de la del trailer. Los efectos se quedan.
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Musica"), true)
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
		"partida":
			add_child(TomasPartida.new(toma))
			_poner_rotulo(toma, RotuloTrailer.Sitio.ABAJO)
		"menu":
			add_child(TomasMenu.new(toma))
			_poner_rotulo(toma, RotuloTrailer.Sitio.ABAJO)
		_:
			push_error("Tipo de toma desconocido: «%s»" % toma.tipo)
			get_tree().quit(1)
			return
	get_tree().create_timer(toma.duracion, true, false, true).timeout.connect(_acabar)
	# Si algo se cuelga a mitad, que no se quede grabando para siempre.
	get_tree().create_timer(toma.duracion + MARGEN_VIGIA, true, false, true).timeout.connect(
		func() -> void: get_tree().quit(2))


## Por Sonido.salir(), como el juego: cerrando con musica sonando, el motor avisa de
## un recurso sin soltar (ver CLAUDE.md) y la grabacion se daria por mala.
func _acabar() -> void:
	Sonido.salir()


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
		toma.get("desde", toma.get("preparar", 0.0) + 0.3), toma.get("hasta", toma.duracion - 0.3), toma.get("sub", ""), sitio,
		toma.get("altura", 0.80)))


## El cierre: «VACÍO» enorme, el curso y el equipo.
func _titulo(duracion: float) -> void:
	_capa_rotulos.add_child(TituloTrailer.new(duracion))
