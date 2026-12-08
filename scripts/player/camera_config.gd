class_name CameraConfig
extends Resource
## Werte der alten Digitalkamera (Christian 08.12.), PhotoCamera.

## Fotos mit einem Satz Batterien
@export var shots_per_battery: int = 30
## Mit diesen Batterien wird sie gefunden
@export var start_charge: int = 12
## Wartezeit zwischen zwei Fotos (Blitz lädt), Sekunden
@export var cooldown: float = 1.8
## Bis hier blendet/stört der Blitz Wesen (m)
@export var flash_range: float = 12.0
## Helligkeit und Reichweite des Blitzlichts
@export var flash_energy: float = 16.0
@export var flash_light_range: float = 16.0
## Bis hier gilt ein Wesen als fotografiert (m)
@export var photo_range: float = 45.0
## Halber Bildwinkel für „ist auf dem Foto“ (Grad)
@export var photo_cone_deg: float = 26.0
## So weit hört man das Auslösen + Blitzpfeifen (m), Wesen bemerken dich
@export var noise_radius: float = 14.0
## Größe der gespeicherten Fotos
@export var photo_size: Vector2i = Vector2i(640, 480)
## Höchstzahl gespeicherter Fotos (älteste fallen raus)
@export var max_photos: int = 60
