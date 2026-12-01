## Lo que se da a cambio de monedas en el gacha (pestana «Cambio»). Pedido por
## Matias el 2026-12-01: «un apartado para poder intercambiar 1000 monedas por 5
## diamantes». Va en un .tres (resources/gacha/cambio.tres) para cambiar el precio
## sin tocar codigo, como los de las tiradas.
class_name CambioMoneda
extends Resource

## Lo que cuesta un cambio.
@export var monedas: int = 1000
## Lo que da.
@export var diamantes: int = 5
