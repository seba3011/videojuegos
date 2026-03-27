extends Node2D

signal pedido_expirado(cliente_nodo)

@export var escena_plato_ui: PackedScene
@export var tiempo_espera: float = 20.0 

var comida_que_quiero: String = "" : set = set_comida_que_quiero
@onready var lista_pedido = $PedidoCliente/HBoxContainer
@onready var barra_tiempo = $BarraTiempo
@onready var sprite = $AnimatedSprite2D

var _timer_paciencia: Timer
var _bloqueado: bool = true 

func set_comida_que_quiero(valor):
	comida_que_quiero = valor
	if is_inside_tree():
		actualizar_interfaz_pedido()

func _ready():
	# 1. Configuración del Timer
	_timer_paciencia = Timer.new()
	add_child(_timer_paciencia)
	_timer_paciencia.wait_time = tiempo_espera
	_timer_paciencia.one_shot = true
	_timer_paciencia.timeout.connect(_on_paciencia_agotada)
	
	# 2. Conexión de señales de animación
	if not sprite.animation_finished.is_connected(_on_animation_finished):
		sprite.animation_finished.connect(_on_animation_finished)
	
	# 3. Estado inicial
	_bloqueado = true
	sprite.play("llegada")
	
	if barra_tiempo:
		barra_tiempo.max_value = tiempo_espera
		barra_tiempo.value = tiempo_espera
		barra_tiempo.visible = false
	
	actualizar_interfaz_pedido()

# --- MÁQUINA DE ESTADOS DE ANIMACIÓN ---

func _on_animation_finished():
	var anim = sprite.animation
	print(">>> FINALIZÓ: ", anim)
	
	if anim == "llegada" and _bloqueado:
		_bloqueado = false
		sprite.play("espera")
		_timer_paciencia.start()
		if barra_tiempo: barra_tiempo.visible = true
		
	elif anim == "plato_desconocido":
		print("DEBUG: Volviendo a espera tras duda.")
		# Volvemos a esperar (el timer sigue corriendo de fondo)
		sprite.play("espera")
			
	elif anim == "irse_feliz" or anim == "irse_enojado":
		print("DEBUG: Cliente eliminado físicamente.")
		queue_free()

# --- INTERACCIÓN ---

func recibir_plato(nombre_comida: String) -> bool:
	print("--- INTENTO DE ENTREGA ---")
	
	if _bloqueado: 
		print("DEBUG: Entrega rechazada (bloqueado)")
		return false
	
	# Normalización de strings para evitar errores de mayúsculas o espacios
	var entrega = nombre_comida.strip_edges().to_lower()
	var pedido = comida_que_quiero.strip_edges().to_lower()
	
	print("DEBUG: Comparando -> Recibido: '", entrega, "' | Esperado: '", pedido, "'")
	
	if entrega == pedido:
		print("DEBUG: ¡COINCIDENCIA! Salida feliz.")
		_bloqueado = true 
		_timer_paciencia.stop()
		if barra_tiempo: barra_tiempo.visible = false
		
		comida_que_quiero = ""
		actualizar_interfaz_pedido()
		sprite.play("irse_feliz")
		return true
	else:
		print("DEBUG: PLATO INCORRECTO. Ejecutando duda.")
		# IMPORTANTE: No bloqueamos para que el jugador pueda reintentar rápido
		if sprite.sprite_frames.has_animation("plato_desconocido"):
			sprite.play("plato_desconocido")
		return false

# --- LÓGICA DE INTERFAZ Y COLOR ---

func actualizar_interfaz_pedido():
	if not lista_pedido: return
	for child in lista_pedido.get_children():
		child.queue_free()
	
	if escena_plato_ui and comida_que_quiero != "":
		var nuevo_plato = escena_plato_ui.instantiate()
		lista_pedido.add_child(nuevo_plato)
		if nuevo_plato.has_method("configurar"):
			nuevo_plato.configurar(comida_que_quiero)
		nuevo_plato.visible = true

func _on_paciencia_agotada():
	_bloqueado = true
	if barra_tiempo: barra_tiempo.visible = false
	comida_que_quiero = ""
	actualizar_interfaz_pedido()
	
	pedido_expirado.emit(self)
	sprite.play("irse_enojado")

func _process(_delta):
	if barra_tiempo and is_instance_valid(_timer_paciencia) and not _timer_paciencia.is_stopped():
		# Actualizar el valor de la barra
		barra_tiempo.value = _timer_paciencia.time_left
		# Actualizar el color según el porcentaje
		_actualizar_color_barra()

func _actualizar_color_barra():
	var porcentaje = _timer_paciencia.time_left / tiempo_espera
	var color_final: Color
	
	if porcentaje > 0.5:
		# De Verde (100%) a Amarillo (50%)
		color_final = Color.YELLOW.lerp(Color.GREEN, (porcentaje - 0.5) * 2.0)
	else:
		# De Amarillo (50%) a Rojo (0%)
		color_final = Color.RED.lerp(Color.YELLOW, porcentaje * 2.0)
	
	# Usamos modulate para cambiar el color visual de la barra
	barra_tiempo.modulate = color_final
