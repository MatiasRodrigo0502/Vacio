## Una mision de las diarias o las semanales (Misiones). Pedidas por Matias el
## 2026-12-01: «que al matar a 100 murcielagos te de 5 diamantes».
##
## Diaria o semanal lo dice su carpeta (resources/misiones/diarias o semanales), y
## su id es el nombre del archivo: una mision nueva es un .tres mas, sin codigo.
class_name Mision
extends Resource

## Lo que se lee en el panel: «Mata 100 murcielagos».
@export var texto: String = ""
## Lo que la hace avanzar. Los que cuenta el juego (ContadorMisiones): matar,
## salas, piso, partidas, victoria, secreta, ventajas y monedas.
@export var evento: StringName = &"matar"
## Solo en «matar»: los enemigos que cuentan. Vacio, cualquiera.
@export var enemigos: Array[TipoEnemigo] = []
## Cuantas veces hace falta. En «piso», a que piso hay que llegar.
@export var objetivo: int = 1
## La recompensa, al reclamarla.
@export var diamantes: int = 0
@export var monedas: int = 0


func id() -> String:
	return resource_path.get_file().get_basename()


## Si un enemigo de este tipo cuenta. Se compara la ruta y no el objeto: los
## enemigos espejo del cooperativo pueden traer otra copia del mismo .tres.
func cuenta(tipo: TipoEnemigo) -> bool:
	if enemigos.is_empty():
		return true
	if tipo == null:
		return false
	for uno in enemigos:
		if uno != null and uno.resource_path == tipo.resource_path:
			return true
	return false
