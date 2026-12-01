## Una sala del piso: su suelo, sus muros con los huecos de las puertas y lo que
## pasa dentro (quien vive aqui, si esta cerrada, si ya se ha limpiado).
##
## Todo se construye por codigo, como antes los muros del piso: las medidas
## salen del .tres del piso y cambian en cada capa, asi que una escena fija no
## serviria de nada.
##
## COMO SE UNEN DOS SALAS:
## cada sala tiene un muro de GROSOR_MURO por fuera de su suelo, y las salas se
## colocan pegadas muro con muro. Entre dos vecinas queda una franja de dos
## muros, y la puerta es el mismo hueco abierto en los dos. Cada sala dibuja y
## cierra SU mitad del pasillo, asi que no hace falta que ninguna sepa nada de
## la otra: si una esta cerrada, el paso esta cerrado.
class_name Sala
extends Node2D

## Se emite cuando no queda ningun enemigo vivo dentro.
signal despejada(sala: Sala)
## Se emite cada vez que muere un enemigo de la sala. La usa la mecanica de
## objetos para que, alguna vez, suelte una ventaja.
signal enemigo_muerto(enemigo: Enemigo)
## Se emite al cerrarse las puertas con enemigos dentro: empieza la pelea. La
## usa el registro de partidas para medir cuanto dura cada sala.
signal pelea_empezada(sala: Sala)
## Cooperativo: el jugador de este ordenador ha entrado del todo en una sala
## con enemigos. La pelea no empieza sola: la empieza el anfitrion para todos
## (Cooperativo), y los que esten fuera aparecen dentro, como en Isaac.
signal quiere_pelea(sala: Sala)

## Cada cuanto se vuelve a pedir la pelea mientras el jugador sigue dentro
## esperando (si el anfitrion tenia otra en marcha).
const PEDIR_PELEA_CADA_MS: int = 500

## Grosor de cada muro. Generoso a proposito: con muros finos y velocidades
## altas el jugador puede atravesarlos (tunneling).
const GROSOR_MURO: float = 64.0
## Ancho del hueco de las puertas. El jugador mide 30 px: con 130 pasa sin
## tener que apuntar, que es lo que se espera de una puerta.
const ANCHO_PUERTA: float = 130.0
## Radio del agujero de bajada, en la sala de salida.
const RADIO_SALIDA: float = 46.0
## Capa de fisica de los muros. Los cierres de las puertas van en la misma:
## para el jugador una puerta cerrada es muro, y asi no hay que tocar su mascara.
const CAPA_MUROS: int = 2

# --- Arte del borde (herramientas/generar_bordes.py) ---
## La pared de cada piso es distinta (EstiloBorde). Esta es la que se usa si el
## .tres de un piso no dice ninguna.
const ESTILO_POR_DEFECTO := preload("res://assets/bordes/piso_03/estilo_borde.tres")
## Mide lo mismo que el hueco de la puerta (ANCHO_PUERTA x GROSOR_MURO). Es
## igual en todos los pisos: el hierro de las puertas es del que las puso.
const REJA := preload("res://assets/bordes/reja.png")
## Alto de la parte de los barrotes en reja.png (con sus dos travesanos); debajo van
## las puntas. En las puertas de los lados se repite para alargar los barrotes.
const BARROTES_REJA: float = 40.0
## Luz de la roca vista desde arriba. Algo apagada: es el marco de la sala, y
## lo que se mira es lo de dentro.
const LUZ_MURO: float = 0.78
## Cuanto tarda la franja del muro en fundirse con la roca oscura del fondo
## (la pinta el piso) por los lados sin puerta.
const FUNDIDO_MURO: float = 90.0
## Sombra en el filo del suelo: ancho y lo oscura que es junto a la pared. Es
## lo que hace que la sala se lea hundida entre paredes de roca y no como un
## suelo con rocas pegadas encima.
const SOMBRA_ANCHO: float = 52.0
const SOMBRA_FUERZA: float = 0.5
## Lo que tarda el rastrillo en bajar o subir del todo.
const DURACION_REJA: float = 0.22
## El dibujo de la bajada (EstiloBorde.bajada) mide esto por el diametro del
## agujero: trae su marco de piedra alrededor, y el hueco por el que se baja es
## el del agujero (RADIO_SALIDA).
const MEDIDA_BAJADA: float = 1.4

var celda: Vector2i = Vector2i.ZERO
var tipo: MapaSalas.Tipo = MapaSalas.Tipo.NORMAL
## Medidas del suelo, sin contar los muros.
var tamano: Vector2 = Vector2(1200.0, 700.0)
## Direcciones con puerta (Vector2i.UP, RIGHT...).
var puertas: Array[Vector2i] = []
## La puerta de esta sala que lleva a la sala secreta, mientras no se ha roto
## la pared que la tapa (ver esconder_puerta). ZERO si no tiene.
var puerta_secreta: Vector2i = Vector2i.ZERO
## La sala secreta, hasta que se descubre: ni se ve ni sale en el minimapa.
var oculta: bool = false
## Si el jugador ya ha estado dentro. Lo usa el minimapa.
var visitada: bool = false

var _color_suelo: Color = Color(0.16, 0.13, 0.12)
var _color_borde: Color = Color(0.55, 0.40, 0.28)
## La pared de este piso: su roca, sus pilares y sus piezas.
var _estilo: EstiloBorde = ESTILO_POR_DEFECTO
## La pared ya levantada (ver levantar_pared). Hasta entonces, null.
var _pared: ParedSala = null
## Cuanto ha bajado el rastrillo: 0 abierto, 1 cerrado. Se anima hacia
## _reja_objetivo en _process, que solo corre mientras se mueve.
var _reja: float = 0.0
## Puertas con pinchos al entrar: direccion -> hasta donde llegan hacia dentro.
var _fondo_trampa: Dictionary = {}
var _reja_objetivo: float = 0.0
var _cerrada: bool = false
## True desde que el jugador entra del todo por primera vez.
var _activada: bool = false
var _enemigos: Array[Enemigo] = []
## Cuantos nombres de red ha dado (ver registrar_enemigo).
var _ids_dados: int = 0
## Cooperativo: el anfitrion ya ha dicho que empieza la pelea (empezar_pelea).
var _pelea_autorizada: bool = false
var _ultima_peticion: int = -100000
var _cierres: Dictionary = {}
## Los trozos de pared que chocan: centro (x, y) y radio, en local. Ver
## anadir_roca_filo().
var _rocas_filo: Array[Vector3] = []
var _cuerpo_filo: StaticBody2D = null
## Las cajas de colision de las rocas y plataformas de dentro, en local. Las
## apunta el piso al colocarlas. Ver sacar_de_las_rocas().
var _rocas: Array[Rect2] = []
## Con que se levanto la pared: al romper la de la puerta secreta se vuelve a
## levantar igual, ya con la puerta (ver abrir_secreta).
var _semilla_pared: int = 0
## Golpes que lleva la pared de la puerta secreta, y sus grietas: listas de
## puntos, las primeras ya estan al empezar (la pista) y cada golpe ensena mas.
var _golpes_secreta: int = 0
var _grietas: Array[PackedVector2Array] = []
## La forma de la sala: los bloques macizos que se meten en ella (FormaSala).
## null = rectangular.
var _forma: FormaSala = null


## Monta la sala. La llama Piso justo despues de add_child().
func construir(celda_sala: Vector2i, tipo_sala: MapaSalas.Tipo, tamano_sala: Vector2,
		puertas_sala: Array[Vector2i], color_suelo: Color, color_borde: Color) -> void:
	celda = celda_sala
	tipo = tipo_sala
	tamano = tamano_sala
	puertas = puertas_sala
	_color_suelo = color_suelo
	_color_borde = color_borde
	# El muro se pinta repitiendo su textura, y eso hay que pedirlo.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	set_process(false)

	var muros := StaticBody2D.new()
	muros.name = "Muros"
	muros.collision_layer = CAPA_MUROS
	muros.collision_mask = 0
	add_child(muros)

	# Los cierres son un cuerpo aparte para poder encenderlos y apagarlos sin
	# tocar los muros de verdad.
	var cierres := StaticBody2D.new()
	cierres.name = "Cierres"
	cierres.collision_layer = CAPA_MUROS
	cierres.collision_mask = 0
	add_child(cierres)

	for direccion in MapaSalas.DIRECCIONES:
		var banda := _banda(direccion)
		if direccion in puertas:
			var hueco := _hueco(direccion)
			for trozo in _restar(banda, hueco, direccion):
				_anadir_forma(muros, trozo)
			# Abiertas al empezar. set_deferred no hace falta aqui porque la sala
			# se construye fuera del paso de fisica.
			_cierres[direccion] = _anadir_forma(cierres, hueco)
			_cierres[direccion].disabled = true
		else:
			_anadir_forma(muros, banda)
	# Al girar el movil la pared se vuelve a levantar: la cara va en la que
	# queda arriba en la pantalla (ver ParedSala).
	Vista.cambiada.connect(_al_girar_vista.unbind(1))
	queue_redraw()


func _al_girar_vista() -> void:
	if _pared != null:
		# Diferido, como al abrir la secreta: quitar y poner formas de
		# colision en mitad del paso de fisica hace quejarse al motor.
		_rehacer_pared.call_deferred()
	else:
		queue_redraw()


## Levanta la pared de roca que rodea la sala, con el estilo de su piso (ver
## ParedSala). La llama el piso despues de colocar las rocas de dentro: los
## bultos y los adornos de la pared las esquivan.
func levantar_pared(estilo: EstiloBorde, semilla: int) -> void:
	if estilo != null:
		_estilo = estilo
	_semilla_pared = semilla
	_pared = ParedSala.new()
	_pared.levantar(self, _estilo, semilla, _rocas)
	queue_redraw()


## La pared de esta sala: su roca, sus pilares y sus piezas.
func estilo_borde() -> EstiloBorde:
	return _estilo


## Apunta un trozo de la pared que choca: un circulo, en local. La pared se
## hace con muchos pegados a lo largo de su canto, y sus piezas grandes con
## uno cada una. Chocan como las rocas de dentro (su capa), asi que paran al
## jugador, sus bolas y los disparos enemigos.
##
## POR QUE HACE FALTA QUE CHOQUEN:
## el muro de verdad sigue siendo recto, justo en el borde del suelo. La pared
## se mete en la sala, y lo que se ve y no choca se atravesaria: el jugador
## tiene que poder fiarse de lo que ve.
func anadir_roca_filo(centro: Vector2, radio: float) -> void:
	if _cuerpo_filo == null:
		_cuerpo_filo = StaticBody2D.new()
		_cuerpo_filo.name = "Filo"
		_cuerpo_filo.collision_layer = Terreno.CAPA_ROCAS
		_cuerpo_filo.collision_mask = 0
		add_child(_cuerpo_filo)
	var forma := CollisionShape2D.new()
	var circulo := CircleShape2D.new()
	circulo.radius = radio
	forma.shape = circulo
	forma.position = centro
	_cuerpo_filo.add_child(forma)
	_rocas_filo.append(Vector3(centro.x, centro.y, radio))


## Le da a la sala su forma (ver FormaSala): sus bloques macizos chocan como las
## rocas (paran al jugador, sus bolas y los disparos enemigos) y se apuntan con
## ellas, asi que los enemigos los esquivan como a una roca (sacar_de_las_rocas)
## y nada se reparte encima (punto_al_azar, Piso.lugar_libre). La llama el piso
## despues de construir y antes de colocar las rocas.
func dar_forma(forma: FormaSala) -> void:
	_forma = forma
	if forma == null or forma.bloques.is_empty():
		return
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "Macizos"
	cuerpo.collision_layer = Terreno.CAPA_ROCAS
	cuerpo.collision_mask = 0
	add_child(cuerpo)
	for bloque in forma.bloques:
		var caja := forma.choque(bloque)
		_anadir_forma(cuerpo, caja)
		_rocas.append(caja)
	queue_redraw()


## La forma de la sala, o null si es rectangular.
func forma() -> FormaSala:
	return _forma


## True si algo de ese radio en ese punto (global) quedaria encima de un bloque
## macizo de la sala.
func pisa_macizo(punto_global: Vector2, radio: float) -> bool:
	return _en_macizo(to_local(punto_global), radio)


func _en_macizo(punto: Vector2, margen: float) -> bool:
	if _forma == null:
		return false
	for bloque in _forma.bloques:
		if bloque.grow(margen).has_point(punto):
			return true
	return false


## Apunta la caja de colision (global) de una roca o plataforma de dentro.
func registrar_roca(caja_global: Rect2) -> void:
	_rocas.append(Rect2(to_local(caja_global.position), caja_global.size))


## Olvida las rocas que haya en ese punto (global): se han roto (el rayo de
## fuego del jefe rompe los pilares de su sala).
func olvidar_roca(punto_global: Vector2) -> void:
	var punto := to_local(punto_global)
	_rocas.assign(_rocas.filter(func(caja: Rect2) -> bool: return not caja.has_point(punto)))


## El punto (global) mas cercano en el que algo de ese radio no queda dentro de
## ninguna roca de la sala.
##
## POR QUE HACE FALTA:
## los enemigos son areas y atraviesan las rocas, pero las rocas paran las
## bolas. Un enemigo a distancia retrocede al acercarte, y arrinconado contra
## el borde podria acabar metido en la pared: la bola chocaria con ella y
## no le llegaria nunca, y la sala no se abriria. Es preventivo: no se
## llego a ver pasar (la sala que no se abria en la prueba era otra cosa, el
## radio de la bola; ver BolaMagica.RADIO_CONTRA_ROCAS). Sacandolos de las
## rocas, a todo enemigo se le puede dar.
func sacar_de_las_rocas(punto_global: Vector2, radio: float) -> Vector2:
	var punto := to_local(punto_global)
	for roca in _rocas_filo:
		var centro := Vector2(roca.x, roca.y)
		var hacia := punto - centro
		var minimo := roca.z + radio
		if hacia.length() < minimo:
			# Justo en el centro no hay direccion: hacia el centro de la sala,
			# que es hacia donde queda sitio.
			var direccion := hacia.normalized() if hacia.length() > 0.01 else -centro.normalized()
			punto = centro + direccion * minimo
	for caja in _rocas:
		var grande := caja.grow(radio)
		if not grande.has_point(punto):
			continue
		# Por el lado mas cercano: es el empujon mas pequeno.
		var izquierda := punto.x - grande.position.x
		var derecha := grande.end.x - punto.x
		var arriba := punto.y - grande.position.y
		var abajo := grande.end.y - punto.y
		var menor := minf(minf(izquierda, derecha), minf(arriba, abajo))
		if menor == izquierda:
			punto.x = grande.position.x
		elif menor == derecha:
			punto.x = grande.end.x
		elif menor == arriba:
			punto.y = grande.position.y
		else:
			punto.y = grande.end.y
	return to_global(punto)


## True si algo de ese radio en ese punto (global) quedaria encima de una roca
## del filo.
func pisa_roca_filo(punto_global: Vector2, radio: float) -> bool:
	var punto := to_local(punto_global)
	for roca in _rocas_filo:
		if punto.distance_to(Vector2(roca.x, roca.y)) < roca.z + radio:
			return true
	return false


## Colores de la sala. Los peligros los usan para ser de la misma piedra.
func color_suelo() -> Color:
	return _color_suelo


func color_borde() -> Color:
	return _color_borde


## Suelo de la sala en coordenadas locales.
func rect_suelo() -> Rect2:
	return Rect2(-tamano * 0.5, tamano)


## Suelo de la sala en coordenadas del mundo. Lo usan la camara y las bolas.
func rect_suelo_global() -> Rect2:
	return Rect2(global_position - tamano * 0.5, tamano)


## El suelo y la mitad de muro que es de esta sala, en el mundo: la casilla
## entera. Lo usa la camara, para que se vea donde acaba la sala y por donde se
## sale, y lo usan las bolas, que se apagan al salir de aqui (asi disparar
## desde el umbral de la puerta tambien funciona).
func rect_con_muros() -> Rect2:
	return rect_suelo_global().grow(GROSOR_MURO)


## Punto del borde del suelo donde esta cada puerta, en local.
func punto_puerta(direccion: Vector2i) -> Vector2:
	return Vector2(direccion) * tamano * 0.5


## El agujero del suelo (Vacio) que tiene ese punto dentro, o null. 'margen'
## agranda (o, en negativo, encoge) cada agujero: los enemigos se apartan un
## poco mas alla del borde al andar, y solo caen si se meten de verdad.
func pozo_en(punto_global: Vector2, margen: float) -> Vacio:
	for hijo in get_children():
		var pozo := hijo as Vacio
		if pozo != null and pozo.rect_global().grow(margen).has_point(punto_global):
			return pozo
	return null


## True si ese punto (local) esta pegado a alguna puerta. Para que ni rocas ni
## enemigos aparezcan tapando la entrada a la sala.
func cerca_de_puerta(punto: Vector2, distancia: float) -> bool:
	for direccion in puertas:
		if punto.distance_to(punto_puerta(direccion)) < distancia:
			return true
	return false


## Un punto al azar del suelo, en local, a cierta distancia de las paredes y de
## los bloques macizos de su forma (FormaSala). Sin forma, el primero que sale,
## como siempre; con forma, el primero que no cae en un bloque (si en 12 no hay
## ninguno, el ultimo: quien lo pide mira despues si le vale).
func punto_al_azar(generador: RandomNumberGenerator, margen: float) -> Vector2:
	var medio := tamano * 0.5 - Vector2(margen, margen)
	var punto := Vector2.ZERO
	for _intento in 12:
		punto = Vector2(generador.randf_range(-medio.x, medio.x),
			generador.randf_range(-medio.y, medio.y))
		if not _en_macizo(punto, margen):
			break
	return punto


## La sala con el agujero de bajada: la de salida o, en el piso del jefe, la
## del jefe.
func tiene_bajada() -> bool:
	return tipo == MapaSalas.Tipo.SALIDA or tipo == MapaSalas.Tipo.JEFE


## Las salas normales y la de salida tienen enemigos. El inicio no, para no
## empezar un piso recibiendo golpes; la del objeto tampoco, porque es el premio
## por desviarse, no otra pelea.
func admite_enemigos() -> bool:
	return tipo == MapaSalas.Tipo.NORMAL or tipo == MapaSalas.Tipo.SALIDA


## Apunta un enemigo como vecino de esta sala. Lo llama la mecanica que los
## reparte, despues de colocarlo.
func registrar_enemigo(enemigo: Enemigo) -> void:
	# Su nombre en la red: el piso, la sala y el orden en que se apunta. Los
	# pisos salen de una semilla, asi que en todos los ordenadores sale el
	# mismo para el mismo enemigo. Las crias lo traen puesto del anfitrion.
	if enemigo.id_red == "":
		enemigo.id_red = "p%d:%d,%d#%d" % [GestorProgreso.piso_actual, celda.x, celda.y, _ids_dados]
		_ids_dados += 1
	_enemigos.append(enemigo)
	enemigo.muerto.connect(_al_morir_enemigo)
	# Duerme hasta que el jugador entre: si no, vendria a por el a traves de
	# los muros desde la sala de al lado.
	if not _activada:
		enemigo.dormir()


func enemigos_vivos() -> int:
	return _enemigos.size()


## Apunta que la puerta en esa direccion tiene pinchos al entrar, y hasta
## donde llegan hacia dentro. Lo pone la mecanica de peligros.
func anadir_trampa_puerta(direccion: Vector2i, fondo: float) -> void:
	_fondo_trampa[direccion] = fondo


## Hasta donde llegan los pinchos de esa puerta hacia dentro (0 si no hay). El
## piso lo usa para que quien cae por un agujero no reaparezca encima.
func fondo_trampa(direccion: Vector2i) -> float:
	return _fondo_trampa.get(direccion, 0.0)


## Una copia de la lista, para recorrerla mientras se mueren: al morir, cada
## enemigo se borra de la lista de verdad.
func enemigos() -> Array[Enemigo]:
	return _enemigos.duplicate()


## El enemigo de la sala mas cercano a ese punto que se pueda tocar, o null. Lo
## buscan lo que persigue: los proyectiles del mago verde y las bolas de algunas
## armas.
func enemigo_mas_cercano(punto: Vector2) -> Enemigo:
	var mejor: Enemigo = null
	var mejor_distancia := INF
	for enemigo in _enemigos:
		if not is_instance_valid(enemigo) or enemigo.is_queued_for_deletion() \
				or not enemigo.visible or not enemigo.es_tangible() or enemigo.fraccion_vida() <= 0.0:
			continue
		var distancia := punto.distance_squared_to(enemigo.global_position)
		if distancia < mejor_distancia:
			mejor_distancia = distancia
			mejor = enemigo
	return mejor


func esta_despejada() -> bool:
	return _enemigos.is_empty()


func esta_cerrada() -> bool:
	return _cerrada


func esta_activada() -> bool:
	return _activada


## El jugador acaba de entrar del todo. Si quedan enemigos, se cierran las
## puertas y se despiertan: no se sale hasta limpiar la sala.
##
## Solo la primera vez: una sala despejada se queda abierta para siempre, y una
## que no se ha limpiado no se puede dejar (tiene las puertas cerradas).
func activar() -> void:
	if _activada:
		return
	if Red.cooperativo() and not _pelea_autorizada and not esta_despejada():
		var ahora := Time.get_ticks_msec()
		if ahora - _ultima_peticion >= PEDIR_PELEA_CADA_MS:
			_ultima_peticion = ahora
			quiere_pelea.emit(self)
		return
	_activada = true
	visitada = true
	if esta_despejada():
		return
	cerrar_puertas(true)
	for enemigo in _enemigos:
		# En el juego un enemigo solo desaparece muriendo, y al morir sale de la
		# lista. La guarda es por si algun dia algo lo quita de otra forma:
		# despertar a un nodo liberado revienta el juego.
		if is_instance_valid(enemigo):
			enemigo.despertar()
	pelea_empezada.emit(self)


## Cooperativo: el anfitrion dice que empieza la pelea de esta sala, en
## todos los ordenadores a la vez.
func empezar_pelea() -> void:
	_pelea_autorizada = true
	activar()


## El jugador se asoma a la sala (ya esta en ella, aunque sea en el umbral)
## o se va sin haber entrado del todo.
##
## POR QUE NO ESPERAR A activar(): las puertas se cierran al entrar del todo,
## para que el rastrillo no caiga encima del jugador. Si los enemigos
## esperaban a eso, desde el umbral se les veia congelados, y se les podia
## disparar sin que hicieran nada (Matias, 2026-10-09). Despiertan al
## asomarse; si el jugador se va sin entrar, se vuelven a dormir, para que no
## le esperen pegados a la puerta.
func asomar(dentro: bool) -> void:
	if _activada:
		return
	for enemigo in _enemigos:
		if is_instance_valid(enemigo):
			if dentro:
				enemigo.despertar()
			else:
				enemigo.dormir()


## True si el circulo (centro global, radio) cabe entero en el suelo. Las
## puertas solo se cierran cuando el jugador ha entrado del todo: si se
## cerraran con medio cuerpo en el hueco, el cierre naceria encima de el.
func contiene_del_todo(centro_global: Vector2, radio: float) -> bool:
	return rect_suelo_global().grow(-radio).has_point(centro_global)


## Cierra o abre todas las puertas.
##
## set_deferred porque esto se llama desde el paso de fisica (el jugador acaba
## de cruzar el umbral), y encender una forma de colision en mitad de ese paso
## hace que el motor se queje.
func cerrar_puertas(cerrar: bool) -> void:
	# Solo si de verdad cambian: abrir una sala que ya esta abierta no suena.
	if cerrar != _cerrada:
		Sonido.tocar(&"puertas_cierran" if cerrar else &"puertas_abren")
	_cerrada = cerrar
	for direccion in _cierres:
		# La escondida esta siempre cerrada: abrirla al limpiar la sala dejaria
		# un paso invisible por la pared.
		if direccion == puerta_secreta:
			continue
		_cierres[direccion].set_deferred("disabled", not cerrar)
	# El cierre choca ya; el rastrillo baja (o sube) en un momento. Verlo
	# moverse es lo que dice "te han encerrado" y "ya puedes salir".
	_reja_objetivo = 1.0 if cerrar else 0.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_reja = move_toward(_reja, _reja_objetivo, delta / DURACION_REJA)
	queue_redraw()
	if is_equal_approx(_reja, _reja_objetivo):
		# Justo al valor: "casi 0" dejaba el rastrillo con una millonesima
		# bajada, que no se ve pero cuenta como bajado.
		_reja = _reja_objetivo
		set_process(false)


func _al_morir_enemigo(enemigo: Enemigo) -> void:
	_enemigos.erase(enemigo)
	enemigo_muerto.emit(enemigo)
	if _enemigos.is_empty():
		cerrar_puertas(false)
		despejada.emit(self)


# --- Puerta secreta ----------------------------------------------------------

## Golpes que aguanta la pared de la puerta secreta antes de romperse.
const GOLPES_SECRETA: int = 3
## Grietas que tiene esa pared antes de darle (la pista: se ven si se mira
## bien) y las que salen con cada golpe.
const GRIETAS_PISTA: int = 3
const GRIETAS_POR_GOLPE: int = 3
## Hasta donde cuenta un disparo como dado a esa pared: lo que se mete la
## pared en la sala y un poco mas (hacia dentro), y algo mas que el hueco
## (a lo largo).
const ZONA_SECRETA_DENTRO: float = 110.0
const ZONA_SECRETA_LADO: float = 30.0


## Esconde la puerta de esta sala que da a la sala secreta. La puerta existe
## (el mapa la tiene, y nada se pone delante de ella), pero hasta que se rompa
## la pared: su cierre esta puesto, no se pinta, y la pared pasa por encima
## (ParedSala la trata como pared, salvo para lo que se reparte al azar).
## La llama Piso justo despues de construir, antes de levantar la pared.
func esconder_puerta(direccion: Vector2i) -> void:
	puerta_secreta = direccion
	_cierres[direccion].disabled = false
	queue_redraw()


## Las puertas que se ven: todas menos la secreta mientras no se descubra.
func puertas_visibles() -> Array[Vector2i]:
	if puerta_secreta == Vector2i.ZERO:
		return puertas
	var visibles: Array[Vector2i] = puertas.duplicate()
	visibles.erase(puerta_secreta)
	return visibles


func tiene_puerta_secreta() -> bool:
	return puerta_secreta != Vector2i.ZERO


## Un disparo del jugador se ha apagado en 'punto_global' (BolaMagica.apagada,
## via Piso). Si ha sido contra la pared de la puerta secreta, cuenta: mas
## grietas, y al GOLPES_SECRETA se rompe. Devuelve true si se acaba de romper.
func golpear_secreta(punto_global: Vector2) -> bool:
	if puerta_secreta == Vector2i.ZERO or not _zona_secreta().has_point(to_local(punto_global)):
		return false
	_golpes_secreta += 1
	queue_redraw()
	_soltar_polvo(puerta_secreta, 0.35)
	if _golpes_secreta < GOLPES_SECRETA:
		Sonido.tocar(&"golpe_enemigo")
		return false
	abrir_secreta()
	return true


## Rompe la pared de la puerta secreta: se quita su cierre (salvo que la sala
## este en plena pelea: entonces se abre con las demas) y la pared se vuelve a
## levantar, con la misma semilla y ya con la puerta. Lo que ParedSala reparte
## al azar contaba ya con esa puerta, asi que todo sale igual menos el trozo
## de delante de ella, que ahora se abre.
func abrir_secreta() -> void:
	if puerta_secreta == Vector2i.ZERO:
		return
	var direccion := puerta_secreta
	# El polvo, antes de olvidar donde estaba la puerta: sale de su canto.
	_soltar_polvo(direccion, 1.0)
	puerta_secreta = Vector2i.ZERO
	_grietas.clear()
	_cierres[direccion].set_deferred("disabled", not _cerrada)
	Sonido.tocar(&"pisoton")
	# Diferido: esto llega desde el paso de fisica (la bola se acaba de
	# apagar), y quitar y poner formas de colision ahi hace quejarse al motor.
	_rehacer_pared.call_deferred()


func _rehacer_pared() -> void:
	if _cuerpo_filo != null:
		_cuerpo_filo.queue_free()
		_cuerpo_filo = null
	_rocas_filo.clear()
	if _pared != null:
		_pared = ParedSala.new()
		_pared.levantar(self, _estilo, _semilla_pared, _rocas)
	queue_redraw()


## La zona de la pared escondida, en local: el hueco de la puerta en el muro y
## lo que hay delante, que es donde se apaga un disparo que le da.
func _zona_secreta() -> Rect2:
	var d := puerta_secreta
	var lado := ZONA_SECRETA_LADO
	var dentro := ZONA_SECRETA_DENTRO
	return _hueco(d).grow_individual(
		dentro if d == Vector2i.RIGHT else (lado if d.y != 0 else 0.0),
		dentro if d == Vector2i.DOWN else (lado if d.x != 0 else 0.0),
		dentro if d == Vector2i.LEFT else (lado if d.y != 0 else 0.0),
		dentro if d == Vector2i.UP else (lado if d.x != 0 else 0.0))


## Donde esta, en local, el canto de la pared delante de la puerta escondida:
## de ahi salen las grietas y el polvo.
func _canto_secreta(d: Vector2i) -> Vector2:
	if _pared == null:
		return punto_puerta(d)
	return _pared.punto(d, 0.0, _pared.entrada_en(d, 0.0))


func _soltar_polvo(direccion: Vector2i, fuerza: float) -> void:
	var polvo := Escombros.new()
	polvo.ancho = lerpf(30.0, Sala.ANCHO_PUERTA, fuerza)
	polvo.color = _estilo.color_luz
	add_child(polvo)
	polvo.position = _canto_secreta(direccion)


## Las grietas de la pared escondida: unas pocas finas desde el principio (si
## se mira, hay algo raro en esa pared) y mas, y mas marcadas, con cada golpe.
## Se sacan una vez, con semilla de la casilla: siempre las mismas.
func _pintar_grietas() -> void:
	if _grietas.is_empty():
		_trazar_grietas()
	var cuantas := mini(_grietas.size(), GRIETAS_PISTA + _golpes_secreta * GRIETAS_POR_GOLPE)
	var fuerza := clampf(0.6 + _golpes_secreta * 0.15, 0.0, 1.0)
	for i in cuantas:
		var grieta := _grietas[i]
		draw_polyline(grieta, Color(0.05, 0.03, 0.02, fuerza), 2.5 if i < GRIETAS_PISTA else 3.0, true)
		# Un filo claro al lado: la grieta se lee como un corte, no como una raya.
		var luz := PackedVector2Array()
		for punto_grieta in grieta:
			luz.append(punto_grieta + Vector2(1.5, 1.5))
		draw_polyline(luz, Color(1.0, 0.95, 0.85, fuerza * 0.35), 1.0, true)


func _trazar_grietas() -> void:
	var generador := RandomNumberGenerator.new()
	generador.seed = hash(celda) + 5381
	var d := Vector2(puerta_secreta)
	# Hacia fuera (hacia la roca) y a lo largo de la pared.
	var a_lo_largo := Vector2(-d.y, d.x)
	var origen := _canto_secreta(puerta_secreta)
	for i in GRIETAS_PISTA + GOLPES_SECRETA * GRIETAS_POR_GOLPE:
		var abierta := 1.0 + i * 0.25
		var punto_grieta := origen + a_lo_largo * generador.randf_range(-40.0, 40.0) * abierta \
			- d * generador.randf_range(-4.0, 8.0)
		var grieta := PackedVector2Array([punto_grieta])
		for _tramo in generador.randi_range(3, 5):
			var paso := d * generador.randf_range(5.0, 11.0) \
				+ a_lo_largo * generador.randf_range(-9.0, 9.0)
			punto_grieta += paso
			grieta.append(punto_grieta)
		_grietas.append(grieta)


# --- Geometria de los muros ------------------------------------------------

## La franja de muro de un lado, por fuera del suelo. Se alarga GROSOR_MURO por
## cada extremo para que las esquinas queden tapadas: sin eso, en cada esquina
## habria un hueco cuadrado por el que colarse.
func _banda(direccion: Vector2i) -> Rect2:
	var medio := tamano * 0.5
	var g := GROSOR_MURO
	match direccion:
		Vector2i.UP:
			return Rect2(-medio.x - g, -medio.y - g, tamano.x + g * 2.0, g)
		Vector2i.DOWN:
			return Rect2(-medio.x - g, medio.y, tamano.x + g * 2.0, g)
		Vector2i.LEFT:
			return Rect2(-medio.x - g, -medio.y - g, g, tamano.y + g * 2.0)
		_:
			return Rect2(medio.x, -medio.y - g, g, tamano.y + g * 2.0)


## El hueco de la puerta dentro de la franja de ese lado, centrado.
func _hueco(direccion: Vector2i) -> Rect2:
	var banda := _banda(direccion)
	if direccion == Vector2i.UP or direccion == Vector2i.DOWN:
		return Rect2(-ANCHO_PUERTA * 0.5, banda.position.y, ANCHO_PUERTA, banda.size.y)
	return Rect2(banda.position.x, -ANCHO_PUERTA * 0.5, banda.size.x, ANCHO_PUERTA)


## Los dos trozos de franja que quedan a los lados del hueco.
func _restar(banda: Rect2, hueco: Rect2, direccion: Vector2i) -> Array[Rect2]:
	if direccion == Vector2i.UP or direccion == Vector2i.DOWN:
		return [
			Rect2(banda.position.x, banda.position.y,
				hueco.position.x - banda.position.x, banda.size.y),
			Rect2(hueco.end.x, banda.position.y, banda.end.x - hueco.end.x, banda.size.y),
		]
	return [
		Rect2(banda.position.x, banda.position.y,
			banda.size.x, hueco.position.y - banda.position.y),
		Rect2(banda.position.x, hueco.end.y, banda.size.x, banda.end.y - hueco.end.y),
	]


func _anadir_forma(cuerpo: StaticBody2D, rect: Rect2) -> CollisionShape2D:
	var forma := CollisionShape2D.new()
	var rectangulo := RectangleShape2D.new()
	rectangulo.size = rect.size
	forma.shape = rectangulo
	forma.position = rect.get_center()
	cuerpo.add_child(forma)
	return forma


# --- Pintado ----------------------------------------------------------------

func _draw() -> void:
	_pintar_muro()
	var suelo := rect_suelo()
	# Sin linea de limite: el borde del suelo lo tapa la pared, que choca, y es
	# ella la que dice donde acaba la sala. Una raya recta por debajo delataria
	# el cuadrado.
	_pintar_suelo(suelo, 0.0)
	if _pared != null:
		_pared.pintar(self, color_muro())
	else:
		_pintar_sombra_filo()
	# Despues de la pared: los bloques de las esquinas la tapan y siguen su roca.
	if _forma != null:
		_forma.pintar(self, _estilo, position, color_muro())

	if puerta_secreta != Vector2i.ZERO:
		_pintar_grietas()

	for direccion in puertas_visibles():
		# El suelo del pasillo, en la mitad que es de esta sala, algo mas oscuro
		# (ya esta dentro de la roca). Se alarga unos pixeles hacia dentro para
		# que no quede una rendija entre el suelo de la sala y el del pasillo.
		var hueco := _hueco(direccion).grow_individual(
			4.0 if direccion == Vector2i.RIGHT else 0.0,
			4.0 if direccion == Vector2i.DOWN else 0.0,
			4.0 if direccion == Vector2i.LEFT else 0.0,
			4.0 if direccion == Vector2i.UP else 0.0)
		_pintar_suelo(hueco, 0.12)
		_pintar_sombra_pasillo(direccion)
		if _reja > 0.0:
			_pintar_reja(direccion)
		_pintar_pilares(direccion)

	if tiene_bajada():
		_pintar_salida()


## El suelo: el del piso (EstiloBorde.suelo), alineado con el mundo como la roca
## del muro, para que siga sin corte de la sala al pasillo de la puerta y de
## una sala a la de al lado. 'oscuro' lo apaga (el pasillo ya esta dentro de la
## pared). Sin textura, el color liso de antes.
func _pintar_suelo(caja: Rect2, oscuro: float) -> void:
	if _estilo.suelo == null:
		draw_rect(caja, _color_suelo.darkened(oscuro))
		return
	var puntos := PackedVector2Array([caja.position, Vector2(caja.end.x, caja.position.y), caja.end,
		Vector2(caja.position.x, caja.end.y)])
	var tam := _estilo.suelo.get_size()
	var uvs := PackedVector2Array()
	for punto in puntos:
		uvs.append(ParedSala.uv_muro(position + punto, tam))
	var luz := Color(1.0 - oscuro, 1.0 - oscuro, 1.0 - oscuro, 1.0)
	draw_polygon(puntos, PackedColorArray([luz, luz, luz, luz]), uvs, _estilo.suelo)


## La roca maciza de detras del borde: la franja del muro entera, y por los
## lados sin puerta un fundido hacia la roca oscura del fondo, que pinta el
## piso. Asi la sala queda como lo unico iluminado y la roca se hunde en la
## oscuridad al alejarse.
##
## SE PINTA ALINEADA CON EL MUNDO, NO CON LA SALA:
## las coordenadas de la textura salen de la posicion en el piso. Asi la roca
## sigue igual de una sala a otra y la del fondo casa con la de la franja: los
## trozos que se pisan (el fundido de una sala con el de la que tiene en
## diagonal) son la misma roca en el mismo sitio, y no se nota. Con cada sala
## repitiendo la textura desde su esquina, en esos cruces salian cortes rectos.
func _pintar_muro() -> void:
	var zona := rect_suelo().grow(GROSOR_MURO)
	var color := color_muro()
	var nada := Color(color.r, color.g, color.b, 0.0)
	_poligono_muro([zona.position, Vector2(zona.end.x, zona.position.y), zona.end,
		Vector2(zona.position.x, zona.end.y)], [color, color, color, color])

	var f := FUNDIDO_MURO
	var a := zona.position
	var b := zona.end
	var puertas := puertas_visibles()
	# Un fundido por cada lado sin puerta, y en las esquinas un cuarto que
	# se apaga hacia fuera, para que no quede un escalon.
	if not Vector2i.UP in puertas:
		_poligono_muro([Vector2(a.x, a.y - f), Vector2(b.x, a.y - f), Vector2(b.x, a.y), a],
			[nada, nada, color, color])
	if not Vector2i.DOWN in puertas:
		_poligono_muro([Vector2(a.x, b.y), b, Vector2(b.x, b.y + f), Vector2(a.x, b.y + f)],
			[color, color, nada, nada])
	if not Vector2i.LEFT in puertas:
		_poligono_muro([Vector2(a.x - f, a.y), a, Vector2(a.x, b.y), Vector2(a.x - f, b.y)],
			[nada, color, color, nada])
	if not Vector2i.RIGHT in puertas:
		_poligono_muro([Vector2(b.x, a.y), Vector2(b.x + f, a.y), Vector2(b.x + f, b.y), b],
			[color, nada, nada, color])
	for esquina in [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]:
		var sx := -1.0 if esquina.x == a.x else 1.0
		var sy := -1.0 if esquina.y == a.y else 1.0
		_poligono_muro([esquina, esquina + Vector2(sx * f, 0.0), esquina + Vector2(sx * f, sy * f),
			esquina + Vector2(0.0, sy * f)], [color, nada, nada, nada])


## Tinte de la roca del muro vista desde arriba. La textura ya trae el color
## de su capa: esto solo la apaga un poco (LUZ_MURO). El piso lo usa tambien
## para la roca del fondo, mas oscura todavia.
func color_muro() -> Color:
	return Color(LUZ_MURO, LUZ_MURO, LUZ_MURO, 1.0)


## Un poligono con la textura del muro, alineada con el mundo (ver _pintar_muro).
func _poligono_muro(puntos: Array, colores: Array) -> void:
	var tam := _estilo.muro.get_size()
	var uvs := PackedVector2Array()
	for punto: Vector2 in puntos:
		uvs.append(ParedSala.uv_muro(position + punto, tam))
	draw_polygon(PackedVector2Array(puntos), PackedColorArray(colores), uvs, _estilo.muro)


## Sombra por dentro del filo del suelo, de oscura junto a la pared a nada.
## Delante de las puertas no hay: por ahi el suelo sigue.
func _pintar_sombra_filo() -> void:
	var puertas := puertas_visibles()
	var medio := tamano * 0.5
	for direccion in MapaSalas.DIRECCIONES:
		var horizontal := direccion == Vector2i.UP or direccion == Vector2i.DOWN
		var largo := medio.x if horizontal else medio.y
		var tramos: Array[Vector2] = [Vector2(-largo, largo)]
		if direccion in puertas:
			tramos = [Vector2(-largo, -ANCHO_PUERTA * 0.5), Vector2(ANCHO_PUERTA * 0.5, largo)]
		for tramo in tramos:
			_franja_sombra(direccion, tramo.x, tramo.y)


## Una franja de sombra pegada al lado 'direccion' del suelo, de 'desde' a
## 'hasta' a lo largo de ese lado.
func _franja_sombra(direccion: Vector2i, desde: float, hasta: float) -> void:
	var medio := tamano * 0.5
	var oscuro := Color(0.0, 0.0, 0.0, SOMBRA_FUERZA)
	var nada := Color(0.0, 0.0, 0.0, 0.0)
	var puntos: PackedVector2Array
	match direccion:
		Vector2i.UP:
			puntos = [Vector2(desde, -medio.y), Vector2(hasta, -medio.y),
				Vector2(hasta, -medio.y + SOMBRA_ANCHO), Vector2(desde, -medio.y + SOMBRA_ANCHO)]
		Vector2i.DOWN:
			puntos = [Vector2(desde, medio.y), Vector2(hasta, medio.y),
				Vector2(hasta, medio.y - SOMBRA_ANCHO), Vector2(desde, medio.y - SOMBRA_ANCHO)]
		Vector2i.LEFT:
			puntos = [Vector2(-medio.x, desde), Vector2(-medio.x, hasta),
				Vector2(-medio.x + SOMBRA_ANCHO, hasta), Vector2(-medio.x + SOMBRA_ANCHO, desde)]
		_:
			puntos = [Vector2(medio.x, desde), Vector2(medio.x, hasta),
				Vector2(medio.x - SOMBRA_ANCHO, hasta), Vector2(medio.x - SOMBRA_ANCHO, desde)]
	draw_polygon(puntos, PackedColorArray([oscuro, oscuro, nada, nada]))


## Sombra en los dos lados del pasillo de una puerta: sus paredes son roca.
func _pintar_sombra_pasillo(direccion: Vector2i) -> void:
	var hueco := _hueco(direccion)
	var ancho := 16.0
	var oscuro := Color(0.0, 0.0, 0.0, SOMBRA_FUERZA)
	var nada := Color(0.0, 0.0, 0.0, 0.0)
	if direccion == Vector2i.UP or direccion == Vector2i.DOWN:
		var y0 := hueco.position.y
		var y1 := hueco.end.y
		var x0 := hueco.position.x
		var x1 := hueco.end.x
		draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x0 + ancho, y0),
			Vector2(x0 + ancho, y1), Vector2(x0, y1)]), PackedColorArray([oscuro, nada, nada, oscuro]))
		draw_polygon(PackedVector2Array([Vector2(x1, y0), Vector2(x1 - ancho, y0),
			Vector2(x1 - ancho, y1), Vector2(x1, y1)]), PackedColorArray([oscuro, nada, nada, oscuro]))
	else:
		var x0 := hueco.position.x
		var x1 := hueco.end.x
		var y0 := hueco.position.y
		var y1 := hueco.end.y
		draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x0, y0 + ancho),
			Vector2(x1, y0 + ancho), Vector2(x1, y0)]), PackedColorArray([oscuro, nada, nada, oscuro]))
		draw_polygon(PackedVector2Array([Vector2(x0, y1), Vector2(x0, y1 - ancho),
			Vector2(x1, y1 - ancho), Vector2(x1, y1)]), PackedColorArray([oscuro, nada, nada, oscuro]))


## El rastrillo de una puerta, bajado lo que diga _reja. Sale desde fuera de la
## sala hacia dentro, con las puntas por delante.
##
## Se dibuja en el espacio de la puerta: el mismo rastrillo girado para que
## las puntas miren siempre hacia la sala, como las puertas de Isaac.
## El rastrillo, que baja desde arriba de la pantalla (Matias, 2026-12-01). En las
## puertas de arriba y abajo, de pie: barrotes verticales y puntas hacia abajo. En las
## de los lados, barras horizontales de lado a lado del hueco, sin puntas, como una
## ventana con rejas (antes salia la de arriba girada, con las puntas hacia la sala).
## En vertical (Vista) se pinta en la pantalla, como los pilares.
func _pintar_reja(direccion: Vector2i) -> void:
	var giro := Vista.giro
	var hueco := _hueco(direccion)
	var tumbado := absf(sin(giro)) > 0.5
	var medida := Vector2(hueco.size.y, hueco.size.x) if tumbado else hueco.size
	var caja := Rect2(hueco.get_center().rotated(-giro) - medida * 0.5, medida)
	var visible_alto := caja.size.y * _reja
	if visible_alto <= 0.0:
		return
	draw_set_transform(Vector2.ZERO, giro)
	# Fondo oscuro detras de los barrotes: por el hueco ya no se ve el pasillo.
	draw_rect(Rect2(caja.position, Vector2(caja.size.x, visible_alto)), Color(0.03, 0.02, 0.02, 0.55))
	if caja.size.y > caja.size.x:
		_reja_de_lado(caja, visible_alto, giro)
		draw_set_transform(Vector2.ZERO)
		return
	var tam := REJA.get_size()
	# Los pixeles de la textura salen a su tamano (es de 130 x 64, lo que mide el hueco
	# de arriba): de ancho se coge lo que cabe, centrado.
	var ancho_fuente := minf(caja.size.x, tam.x)
	var x_fuente := (tam.x - ancho_fuente) * 0.5
	# Abajo del todo (en el borde que baja) van las puntas; encima, los barrotes.
	var abajo := caja.position.y + visible_alto
	var puntas := minf(tam.y - BARROTES_REJA, caja.size.y)
	_trozo_reja(caja, Rect2(x_fuente, tam.y - puntas, ancho_fuente, puntas), abajo - puntas)
	var y := abajo - puntas
	while y > caja.position.y + 0.01:
		var alto := minf(BARROTES_REJA, caja.size.y)
		_trozo_reja(caja, Rect2(x_fuente, BARROTES_REJA - alto, ancho_fuente, alto), y - alto)
		y -= alto
	draw_set_transform(Vector2.ZERO)


## La de una puerta de los lados: la parte de los barrotes de reja.png girada un cuarto
## de vuelta, asi los barrotes quedan acostados y los travesanos de pie, repetida a lo
## ancho del hueco. Al bajar se ve su parte de abajo, como el rastrillo de arriba.
func _reja_de_lado(caja: Rect2, visible_alto: float, giro: float) -> void:
	var largo := minf(visible_alto, REJA.get_size().x)
	var x := 0.0
	while x < caja.size.x - 0.01:
		var ancho := minf(BARROTES_REJA, caja.size.x - x)
		# Girado +90 grados: x de la textura hacia abajo en la pantalla, y hacia la
		# izquierda. El origen es la esquina de arriba a la derecha de este trozo.
		var origen := Vector2(caja.position.x + x + ancho, caja.position.y)
		draw_set_transform(origen.rotated(giro), giro + PI * 0.5)
		draw_texture_rect_region(REJA, Rect2(0.0, 0.0, largo, ancho),
			Rect2(REJA.get_size().x - largo, 0.0, largo, ancho))
		x += ancho


## Un trozo de la textura del rastrillo puesto con su parte de arriba en 'y', sin lo
## que asome por encima del hueco (aun dentro del muro).
func _trozo_reja(caja: Rect2, fuente: Rect2, y: float) -> void:
	var recorte := maxf(caja.position.y - y, 0.0)
	if recorte >= fuente.size.y:
		return
	var ancho := caja.size.x
	draw_texture_rect_region(REJA,
		Rect2(caja.position.x, y + recorte, ancho, fuente.size.y - recorte),
		Rect2(fuente.position.x, fuente.position.y + recorte, fuente.size.x, fuente.size.y - recorte))


## Un pilar a cada lado de la puerta, de pie en la franja del muro. Con la
## base en el filo del suelo para las puertas de arriba y abajo; en las de los
## lados, uno encima y otro debajo del hueco.
##
## Arriba, abajo y los lados son los de la pantalla: en vertical (Vista) la
## sala se ve girada, y los pilares se colocan y se pintan en la pantalla, de
## pie, como si la sala fuera asi de alta. Si no, salian tumbados.
func _pintar_pilares(direccion: Vector2i) -> void:
	var pilar := _estilo.pilar
	var tam := pilar.get_size()
	var giro := Vista.giro
	var lado := Vector2i(Vector2(direccion).rotated(-giro).round())
	var medio := (tamano * 0.5).rotated(-giro).abs()
	var centro_hueco := _hueco(direccion).get_center().rotated(-giro)
	var sitios: Array[Rect2] = []
	match lado:
		Vector2i.UP:
			for signo in [-1.0, 1.0]:
				var x: float = signo * (ANCHO_PUERTA + tam.x) * 0.5
				sitios.append(Rect2(x - tam.x * 0.5, -medio.y - tam.y + 10.0, tam.x, tam.y))
		Vector2i.DOWN:
			for signo in [-1.0, 1.0]:
				var x: float = signo * (ANCHO_PUERTA + tam.x) * 0.5
				sitios.append(Rect2(x - tam.x * 0.5, medio.y - 8.0, tam.x, tam.y))
		_:
			var x := centro_hueco.x - tam.x * 0.5
			sitios.append(Rect2(x, -ANCHO_PUERTA * 0.5 - tam.y - 2.0, tam.x, tam.y))
			sitios.append(Rect2(x, ANCHO_PUERTA * 0.5 - 6.0, tam.x, tam.y))
	draw_set_transform(Vector2.ZERO, giro)
	for sitio in sitios:
		draw_texture_rect(pilar, sitio, false)
	draw_set_transform(Vector2.ZERO)


## El agujero de bajada. Mientras la sala tiene enemigos esta tapado: se ve
## donde esta, pero no se puede usar hasta limpiar la sala.
func _pintar_salida() -> void:
	# La del piso, si tiene (en el castillo, unas escaleras y su trampilla):
	# de pie en la pantalla, como los pilares.
	var dibujo := _estilo.bajada if esta_despejada() else _estilo.bajada_tapada
	if dibujo != null:
		var lado := RADIO_SALIDA * 2.0 * MEDIDA_BAJADA
		draw_set_transform(Vector2.ZERO, Vista.giro)
		draw_texture_rect(dibujo, Rect2(-Vector2.ONE * lado * 0.5, Vector2.ONE * lado), false)
		draw_set_transform(Vector2.ZERO)
		return
	if esta_despejada():
		draw_circle(Vector2.ZERO, RADIO_SALIDA, Color(0.05, 0.03, 0.03, 0.9))
		draw_arc(Vector2.ZERO, RADIO_SALIDA, 0.0, TAU, 32, _color_borde, 4.0, true)
		draw_arc(Vector2.ZERO, RADIO_SALIDA * 0.55, 0.0, TAU, 24,
			Color(_color_borde.r, _color_borde.g, _color_borde.b, 0.5), 3.0, true)
	else:
		draw_circle(Vector2.ZERO, RADIO_SALIDA, Color(_color_borde.r * 0.5,
			_color_borde.g * 0.5, _color_borde.b * 0.5, 0.9))
		var color := Color(_color_borde.r, _color_borde.g, _color_borde.b, 0.7)
		var r := RADIO_SALIDA * 0.7
		draw_line(Vector2(-r, -r), Vector2(r, r), color, 4.0)
		draw_line(Vector2(-r, r), Vector2(r, -r), color, 4.0)
		draw_arc(Vector2.ZERO, RADIO_SALIDA, 0.0, TAU, 32, color, 3.0, true)
