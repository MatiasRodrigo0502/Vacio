## La «cabeza» de un mago del trailer: decide hacia donde anda y hacia donde dispara.
## No mueve nada: TomasPartida pasa lo que decide al jugador (por los mismos vectores
## que los joysticks del movil, ControlesTactiles) o a los MagoRemoto del cooperativo.
##
## Pelea como pelearia alguien que sabe jugar, que es lo que tiene que verse en un
## trailer: rodea al enemigo mas cercano a media distancia, disparandole sin parar, y
## no se pega a las paredes. Sin enemigos va hacia `destino`.
class_name GuionMago
extends RefCounted

## Por debajo se aleja y por encima se acerca: en medio, solo rodea.
const CERCA: float = 230.0
const LEJOS: float = 400.0
## Lo que se aparta de las paredes de la sala.
const MARGEN_PARED: float = 130.0

## Hacia que lado rodea (1 o -1): cada mago del cooperativo, uno distinto.
var sentido: float = 1.0
## A donde ir cuando no hay a quien disparar. ZERO: quedarse.
var destino: Vector2 = Vector2.ZERO
## Si dispara. Algunas tomas solo andan.
var dispara: bool = true


func _init(lado: float = 1.0) -> void:
	sentido = lado


## {mover, apuntar}: dos vectores de largo 1 o cero, en el mundo.
func pensar(desde: Vector2, sala: Sala) -> Dictionary:
	var objetivo := _enemigo_cercano(desde, sala)
	var mover := Vector2.ZERO
	var apuntar := Vector2.ZERO
	if objetivo != null:
		var hacia := objetivo.global_position - desde
		var distancia := hacia.length()
		var dir := hacia / maxf(distancia, 1.0)
		var rodear := dir.orthogonal() * sentido
		var acercarse := 0.0
		if distancia > LEJOS:
			acercarse = 1.0
		elif distancia < CERCA:
			acercarse = -1.0
		mover = rodear * 0.85 + dir * acercarse
		if dispara:
			apuntar = dir
		if sala != null:
			mover += _apartar_de_paredes(desde, sala)
	elif destino != Vector2.ZERO and desde.distance_to(destino) > 24.0:
		# Sin apartarse de las paredes: el destino suele estar al otro lado de una
		# puerta, y el empujon lo devolvia hacia dentro (se quedaba temblando en ella).
		mover = (destino - desde).normalized()
	return {"mover": mover.normalized() if mover.length() > 0.05 else Vector2.ZERO, "apuntar": apuntar}


func _enemigo_cercano(desde: Vector2, sala: Sala) -> Enemigo:
	if sala == null:
		return null
	var mejor: Enemigo = null
	var mejor_distancia := INF
	for enemigo in sala.enemigos():
		if not is_instance_valid(enemigo) or enemigo.is_queued_for_deletion() or not enemigo.visible \
				or enemigo.fraccion_vida() <= 0.0:
			continue
		var d := desde.distance_to(enemigo.global_position)
		if d < mejor_distancia:
			mejor = enemigo
			mejor_distancia = d
	return mejor


## Un empujon hacia dentro si esta cerca de un borde del suelo: rodeando, si no, se
## queda frotando la pared.
func _apartar_de_paredes(desde: Vector2, sala: Sala) -> Vector2:
	var suelo := sala.rect_suelo_global()
	var empuje := Vector2.ZERO
	if desde.x - suelo.position.x < MARGEN_PARED:
		empuje.x += 1.0
	if suelo.end.x - desde.x < MARGEN_PARED:
		empuje.x -= 1.0
	if desde.y - suelo.position.y < MARGEN_PARED:
		empuje.y += 1.0
	if suelo.end.y - desde.y < MARGEN_PARED:
		empuje.y -= 1.0
	return empuje * 1.2
