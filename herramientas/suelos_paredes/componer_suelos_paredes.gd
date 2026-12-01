extends SceneTree
## Compone los suelos y las paredes del castillo: las texturas CC0 de fuera del
## repositorio, tenidas y con su luz, y encima lo que dibuja en SVG
## generar_suelos_paredes.js (que es quien lanza este script; ver alli el porque de
## la mezcla). Escribe assets/castillo/piso_NN/{suelo,muro,cara}.png y el color_suelo
## de su estilo_borde.tres.
##
## Esta carpeta lleva .gdignore: el juego no lo importa ni lo mete en el .exe. Se
## ejecuta con -s y la ruta del archivo, como lo hace el .js.

## Luz de los suelos vectoriales de antes: la media de los tres pisos de cada zona
## (0,299 R + 0,587 G + 0,114 B de su color_suelo en main: 0,248, 0,251 y 0,268;
## 0,213, 0,217 y 0,213; 0,249, 0,242 y 0,239; 0,150, 0,158 y 0,149). Es la misma
## referencia contra la que generar_castillo.calibrar llevo los obstaculos de la zona
## (generar_zona, luz_suelo): el suelo nuevo puede ser como mucho un 8 % mas claro,
## o lo que estorba dejaria de leerse. No la del piso del medio: en el trono, con la
## del 11 (0,158), el suelo salia un 11 % mas claro que esa referencia.
const LUZ_ANTES := {"calabozos": 0.256, "cloacas": 0.214, "cripta": 0.243, "trono": 0.152}
const MAS_CLARO := 1.08

## La textura de cada zona: de donde sale, como se tine (oscuro, claro, cuanto,
## contraste) y, para el suelo, de que tamano es la baldosa. Las de la pared: cuantas
## piedras caben a lo ancho de la cara (1024), desde que altura de la textura se coge
## la franja y la luz de la cara y del muro (el muro, mucho mas oscuro que el suelo:
## es lo que no se pisa).
const ZONAS := {
	"calabozos": {
		"pisos": [1, 2, 3],
		"suelo": {"color": "stylized/suelo002/color.png", "ao": "stylized/suelo002/ao.png", "ao_fuerza": 0.75,
			"tinte": [Color(0.12, 0.13, 0.17), Color(0.62, 0.66, 0.76), 0.35, 1.3], "lado": 1024},
		"pared": {"color": "oga/c/ruin_wall_03.png", "tinte": [Color(0.10, 0.11, 0.14), Color(0.66, 0.69, 0.78), 0.55, 1.2],
			"veces": 6, "desde_y": 140.0, "luz_cara": 0.34, "luz_muro": 0.115},
	},
	"cloacas": {
		"pisos": [4, 5, 6],
		# Sin color de verdad: la foto es de piedra bajo el agua, mas viva que el resto.
		"suelo": {"color": "oga/underwaterstone.png", "apagar": 0.55,
			"tinte": [Color(0.07, 0.09, 0.06), Color(0.46, 0.44, 0.32), 0.35, 1.4],
			# A 768 y no a 1024: a 1024 los cantos salian el doble de grandes que las
			# losas de los calabozos.
			"lado": 768},
		# El ladrillo pintado a mano no empalma de lado a lado: se cose (cose()).
		"pared": {"color": "oga/handpaintedwall2.png", "coser": 40, "tinte": [Color(0.09, 0.07, 0.05), Color(0.50, 0.42, 0.30), 0.35, 1.1],
			"veces": 5, "desde_y": 0.0, "luz_cara": 0.30, "luz_muro": 0.10},
	},
	"cripta": {
		"pisos": [7, 8, 9],
		"pared": {"color": "oga/b/Textures_1/001_basecolor.png", "ao": "oga/b/Textures_1/001_ambientocclusion.png", "ao_fuerza": 0.8,
			"tinte": [Color(0.10, 0.08, 0.14), Color(0.62, 0.58, 0.72), 0.4, 1.3],
			"veces": 5, "desde_y": 185.0, "luz_cara": 0.34, "luz_muro": 0.105},
	},
	"trono": {
		"pisos": [10, 11, 12],
		# El mismo ladrillo que la cripta, mas morado y mas oscuro.
		"pared": {"color": "oga/b/Textures_1/001_basecolor.png", "ao": "oga/b/Textures_1/001_ambientocclusion.png", "ao_fuerza": 0.8,
			"tinte": [Color(0.08, 0.05, 0.11), Color(0.46, 0.32, 0.54), 0.6, 1.3],
			"veces": 5, "desde_y": 185.0, "luz_cara": 0.26, "luz_muro": 0.085},
	},
}

## Lo que cambia de un piso a otro de la zona (variante 0, 1 y 2), para que no sean
## tres pisos iguales: el suelo de textura se refleja o se gira y cambia un poco de
## color; la pared coge otra franja de la textura y el muro se gira. Los suelos y lo
## de encima de la cara cambian ademas en el .js.
const TONO_SUELO := {
	"calabozos": [Color(1, 1, 1), Color(0.98, 1.02, 0.97), Color(1.04, 0.99, 0.95)],
	"cloacas": [Color(1, 1, 1), Color(1.04, 1.0, 0.94), Color(0.95, 1.01, 1.04)],
}
const FRANJA_PISO := [0.0, 330.0, 610.0]

var origen := ""
var svg := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--svg="):
			svg = a.trim_prefix("--svg=")
		elif a.begins_with("--origen="):
			origen = a.trim_prefix("--origen=")
	if svg.is_empty() or origen.is_empty():
		push_error("Faltan --svg= y --origen= (lo lanza generar_suelos_paredes.js)")
		quit(1)
		return
	for zona in ZONAS:
		var z: Dictionary = ZONAS[zona]
		var pisos: Array = z.pisos
		var base_suelo: Image = null
		if z.has("suelo"):
			base_suelo = _textura(z.suelo, z.suelo.lado)
		var base_pared := _textura(z.pared, 1024)
		if z.pared.has("coser"):
			_cose(base_pared, z.pared.coser)
		for v in pisos.size():
			var piso: int = pisos[v]
			var suelo: Image
			if base_suelo != null:
				suelo = _variante(base_suelo, v)
				_multiplica(suelo, TONO_SUELO[zona][v])
				_a_luz(suelo, LUZ_ANTES[zona] * MAS_CLARO)
			else:
				suelo = _svg("suelo_%02d" % piso, 1024, 1024)
				# El dibujo propio solo se apaga si se pasa: aclararlo quemaria el oro.
				var k := minf(1.0, LUZ_ANTES[zona] * MAS_CLARO / _luz(suelo))
				_multiplica(suelo, Color(k, k, k))
			_guarda(piso, "suelo", suelo)
			_guarda(piso, "muro", _muro(base_pared, v, z.pared.luz_muro))
			_guarda(piso, "cara", _cara(piso, base_pared, z.pared, v))
			_pon_color_suelo(piso, suelo)
	quit()


## Abre una textura de origen y la deja tenida, cuadrada y del lado pedido.
func _textura(t: Dictionary, lado: int) -> Image:
	var img := _abre(t.color, lado)
	if t.has("ao"):
		_sombrea(img, _abre(t.ao, lado), t.ao_fuerza)
	if t.has("apagar"):
		_apaga(img, t.apagar)
	var tn: Array = t.tinte
	_tinte(img, tn[0], tn[1], tn[2], tn[3])
	return img


func _abre(ruta: String, lado: int) -> Image:
	var img := Image.load_from_file(origen.path_join(ruta))
	img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != lado:
		# Reducir mucho con Lanczos deja ruido en la piedra; trilineal lo promedia.
		img.resize(lado, lado, Image.INTERPOLATE_TRILINEAR if img.get_width() > lado else Image.INTERPOLATE_LANCZOS)
	return img


## Reflejar o girar una baldosa que empalma la deja empalmando.
func _variante(base: Image, v: int) -> Image:
	var img := base.duplicate() as Image
	if v == 1:
		img.flip_x()
	elif v == 2:
		img.rotate_90(CLOCKWISE)
	return img


## Lo de arriba del muro: la misma piedra a 512, girada en cada piso y muy oscura.
func _muro(base: Image, v: int, luz: float) -> Image:
	var img := base.duplicate() as Image
	img.resize(512, 512, Image.INTERPOLATE_TRILINEAR)
	for i in v:
		img.rotate_90(CLOCKWISE)
	_a_luz(img, luz)
	return img


## La cara de la pared de arriba (1024 x 72): una franja de la textura repetida
## 'veces' a lo ancho y, encima, lo del SVG. Se compone al doble y se reduce.
func _cara(piso: int, base: Image, p: Dictionary, v: int) -> Image:
	var veces: int = p.veces
	var tira := base.duplicate() as Image
	var lado := int(round(1024.0 / veces * 2.0))
	tira.resize(lado, lado, Image.INTERPOLATE_TRILINEAR)
	var desde := int((p.desde_y + FRANJA_PISO[v]) / 1024.0 * lado) - 26
	var cara := Image.create(lado * veces, 144, false, Image.FORMAT_RGBA8)
	for i in veces:
		for y in 144:
			cara.blit_rect(tira, Rect2i(0, posmod(desde + y, lado), lado, 1), Vector2i(i * lado, y))
	cara.resize(1024, 72, Image.INTERPOLATE_LANCZOS)
	_a_luz(cara, p.luz_cara)
	var encima := _svg("cara_%02d" % piso, 1024, 72)
	cara.blend_rect(encima, Rect2i(0, 0, 1024, 72), Vector2i.ZERO)
	return cara


func _svg(nombre: String, ancho: int, alto: int) -> Image:
	var img := Image.new()
	var error := img.load_svg_from_string(FileAccess.get_file_as_string(svg.path_join(nombre + ".svg")), 2.0)
	if error != OK:
		push_error("No se pudo pintar %s.svg" % nombre)
	img.resize(ancho, alto, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGBA8)
	return img


func _guarda(piso: int, que: String, img: Image) -> void:
	var ruta := "res://assets/castillo/piso_%02d/%s.png" % [piso, que]
	img.save_png(ruta)
	print("piso %02d %-5s %dx%d  luz %.3f" % [piso, que, img.get_width(), img.get_height(), _luz(img)])


## color_suelo del estilo: el color medio del suelo (lo usan los peligros, que se
## tinen con el, y la sala si no hubiera textura).
func _pon_color_suelo(piso: int, suelo: Image) -> void:
	var ruta := "res://assets/castillo/piso_%02d/estilo_borde.tres" % piso
	var texto := FileAccess.get_file_as_string(ruta)
	var media := _media(suelo)
	var linea := "color_suelo = Color(%.3f, %.3f, %.3f, 1.000)" % [media.r, media.g, media.b]
	var re := RegEx.create_from_string("color_suelo = Color\\([^)]*\\)")
	if re.search(texto) == null:
		push_error("%s no tiene color_suelo" % ruta)
		return
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(re.sub(texto, linea))
	f.close()


# ---------------------------------------------------------------- pixeles

func _luz(img: Image) -> float:
	var suma := 0.0
	var n := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			var c := img.get_pixel(x, y)
			suma += 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			n += 1
	return suma / n


func _media(img: Image) -> Color:
	var r := 0.0
	var g := 0.0
	var b := 0.0
	var n := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			var c := img.get_pixel(x, y)
			r += c.r
			g += c.g
			b += c.b
			n += 1
	return Color(r / n, g / n, b / n)


func _cada(img: Image, f: Callable) -> void:
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, f.call(img.get_pixel(x, y), x, y))


func _multiplica(img: Image, k: Color) -> void:
	_cada(img, func(c: Color, _x: int, _y: int) -> Color:
		return Color(minf(c.r * k.r, 1.0), minf(c.g * k.g, 1.0), minf(c.b * k.b, 1.0), c.a))


## Dos pasadas: lo que se recorta en 1 tras la primera baja la media.
func _a_luz(img: Image, quiero: float) -> void:
	for i in 2:
		var k := quiero / _luz(img)
		_multiplica(img, Color(k, k, k))


## Lleva cada pixel hacia un color entre 'oscuro' y 'claro' segun su brillo: la
## textura conserva su dibujo y coge los colores de la zona.
func _tinte(img: Image, oscuro: Color, claro: Color, cuanto: float, contraste: float) -> void:
	var m := _luz(img)
	_cada(img, func(c: Color, _x: int, _y: int) -> Color:
		var l := clampf(0.5 + ((0.299 * c.r + 0.587 * c.g + 0.114 * c.b) - m) / maxf(m, 0.01) * 0.5 * contraste, 0.0, 1.0)
		return c.lerp(oscuro.lerp(claro, l), cuanto))


func _sombrea(img: Image, ao: Image, fuerza: float) -> void:
	_cada(img, func(c: Color, x: int, y: int) -> Color:
		var a := lerpf(1.0, ao.get_pixel(x, y).r, fuerza)
		return Color(c.r * a, c.g * a, c.b * a, 1.0))


func _apaga(img: Image, saturacion: float) -> void:
	_cada(img, func(c: Color, _x: int, _y: int) -> Color:
		var l := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
		return Color(lerpf(l, c.r, saturacion), lerpf(l, c.g, saturacion), lerpf(l, c.b, saturacion), 1.0))


## Reparte el salto entre el borde derecho y el izquierdo en una franja a cada lado,
## para que la textura empalme a lo ancho.
func _cose(img: Image, franja: int) -> void:
	var w := img.get_width()
	for y in img.get_height():
		var a := img.get_pixel(0, y)
		var b := img.get_pixel(w - 1, y)
		var d := Color((b.r - a.r) * 0.5, (b.g - a.g) * 0.5, (b.b - a.b) * 0.5)
		for x in franja:
			var t := 1.0 - float(x) / franja
			var p := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(clampf(p.r + d.r * t, 0, 1), clampf(p.g + d.g * t, 0, 1), clampf(p.b + d.b * t, 0, 1), 1))
			p = img.get_pixel(w - 1 - x, y)
			img.set_pixel(w - 1 - x, y, Color(clampf(p.r - d.r * t, 0, 1), clampf(p.g - d.g * t, 0, 1), clampf(p.b - d.b * t, 0, 1), 1))
