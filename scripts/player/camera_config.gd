class_name CameraConfig
extends Resource
## Werte der alten Digitalkamera (Christian 08.12.), PhotoCamera.

## Akku (Christian 13.12.: Stefanies alte Kamera, Akku defekt – reicht nur für 2–3 Fotos, laden nur in Stefanies Büro)
## Akkustand beim Spielstart in Prozent (sie steckt im Ladegerät und lädt von da an)
@export var start_battery: float = 30.0
## So viel Akku kostet ein Foto mit Blitz (Prozent, zufällig dazwischen)
@export var shot_cost_min: float = 36.0
@export var shot_cost_max: float = 46.0
## Unter diesem Stand löst sie nicht mehr aus (Prozent) – dadurch mal 2, mal 3 Fotos pro Ladung
@export var min_battery: float = 15.0
## Spielstunden im Ladegerät von leer bis voll
@export var charge_hours: float = 2.0
## Zweimal [R] innerhalb dieser Zeit löscht beim Ansehen ein Foto (Sekunden)
@export var delete_confirm_seconds: float = 2.5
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
## Speicher fasst nur so viele Fotos (Christian 13.12.: 12); voll = erst löschen
@export var max_photos: int = 12
