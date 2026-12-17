class_name AnalyzerControl
extends Interactable
## Das Analysegerät auf dem Funktisch als eigenes Ziel (Christian 17.12.: Funkgerät und Analysegerät ließen sich schlecht
## getrennt anpeilen). E = Analysegerät öffnen bzw. das fremde Gerät aufstellen. Das Funkgerät selbst schaltet nur noch an/aus.

var radio: Radio


func get_prompt(_player: Node) -> String:
	if radio == null:
		return ""
	return radio.analyzer_prompt()


func interact(_player: Node) -> void:
	if radio:
		radio.analyzer_interact()
