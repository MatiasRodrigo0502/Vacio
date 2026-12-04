## Un rotulo del trailer: el texto grande con Cinzel y, si lo hay, uno pequeno debajo.
## Entra con las letras juntandose y una raya que crece desde el centro, y se va
## fundiendose. Lo mueve el tiempo de la toma (el modo pelicula da 1/60 s exactos por
## fotograma), asi que sale igual en cada grabacion.
##
## Los tamanos van en pixeles de un video de 1080 de alto: la ventana del juego mide
## 1152 x 648 y se agranda (canvas_items), asi que aqui se dividen por esa escala.
class_name RotuloTrailer
extends Control

enum Sitio { CENTRO, ABAJO }

const FUENTE := "res://herramientas/trailer/fuentes/Cinzel.ttf"
const ENTRADA: float = 0.55
const SALIDA: float = 0.45
## Separacion extra de las letras al empezar a entrar, en pixeles de 1080.
const ABIERTO: float = 34.0

var texto: String
var sub: String
var tamano: int
var desde: float
var hasta: float
var sitio: Sitio
## Donde va el centro del rotulo de abajo, en partes del alto de la pantalla. En la
## sala del jefe sube: abajo esta su barra de vida.
var altura: float
var _tiempo: float = 0.0
var _fuente: FontVariation
var _fuente_sub: FontVariation


func _init(texto_grande: String, tamano_1080: int, segundo_desde: float, segundo_hasta: float,
		texto_sub: String = "", donde: Sitio = Sitio.CENTRO, alto_abajo: float = 0.80) -> void:
	altura = alto_abajo
	texto = texto_grande
	sub = texto_sub
	tamano = tamano_1080
	desde = segundo_desde
	hasta = segundo_hasta
	sitio = donde
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base: FontFile = load(FUENTE)
	# Cinzel es variable: el grueso se elige con su eje «wght», que va por su etiqueta
	# numerica (con la cadena "wght" de clave no hace nada y sale la mas fina).
	_fuente = FontVariation.new()
	_fuente.base_font = base
	_fuente.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
	_fuente_sub = FontVariation.new()
	_fuente_sub.base_font = base
	_fuente_sub.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}


func _process(delta: float) -> void:
	_tiempo += delta
	queue_redraw()


## De 0 a 1 al entrar, 1 mientras se ve y de 1 a 0 al irse.
func _presencia() -> float:
	if _tiempo < desde or _tiempo > hasta:
		return 0.0
	var dentro := clampf((_tiempo - desde) / ENTRADA, 0.0, 1.0)
	var fuera := clampf((hasta - _tiempo) / SALIDA, 0.0, 1.0)
	return minf(dentro, fuera)


func _draw() -> void:
	var p := _presencia()
	if p <= 0.0:
		return
	var escala := get_viewport_rect().size.y / 1080.0
	var entrada := ease(clampf((_tiempo - desde) / ENTRADA, 0.0, 1.0), 0.25)
	var pantalla := get_viewport_rect().size
	var centro := pantalla * 0.5
	if sitio == Sitio.ABAJO:
		centro = Vector2(pantalla.x * 0.5, pantalla.y * altura)
		# Una banda oscura detras: encima del juego, el morado claro solo no se lee.
		var alto := (tamano + (52 if not sub.is_empty() else 0) + 70) * escala
		var arriba := centro.y - alto * 0.62
		var medio := centro.y - alto * 0.05
		var abajo := centro.y + alto * 0.55
		var oscuro := Color(PaletaPortada.FONDO, 0.72 * p)
		var nada := Color(PaletaPortada.FONDO, 0.0)
		# Degradado de arriba al medio y del medio abajo, con color por vertice: con
		# rectangulos sueltos se veian los escalones.
		draw_polygon(PackedVector2Array([Vector2(0.0, arriba), Vector2(pantalla.x, arriba),
			Vector2(pantalla.x, medio), Vector2(0.0, medio)]), PackedColorArray([nada, nada, oscuro, oscuro]))
		draw_polygon(PackedVector2Array([Vector2(0.0, medio), Vector2(pantalla.x, medio),
			Vector2(pantalla.x, abajo), Vector2(0.0, abajo)]), PackedColorArray([oscuro, oscuro, nada, nada]))
	var px := int(round(tamano * escala))
	var separacion := lerpf(ABIERTO, 3.0, entrada) * escala
	var y := centro.y + px * 0.32
	if not sub.is_empty():
		y -= 26.0 * escala
	_letras(texto, _fuente, px, separacion, Vector2(centro.x, y), PaletaPortada.TITULO, p)
	# La raya, de lado a lado del texto, que crece desde el centro.
	var ancho := _ancho(texto, _fuente, px, 3.0 * escala) * 0.42 * entrada
	var raya_y := y + px * 0.42
	draw_line(Vector2(centro.x - ancho, raya_y), Vector2(centro.x + ancho, raya_y),
		Color(PaletaPortada.BORDE_PULSADO, 0.9 * p), maxf(2.0, 3.0 * escala), true)
	if not sub.is_empty():
		var px_sub := int(round(tamano * 0.56 * escala))
		_letras(sub, _fuente_sub, px_sub, lerpf(14.0, 4.0, entrada) * escala,
			Vector2(centro.x, raya_y + px_sub * 1.7), PaletaPortada.TEXTO, p)


func _ancho(cadena: String, fuente: Font, px: int, separacion: float) -> float:
	var total := 0.0
	for letra in cadena:
		total += fuente.get_string_size(letra, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + separacion
	return total - separacion


## Letra a letra para poder separarlas. Primero el brillo (el mismo texto con un
## contorno ancho y flojo), luego el contorno oscuro y encima el color.
func _letras(cadena: String, fuente: Font, px: int, separacion: float, centro: Vector2, color: Color,
		alfa: float) -> void:
	var x := centro.x - _ancho(cadena, fuente, px, separacion) * 0.5
	var brillo := Color(PaletaPortada.BORDE_PULSADO, 0.10 * alfa)
	var contorno := Color(PaletaPortada.FONDO, 0.85 * alfa)
	for letra in cadena:
		var ancho := fuente.get_string_size(letra, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var punto := Vector2(x, centro.y)
		for grosor in [px * 0.36, px * 0.22, px * 0.12]:
			draw_string_outline(fuente, punto, letra, HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(grosor), brillo)
		draw_string_outline(fuente, punto, letra, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(2, px / 14), contorno)
		draw_string(fuente, punto, letra, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(color, alfa))
		x += ancho + separacion
