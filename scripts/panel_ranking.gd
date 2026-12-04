## El ranking de las cuentas de este ordenador y las partidas de la que ha entrado
## (Cuentas.ranking e historial). Pedido por Matias el 2026-12-04: «es para crear un
## ranking entre jugadores».
##
## Dos pestanas: «Ranking», la mejor partida de cada uno (ganar, luego el piso mas
## hondo, luego el menor tiempo), con la fila propia en dorado; y «Mis partidas», las
## ultimas 50 de quien juega.
class_name PanelRanking
extends Control

signal cerrado

const COLOR_MIO := Color(1.0, 0.74, 0.36)
const ALTO_FILA: float = 54.0
## El mago, con su retrato en pequeno y no con su nombre (Matias, 2026-12-04: «en
## vez de que salga mago oscuro que salga el asset del mago en pequeno»). Es el de
## serie: la skin que llevaba cada uno no se guarda con la partida.
const ALTO_MAGO: float = 50.0
const LIMITE_MIAS := 50
## Ancho de cada columna; la que lleva 0 se queda con lo que sobre.
const COLUMNAS_RANKING := [["#", 50.0], ["Jugador", 0.0], ["Mago", 90.0], ["Llegó a", 130.0], ["Tiempo", 100.0], ["Fecha", 130.0]]
const COLUMNAS_MIAS := [["Resultado", 0.0], ["Mago", 90.0], ["Llegó a", 130.0], ["Tiempo", 100.0], ["Fecha", 130.0]]
const RESULTADOS := {"victoria": "Victoria", "derrota": "Derrota", "reiniciada": "Reiniciada",
	"abandonada": "Abandonada"}

var _ranking: bool = true
## Nombre del mago -> su retrato reducido. El retrato mide 340 de alto y no tiene
## mipmaps: dibujado a 50 sin mas, salia con dientes. Se reduce una vez, con buen
## filtro, al tamano al que se dibuja.
var _iconos: Dictionary = {}
var _pestana_ranking: Button
var _pestana_mias: Button
var _cabecera: HBoxContainer
var _lista: VBoxContainer
var _volver: Button
var _ayuda: Label


func _init() -> void:
	name = "PanelRanking"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = PaletaPortada.tema()
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	var fondo := ColorRect.new()
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.color = PaletaPortada.FONDO
	add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		margen.add_theme_constant_override("margin_" + lado, 40)
	for lado in ["top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 20)
	add_child(margen)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 12)
	margen.add_child(caja)

	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 10)
	var titulo := Label.new()
	titulo.text = "RANKING"
	titulo.add_theme_font_size_override("font_size", 32)
	titulo.add_theme_color_override("font_color", PaletaPortada.TITULO)
	arriba.add_child(titulo)
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arriba.add_child(hueco)
	var grupo := ButtonGroup.new()
	_pestana_ranking = _boton_pestana("Ranking", grupo)
	_pestana_mias = _boton_pestana("Mis partidas", grupo)
	_pestana_ranking.pressed.connect(ver_pestana.bind(true))
	_pestana_mias.pressed.connect(ver_pestana.bind(false))
	arriba.add_child(_pestana_ranking)
	arriba.add_child(_pestana_mias)
	caja.add_child(arriba)

	var ayuda := Label.new()
	_ayuda = ayuda
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ayuda.add_theme_font_size_override("font_size", 15)
	ayuda.add_theme_color_override("font_color", PaletaPortada.FLOJO)
	caja.add_child(ayuda)

	_cabecera = HBoxContainer.new()
	caja.add_child(_cabecera)
	var desliza := ScrollContainer.new()
	desliza.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desliza.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	caja.add_child(desliza)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 4)
	desliza.add_child(_lista)

	_volver = Button.new()
	_volver.text = "Volver"
	_volver.custom_minimum_size = Vector2(200, 44)
	_volver.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_volver.add_theme_font_size_override("font_size", 20)
	_volver.pressed.connect(func() -> void: cerrado.emit())
	caja.add_child(_volver)


func abrir() -> void:
	visible = true
	ver_pestana(true)
	_volver.grab_focus()


func ver_pestana(ranking: bool) -> void:
	_ranking = ranking
	_pestana_ranking.set_pressed_no_signal(ranking)
	_pestana_mias.set_pressed_no_signal(not ranking)
	_ayuda.text = ("La mejor partida de cada jugador de este ordenador: primero quien gana, luego quien llega más hondo y, con el mismo piso, quien tarda menos. Sin las de trucos ni las cooperativas."
		if ranking else "Tus últimas %d partidas, de la más nueva a la más vieja." % LIMITE_MIAS)
	_rellenar()


## Para las pruebas: cuantas filas hay, y cual es la propia (-1 si ninguna).
func filas() -> int:
	return _lista.get_child_count() if not _lista.get_child(0) is Label else 0


func fila_mia() -> int:
	for i in _lista.get_child_count():
		if _lista.get_child(i).get_meta("es_yo", false):
			return i
	return -1


func _unhandled_input(evento: InputEvent) -> void:
	if visible and evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cerrado.emit()


## «Victoria» o «Piso 7».
static func hasta_donde(victoria: bool, piso: int) -> String:
	return "Victoria" if victoria else "Piso %d" % piso


## «12:05», o «1:02:05» si pasa de la hora.
static func tiempo(segundos: float) -> String:
	var total := int(segundos)
	if total >= 3600:
		return "%d:%02d:%02d" % [total / 3600, (total / 60) % 60, total % 60]
	return "%d:%02d" % [total / 60, total % 60]


func _rellenar() -> void:
	for hijo in _cabecera.get_children():
		hijo.queue_free()
	for hijo in _lista.get_children():
		_lista.remove_child(hijo)
		hijo.queue_free()
	var columnas: Array = COLUMNAS_RANKING if _ranking else COLUMNAS_MIAS
	_cabecera.add_child(_fila(columnas, columnas.map(func(c: Array) -> String: return c[0]), PaletaPortada.FLOJO))
	if _ranking:
		for r in Cuentas.ranking():
			var fila := _fila(columnas, [str(r.puesto), r.nick, _mago(r.mago), hasta_donde(r.victoria, r.piso),
				tiempo(r.segundos), r.fecha.left(10)], COLOR_MIO if r.es_yo else PaletaPortada.TEXTO)
			fila.set_meta("es_yo", r.es_yo)
			_lista.add_child(fila)
	else:
		for p in Cuentas.historial(LIMITE_MIAS):
			var resultado: String = RESULTADOS.get(p.resultado, p.resultado)
			if p.trucos:
				resultado += " (trucos)"
			elif p.jugadores > 1:
				resultado += " (cooperativo)"
			_lista.add_child(_fila(columnas, [resultado, _mago(p.mago), hasta_donde(p.resultado == "victoria", p.piso),
				tiempo(p.segundos), p.fecha.left(10)], PaletaPortada.TEXTO))
	if _lista.get_child_count() == 0:
		var vacio := Label.new()
		vacio.text = "Todavía no hay partidas."
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacio.add_theme_color_override("font_color", PaletaPortada.FLOJO)
		_lista.add_child(vacio)


## El retrato del mago con ese nombre, o el nombre si ya no hay ninguno asi (una
## partida de un mago que se ha quitado).
func _mago(nombre: String) -> Variant:
	if _iconos.has(nombre):
		return _iconos[nombre]
	for personaje in GestorProgreso.personajes:
		if personaje.nombre == nombre and personaje.retrato != null:
			var imagen := personaje.retrato.get_image()
			if imagen == null:
				return personaje.retrato
			imagen.decompress()
			var alto := int(ALTO_MAGO)
			imagen.resize(maxi(1, roundi(imagen.get_width() * alto / float(imagen.get_height()))), alto,
				Image.INTERPOLATE_LANCZOS)
			var icono := ImageTexture.create_from_image(imagen)
			icono.set_meta("mago", nombre)
			_iconos[nombre] = icono
			return icono
	return nombre


## Cada valor, un texto o (el mago) una imagen.
func _fila(columnas: Array, textos: Array, color: Color) -> Control:
	var fila := HBoxContainer.new()
	fila.custom_minimum_size.y = ALTO_FILA
	# Tambien la de la cabecera, que va dentro de otra caja: sin esto se encoge y la
	# columna que se estira (Jugador, Resultado) se queda en nada.
	fila.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_theme_constant_override("separation", 8)
	for i in columnas.size():
		if textos[i] is Texture2D:
			var dibujo := TextureRect.new()
			dibujo.texture = textos[i]
			dibujo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			dibujo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			dibujo.custom_minimum_size = Vector2(columnas[i][1], ALTO_MAGO)
			dibujo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dibujo.tooltip_text = _nombre_de(textos[i])
			fila.add_child(dibujo)
			continue
		var etiqueta := Label.new()
		etiqueta.text = textos[i]
		etiqueta.add_theme_font_size_override("font_size", 18)
		etiqueta.add_theme_color_override("font_color", color)
		etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		etiqueta.clip_text = true
		etiqueta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var ancho: float = columnas[i][1]
		if ancho > 0.0:
			etiqueta.custom_minimum_size.x = ancho
		else:
			etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(etiqueta)
	return fila


func _nombre_de(retrato: Texture2D) -> String:
	return String(retrato.get_meta("mago", ""))


func _boton_pestana(texto: String, grupo: ButtonGroup) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.toggle_mode = true
	boton.button_group = grupo
	boton.custom_minimum_size = Vector2(170, 36)
	boton.add_theme_font_size_override("font_size", 17)
	return boton
