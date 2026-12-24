extends SceneTree
## Bütün yüzeylerin ortak fırça dokusunu üretir (V-114): r iri boya lekesi, g yumuşak bulut, b ince iz. Oyun açılırken
## hesaplamak saniyeler sürüyordu. Kullanım: godot --headless --path . -s res://tools/bake_look_paint.gd

const SIZE := 256


func _init() -> void:
	var layers: Array[Image] = []
	for entry: Array in [[FastNoiseLite.TYPE_CELLULAR, 0.011, 2], [FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.0035, 4], [FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.015, 3]]:
		var noise := FastNoiseLite.new()
		noise.seed = 77 + layers.size()
		noise.noise_type = entry[0]
		noise.frequency = entry[1]
		noise.fractal_octaves = entry[2]
		noise.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 36.0
		# Büyük üretilip kayan noktayla küçültülür: 8 bitin basamakları kabartmada çizgi çizerdi.
		var layer := noise.get_seamless_image(SIZE * 4, SIZE * 4)
		layer.convert(Image.FORMAT_RF)
		layer.shrink_x2()
		layer.shrink_x2()
		layers.append(layer)
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBH)
	var soft := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var one := Color(layers[0].get_pixel(x, y).r, layers[1].get_pixel(x, y).r, layers[2].get_pixel(x, y).r)
			image.set_pixel(x, y, one)
			# Savaşçıya biner: iz görünür ama onu karartmaz.
			var shade := 0.8 + (one.r + one.g * 2.0 + one.b) * 0.05
			soft.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	soft.generate_mipmaps()
	ResourceSaver.save(image, "res://assets/textures/img_look_paint.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(soft, "res://assets/textures/img_look_paint_soft.res", ResourceSaver.FLAG_COMPRESS)
	quit()
