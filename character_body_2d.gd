extends CharacterBody2D

@export var speed = 300.0
@export var jump_velocity = -400.0
@export var coyote_time = 0.1
@export var min_fall_time_for_stun = 1.2 
@export var stun_duration = 1.0 
@export var plato_ui_scene: PackedScene 
@onready var contenedor_jugador = $PedidosJugador/HBoxContainer
@export var nodo_chef: StaticBody2D 

@onready var ray_borde_bajo = $RayBordeBajo
@onready var ray_borde_alto = $RayBordeAlto

# --- MAPEO DE ANIMACIONES ---
var traductor_animaciones = {
	"Pizza": "coco",
	"Hamburguesa": "platano",
	"Sushi": "uva"
}

# --- VARIABLES GANCHO ---
var gancho_cerca : Area2D = null 
var esta_colgado : bool = false
var cooldown_gancho = 0.0 
var bloqueo_salida_gancho: float = 0.0
const TIEMPO_MINIMO_ENGANCHE: float = 0.3 

var speed_actual = 300.0
var jump_actual = -400.0
var puede_usar_gancho : bool = true
var puede_agarrar_bordes : bool = true

var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")
var coyote_timer = 0.0
var fall_time = 0.0
var stun_timer = 0.0

var inventario_platos = []
var max_platos = 3

func _ready():
	var chef = get_tree().get_first_node_in_group("chef")
	if chef:
		chef.plato_expirado_en_jugador.connect(eliminar_plato_del_inventario)
	
	actualizar_fisicas_por_inventario()

# --- LÓGICA DE INTERACCIÓN ---

func _input(event):
	if event.is_action_pressed("interactuar"):
		var areas = $AreaDeteccionJugador.get_overlapping_areas()
		if areas.size() == 0: return

		for area in areas:
			if area.name == "ZonaInteraccionChef":
				intentar_recoger_comida(area.get_parent())
			elif area.name == "AreaCliente":
				intentar_entregar_comida(area.get_parent())

func intentar_recoger_comida(chef):
	if inventario_platos.size() < max_platos and chef.platos_listos.size() > 0:
		var pedido = chef.entregar_al_jugador()
		if pedido:
			inventario_platos.append(pedido)
			_actualizar_ui_inventario()
			actualizar_fisicas_por_inventario()

func intentar_entregar_comida(cliente):
	# 1. Verificar si el jugador tiene algo en el inventario
	if inventario_platos.size() == 0:
		print("Jugador: No tengo platos para entregar.")
		return

	# 2. Tomamos el primer plato del inventario (el más antiguo/arriba)
	var plato_a_entregar = inventario_platos[0]
	var nombre_plato = plato_a_entregar.comida

	# 3. Se lo pasamos al cliente. Él decidirá si es correcto o no.
	if cliente.recibir_plato(nombre_plato):
		# SI EL CLIENTE RESPONDE TRUE: Era el correcto, lo borramos del inventario
		print("Jugador: ¡Entrega exitosa!")
		inventario_platos.remove_at(0)
		_actualizar_ui_inventario()
		actualizar_fisicas_por_inventario()
	else:
		# SI EL CLIENTE RESPONDE FALSE: Era incorrecto.
		# No lo borramos del inventario, el jugador se lo queda.
		print("Jugador: El cliente rechazó el plato (", nombre_plato, ")")
# --- UI Y EXPIRACIÓN ---

func eliminar_plato_del_inventario(cliente_referencia):
	var indice_a_borrar = -1
	for i in range(inventario_platos.size()):
		if inventario_platos[i].cliente == cliente_referencia:
			indice_a_borrar = i
			break
	
	if indice_a_borrar != -1:
		inventario_platos.remove_at(indice_a_borrar)
		actualizar_fisicas_por_inventario()
		_actualizar_ui_inventario()

func _actualizar_ui_inventario():
	if not contenedor_jugador: return
	for hijo in contenedor_jugador.get_children():
		contenedor_jugador.remove_child(hijo)
		hijo.queue_free()
	
	for pedido in inventario_platos:
		if plato_ui_scene:
			var nuevo_icono = plato_ui_scene.instantiate()
			contenedor_jugador.add_child(nuevo_icono)
			if nuevo_icono.has_method("configurar"):
				nuevo_icono.configurar(pedido.comida)

# --- FÍSICAS ---

func actualizar_fisicas_por_inventario():
	var n_platos = inventario_platos.size()
	# Forzamos que el salto sea negativo siempre
	var j_base = -abs(jump_velocity)
	
	if n_platos >= 3:
		speed_actual = speed; jump_actual = j_base
		puede_usar_gancho = false; puede_agarrar_bordes = false
	elif n_platos == 2: 
		speed_actual = speed * 1.2; jump_actual = j_base * 1.1
		puede_usar_gancho = true; puede_agarrar_bordes = false
	else:
		speed_actual = speed * 1.5; jump_actual = j_base * 1.3
		puede_usar_gancho = true; puede_agarrar_bordes = true

func _physics_process(delta):
	if cooldown_gancho > 0: cooldown_gancho -= delta
	if bloqueo_salida_gancho > 0: bloqueo_salida_gancho -= delta

	if stun_timer > 0:
		stun_timer -= delta
		velocity.x = 0
		if not is_on_floor(): velocity.y += gravity * delta
		_gestionar_animaciones()
		move_and_slide(); return 

	if esta_colgado:
		fall_time = 0.0; velocity = Vector2.ZERO
		if gancho_cerca: global_position = gancho_cerca.global_position + Vector2(0, 20)
		if bloqueo_salida_gancho <= 0:
			if Input.is_action_just_pressed("saltar") or Input.is_action_just_pressed("ui_up"):
				soltar_gancho(true)
			else:
				var dir_salida = Input.get_axis("izquierda", "derecha")
				if dir_salida != 0:
					soltar_gancho(false) 
					velocity.x = dir_salida * speed_actual 
			if Input.is_action_just_pressed("ui_down"): soltar_gancho(false)
		_gestionar_animaciones()
		move_and_slide(); return 

	if is_on_floor():
		if fall_time >= min_fall_time_for_stun: stun_timer = stun_duration
		fall_time = 0.0; coyote_timer = coyote_time
	else:
		fall_time += delta; coyote_timer -= delta
		velocity.y += gravity * delta

	if Input.is_action_just_pressed("saltar") and coyote_timer > 0:
		velocity.y = jump_actual; coyote_timer = 0

	var direction = Input.get_axis("izquierda", "derecha")
	if direction:
		velocity.x = direction * speed_actual
		$RayBordeBajo.target_position.x = abs($RayBordeBajo.target_position.x) * direction
		$RayBordeAlto.target_position.x = abs($RayBordeAlto.target_position.x) * direction
	else:
		velocity.x = move_toward(velocity.x, 0, speed_actual)

	if puede_usar_gancho and gancho_cerca and not is_on_floor() and not esta_colgado and cooldown_gancho <= 0:
		if direction == 0 or velocity.y > 0:
			enganchar_al_jugador_automatico()

	# Lógica de agarre de bordes
	if puede_agarrar_bordes and not is_on_floor() and velocity.y >= 0:
		if $RayBordeBajo.is_colliding() and not $RayBordeAlto.is_colliding():
			var dir_muro = 1 if $RayBordeBajo.target_position.x > 0 else -1
			if (dir_muro == 1 and Input.is_action_pressed("derecha")) or (dir_muro == -1 and Input.is_action_pressed("izquierda")):
				fall_time = 0.0; velocity.y = 0 
				if Input.is_action_just_pressed("saltar") or Input.is_action_just_pressed("ui_up"):
					velocity.y = jump_actual * 0.85
					velocity.x = speed_actual * 1.2 * dir_muro

	_gestionar_animaciones()
	move_and_slide()

# --- SISTEMA VISUAL ---

func _gestionar_animaciones():
	var estado = "idle"
	if stun_timer > 0: estado = "stun"
	elif esta_colgado: estado = "gancho"
	elif not is_on_floor(): 
		estado = "jump"
		# Detectar agarre (velocity.y == 0 en el aire con colisión de raycast)
		if velocity.y == 0 and $RayBordeBajo.is_colliding(): estado = "agarre"
	elif velocity.x != 0: estado = "walk"

	var mirando_der = true
	if velocity.x < 0: mirando_der = false
	elif velocity.x > 0: mirando_der = true
	elif $RayBordeBajo.target_position.x < 0: mirando_der = false
	
	actualizar_visual_total(estado, mirando_der)

func actualizar_visual_total(estado: String, mirando_derecha: bool):
	var n_platos = inventario_platos.size()
	
	# 1. CUERPO
	var anim_player = "player_" + estado
	if estado == "idle" or estado == "walk":
		if n_platos == 0: anim_player += "_0_platos"
		elif n_platos == 1: anim_player += "_1_platos"
		else: anim_player += "_2o3_platos"
	
	if $SpriteCuerpo.sprite_frames.has_animation(anim_player):
		$SpriteCuerpo.play(anim_player)
	$SpriteCuerpo.flip_h = !mirando_derecha

	# 2. PLATOS
	var nodos_platos = [$SpritePlato1, $SpritePlato2, $SpritePlato3]
	for i in range(nodos_platos.size()):
		var sprite_p = nodos_platos[i]
		
		# SI EL JUGADOR ESTÁ STUNEADO: Ocultamos y ponemos "vacio"
		if estado == "stun":
			sprite_p.play("vacio")
			sprite_p.hide()
			continue # Saltamos al siguiente plato del bucle
			
		# LÓGICA NORMAL (Si no hay stun)
		if i < n_platos:
			sprite_p.show()
			var prefijo = traductor_animaciones.get(inventario_platos[i].comida, "vacio")
			var anim_plato = prefijo + "_" + estado + "_pos" + str(i+1)
			
			if n_platos >= 2 and (estado == "idle" or estado == "walk"):
				anim_plato += "_2platos"
			
			if sprite_p.sprite_frames.has_animation(anim_plato):
				sprite_p.play(anim_plato)
			else:
				# Si no existe la específica (ej. para salto), usa la base
				var anim_base = prefijo + "_" + estado + "_pos" + str(i+1)
				if sprite_p.sprite_frames.has_animation(anim_base):
					sprite_p.play(anim_base)
				else:
					sprite_p.play("vacio")
					
			sprite_p.flip_h = !mirando_derecha
		else:
			sprite_p.hide()

# --- SOPORTE GANCHO ---

func set_gancho_disponible(disponible: bool, nodo_gancho: Area2D):
	gancho_cerca = nodo_gancho if disponible else null
	if not disponible and esta_colgado: soltar_gancho(false)

func enganchar_al_jugador_automatico():
	esta_colgado = true; velocity = Vector2.ZERO; bloqueo_salida_gancho = 0.2

func soltar_gancho(con_impulso: bool):
	esta_colgado = false; cooldown_gancho = 0.2
	if con_impulso: velocity.y = jump_actual * 1.2
