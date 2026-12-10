class_name Interactable
extends Node3D
## Ponto de interação genérico (baús, quadro de cartazes etc.).

var text := ""
var action: Callable
var condition: Callable


func _ready() -> void:
	add_to_group("interactable")


func get_interact_text(_p: Node) -> String:
	if condition.is_valid() and not condition.call():
		return ""
	return text


func interact(p: Node) -> void:
	if condition.is_valid() and not condition.call():
		return
	if action.is_valid():
		action.call(p)
