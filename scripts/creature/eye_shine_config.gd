class_name EyeShineConfig
extends Resource
## Werte für den Augenreflex von Kreatur und Zerfleischer (EyeShine).

## Helligkeit der Augen, wenn die LED sie trifft
@export var energy: float = 7.0
## Halber Öffnungswinkel, in dem die LED die Augen trifft (Grad)
@export var beam_cone_deg: float = 11.0
## Bis zu dieser Entfernung blitzen die Augen auf (m)
@export var max_distance: float = 45.0
## Wie genau die Augen zur Lampe schauen müssen (1 = genau, 0 = seitlich, -1 = egal)
@export var facing_min: float = -0.1
## Wie schnell der Reflex an- und abklingt
@export var rise_speed: float = 14.0
@export var fall_speed: float = 6.0
