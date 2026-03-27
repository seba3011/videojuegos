extends Area2D

var jugador_en_zona = null

func _ready():
	# Conectamos las señales automáticamente
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body):
	if body.has_method("set_gancho_disponible"):
		body.set_gancho_disponible(true, self)

func _on_body_exited(body):
	if body.has_method("set_gancho_disponible"):
		body.set_gancho_disponible(false, self)
