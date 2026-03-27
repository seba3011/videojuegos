extends StaticBody2D

signal lista_actualizada
signal plato_expirado_en_jugador(cliente_referencia)

@export_group("Escenas")
@export var cliente_scene: PackedScene 
@export var plato_ui_scene: PackedScene

@export_group("Configuración")
@export var tiempo_cocina: float = 1.0
@export var max_platos_mostrador: int = 6 
@export var tiempo_entre_clientes: float = 5.0

@onready var timer_cocina = $CookingTimer
@onready var contenedor_ui = $PedidosUI/HBoxContainer
@onready var spawn_points_container = get_node("/root/nivel/SpawnPoints")

# --- NODOS DE ANIMACIÓN ---
@onready var sprite_chef = $SpriteChef
@onready var sprite_plato = $SpritePlato

var animaciones_plato_chef = {
	"Pizza": "coco_listo",
	"Hamburguesa": "platano_listo",
	"Sushi": "uva_listo"
}

var cola_espera = []    
var platos_listos = []  
var id_counter = 0

func _ready():
	timer_cocina.wait_time = tiempo_cocina
	timer_cocina.one_shot = true
	if not timer_cocina.timeout.is_connected(_on_cooking_finished):
		timer_cocina.timeout.connect(_on_cooking_finished)
	
	# Estado inicial
	sprite_chef.play("chef_cocinando")
	sprite_plato.play("vacio")
	
	var spawn_timer = Timer.new()
	add_child(spawn_timer)
	spawn_timer.wait_time = tiempo_entre_clientes
	spawn_timer.timeout.connect(_intentar_spawn_cliente)
	spawn_timer.autostart = true
	spawn_timer.start()

# --- LÓGICA DE SPAWN ---

func _intentar_spawn_cliente():
	var puntos = spawn_points_container.get_children()
	puntos.shuffle()
	for punto in puntos:
		if punto.get_child_count() == 0:
			_generar_cliente(punto)
			break

func _generar_cliente(nodo_punto):
	if not cliente_scene: return
	var nuevo_cliente = cliente_scene.instantiate()
	var comidas = ["Pizza", "Hamburguesa", "Sushi"]
	var comida_elegida = comidas.pick_random()
	nuevo_cliente.comida_que_quiero = comida_elegida
	nuevo_cliente.pedido_expirado.connect(_on_cliente_pedido_expirado)

	nodo_punto.add_child(nuevo_cliente)
	id_counter += 1
	var pedido = {
		"id": id_counter, 
		"comida": comida_elegida, 
		"cliente": nuevo_cliente
	}
	cola_espera.append(pedido)
	
	if timer_cocina.is_stopped(): 
		_intentar_cocinar()
	revisar_consistencia_pedidos()

# --- LÓGICA DE COCINA CON ANIMACIONES ---

func _intentar_cocinar():
	if cola_espera.size() > 0 and platos_listos.size() < max_platos_mostrador:
		# VISUAL: El chef empieza a cocinar y el mostrador se limpia
		sprite_chef.play("chef_cocinando")
		sprite_plato.play("vacio")
		timer_cocina.start()

func _on_cooking_finished():
	if cola_espera.size() > 0:
		# VISUAL: El chef termina y muestra el plato
		sprite_chef.play("chef_pedido_listo")
		
		var pedido_terminado = cola_espera.pop_front()
		
		# Mostrar la fruta correspondiente en el mostrador
		var anim_fruta = animaciones_plato_chef.get(pedido_terminado.comida, "vacio")
		sprite_plato.play(anim_fruta)
		
		platos_listos.append(pedido_terminado)
		_actualizar_ui_pedidos()
		lista_actualizada.emit()
		
		# Pequeña pausa visual antes de volver a cocinar (opcional, pero ayuda a ver el plato)
		await get_tree().create_timer(0.7).timeout
		sprite_chef.play("chef_cocinando")
		_intentar_cocinar()

# --- LÓGICA DE INTERFAZ ---

func _actualizar_ui_pedidos():
	if not contenedor_ui: return
	for hijo in contenedor_ui.get_children():
		hijo.queue_free()
	
	for pedido in platos_listos:
		if plato_ui_scene:
			var nuevo_icono = plato_ui_scene.instantiate()
			nuevo_icono.custom_minimum_size = Vector2(16, 16)
			contenedor_ui.add_child(nuevo_icono)
			if nuevo_icono.has_method("configurar"):
				nuevo_icono.configurar(pedido.comida)

# --- ENTREGAR AL JUGADOR ---

func entregar_al_jugador():
	if platos_listos.size() > 0:
		var pedido_a_entregar = platos_listos.pop_front()
		_actualizar_ui_pedidos()
		_intentar_cocinar()
		return pedido_a_entregar
	return null

func _on_cliente_pedido_expirado(cliente_que_se_fue):
	revisar_consistencia_pedidos()
	var encontrado_en_chef = false
	
	for i in range(cola_espera.size() - 1, -1, -1):
		if cola_espera[i].cliente == cliente_que_se_fue:
			cola_espera.remove_at(i)
			encontrado_en_chef = true
			
	for i in range(platos_listos.size() - 1, -1, -1):
		if platos_listos[i].cliente == cliente_que_se_fue:
			platos_listos.remove_at(i)
			encontrado_en_chef = true

	if not encontrado_en_chef:
		plato_expirado_en_jugador.emit(cliente_que_se_fue)

	_actualizar_ui_pedidos()
	_intentar_cocinar()

func revisar_consistencia_pedidos():
	# Auditoría básica de instancias válidas
	for i in range(platos_listos.size() - 1, -1, -1):
		if not is_instance_valid(platos_listos[i].cliente):
			platos_listos.remove_at(i)
	_actualizar_ui_pedidos()
