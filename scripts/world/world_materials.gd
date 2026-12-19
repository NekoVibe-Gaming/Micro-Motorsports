class_name WorldMaterials
extends RefCounted
## Ersetzt importierte Welt-Materialien: Terrain -> terrain_blend.gdshader (weiche Übergänge), Wasser -> water_shore.gdshader (Uferschaum).

const TERRAIN_SHADER := preload("res://shaders/terrain_blend.gdshader")
const WATER_SHADER := preload("res://shaders/water_shore.gdshader")
static var _noise: NoiseTexture2D
static var _water: ShaderMaterial
static var _terrain: Dictionary = {}


static func noise() -> NoiseTexture2D:
	if _noise == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.012
		fn.fractal_octaves = 3
		_noise = NoiseTexture2D.new()
		_noise.width = 512
		_noise.height = 512
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = fn
	return _noise


static func water() -> ShaderMaterial:
	if _water == null:
		_water = ShaderMaterial.new()
		_water.shader = WATER_SHADER
		_water.set_shader_parameter("noise_tex", noise())
	return _water


static func terrain(snow_height: float = 52.0) -> ShaderMaterial:
	if not _terrain.has(snow_height):
		var m := ShaderMaterial.new()
		m.shader = TERRAIN_SHADER
		m.set_shader_parameter("noise_tex", noise())
		m.set_shader_parameter("snow_height", snow_height)
		_terrain[snow_height] = m
	return _terrain[snow_height]


## Alle MeshInstance3D unter root: Mesh "Terrain" bekommt den Blend-Shader (Schneegrenze snow_height in Weltmetern), jede Fläche mit Material "Water" den Wasser-Shader.
static func apply(root: Node, snow_height: float = 52.0) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		if mi.name == &"Terrain":
			mi.material_override = terrain(snow_height)
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m != null and m.resource_name == "Water":
				mi.set_surface_override_material(s, water())

