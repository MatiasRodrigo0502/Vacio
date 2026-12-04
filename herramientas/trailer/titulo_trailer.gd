## La tarjeta final del trailer: un destello, «VACÍO» enorme que se asienta con un
## brillo que late, y debajo la version y el equipo. Aparte de RotuloTrailer porque
## tiene tres textos con tiempos distintos y un destello que el rotulo no lleva.
class_name TituloTrailer
extends Control

const EQUIPO := "Yaser · Daniel · Matías"
const CURSO := "1.º DAM"

var version: String
var duracion: float
var _tiempo: float = 0.0
var _grande: FontVariation
var _fina: FontVariation


func _init(numero_version: String, segundos: float) -> void:
	version = numero_version
	duracion = segundos
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base: FontFile = load(RotuloTrailer.FUENTE)
	_grande = FontVariation.new()
	_grande.base_font = base
	_grande.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 900}
	_fina = FontVariation.new()
	_fina.base_font = base
	_fina.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}


func _process(delta: float) -> void:
	_tiempo += delta
	queue_redraw()


func _draw() -> void:
	var pantalla := get_viewport_rect().size
	var escala := pantalla.y / 1080.0
	var centro := pantalla * 0.5
	var final := clampf((duracion - _tiempo) / 0.8, 0.0, 1.0)
	# El titulo: crece de 1,25 a 1 y aparece en 0,6 s, detras de un destello.
	var t := clampf(_tiempo / 0.6, 0.0, 1.0)
	var alfa := ease(t, 0.4) * final
	var px := int(round(230.0 * escala * lerpf(1.18, 1.0, ease(t, 0.3))))
	var latido := 0.5 + 0.5 * sin(_tiempo * 2.4)
	var y := centro.y + px * 0.12
	var titulo := "VACÍO"
	var ancho := _grande.get_string_size(titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var punto := Vector2(centro.x - ancho * 0.5, y)
	for grosor in [px * 0.40, px * 0.26, px * 0.15]:
		draw_string_outline(_grande, punto, titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(grosor),
			Color(PaletaPortada.BORDE_ENCIMA, (0.08 + 0.06 * latido) * alfa))
	draw_string_outline(_grande, punto, titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, px, px / 18,
		Color(PaletaPortada.FONDO, 0.9 * alfa))
	draw_string(_grande, punto, titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(PaletaPortada.TITULO, alfa))
	# Debajo, la version y el equipo, que entran despues.
	var abajo := clampf((_tiempo - 1.0) / 0.6, 0.0, 1.0) * final
	var linea1 := CURSO + ("  ·  Versión " + version if not version.is_empty() else "")
	_centrado(linea1, _fina, int(40 * escala), Vector2(centro.x, y + 110 * escala), PaletaPortada.FLOJO, abajo)
	_centrado(EQUIPO, _fina, int(54 * escala), Vector2(centro.x, y + 190 * escala), PaletaPortada.TEXTO, abajo)
	# El destello del principio, blanco morado sobre toda la pantalla.
	var destello := clampf(1.0 - _tiempo / 0.5, 0.0, 1.0)
	if destello > 0.0:
		draw_rect(Rect2(Vector2.ZERO, pantalla), Color(PaletaPortada.TITULO, 0.85 * destello * destello))


func _centrado(cadena: String, fuente: Font, px: int, centro: Vector2, color: Color, alfa: float) -> void:
	if alfa <= 0.0:
		return
	var ancho := fuente.get_string_size(cadena, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var punto := Vector2(centro.x - ancho * 0.5, centro.y)
	draw_string_outline(fuente, punto, cadena, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(2, px / 12),
		Color(PaletaPortada.FONDO, 0.85 * alfa))
	draw_string(fuente, punto, cadena, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(color, alfa))
