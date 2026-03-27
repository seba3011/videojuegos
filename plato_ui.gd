extends TextureRect

# 1. Definimos las imágenes (igual que antes)
var imagenes_comida = {
	"Pizza": preload("res://personaje/frutas/coco.png"),
	"Hamburguesa": preload("res://personaje/frutas/platano.png"),
	"Sushi": preload("res://personaje/frutas/uva.png")
}

# 2. Definimos un Diccionario con los COLORES para cada comida
# Puedes usar nombres de colores estándar o códigos Hexadecimales
var colores_comida = {
	"Pizza": Color.TOMATO,            # Un rojo anaranjado
	"Hamburguesa": Color.GREEN, # Un marrón café
	"Sushi": Color.AQUA,              # Un azul cian claro
	
	# Ejemplo con código Hexadecimal (RRGGBB)
	# "Postre": Color("#ffcc00")      # Amarillo dorado
}

func configurar(nombre_comida: String):
	# Primero, cambiamos la IMAGEN
	if imagenes_comida.has(nombre_comida):
		texture = imagenes_comida[nombre_comida]
	
	
	else:
		# Si no hay color definido, lo dejamos en blanco (color original)
		modulate = Color.WHITE
		print("Aviso: No hay color definido para ", nombre_comida)
