class_name TexLib
extends RefCounted
## Procedural, seamless noise textures shared by the skin, wax and eardrum shaders.

static var _cache := {}

static func noise(key: String, type: int, freq: float, seed_val: int, opts := {}) -> NoiseTexture2D:
	if _cache.has(key):
		return _cache[key]
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.frequency = freq
	n.seed = seed_val
	n.fractal_type = opts.get("fractal", FastNoiseLite.FRACTAL_FBM)
	n.fractal_octaves = opts.get("octaves", 4)
	n.cellular_return_type = opts.get("cell_ret", FastNoiseLite.RETURN_DISTANCE)
	n.cellular_jitter = opts.get("jitter", 1.0)
	var t := NoiseTexture2D.new()
	t.width = opts.get("size", 512)
	t.height = opts.get("size", 512)
	t.seamless = true
	t.seamless_blend_skirt = 0.2
	t.generate_mipmaps = true
	t.as_normal_map = opts.get("normal", false)
	t.bump_strength = opts.get("bump", 6.0)
	t.normalize = opts.get("normalize", true)
	t.noise = n
	_cache[key] = t
	return t

static func all_textures() -> Dictionary:
	return {
		"pores": noise("pores", FastNoiseLite.TYPE_CELLULAR, 0.06, 3, {"octaves": 1, "fractal": FastNoiseLite.FRACTAL_NONE, "cell_ret": FastNoiseLite.RETURN_DISTANCE}),
		"veins": noise("veins", FastNoiseLite.TYPE_CELLULAR, 0.012, 7, {"octaves": 2, "cell_ret": FastNoiseLite.RETURN_DISTANCE2_SUB, "normalize": true}),
		"mottle": noise("mottle", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.008, 11, {"octaves": 4}),
		"detail_nrm": noise("detail_nrm", FastNoiseLite.TYPE_SIMPLEX, 0.03, 5, {"octaves": 5, "normal": true, "bump": 5.0}),
		"wrinkle_nrm": noise("wrinkle_nrm", FastNoiseLite.TYPE_SIMPLEX, 0.012, 9, {"octaves": 4, "fractal": FastNoiseLite.FRACTAL_RIDGED, "normal": true, "bump": 14.0}),
		"flakes": noise("flakes", FastNoiseLite.TYPE_CELLULAR, 0.02, 13, {"octaves": 2, "cell_ret": FastNoiseLite.RETURN_CELL_VALUE}),
		"wax_noise": noise("wax_noise", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.02, 17, {"octaves": 4, "size": 256}),
		"wax_nrm": noise("wax_nrm", FastNoiseLite.TYPE_SIMPLEX, 0.04, 19, {"octaves": 4, "normal": true, "bump": 4.0, "size": 256}),
		"hair": noise("hair", FastNoiseLite.TYPE_SIMPLEX, 0.09, 29, {"octaves": 2, "size": 256}),
		"fur": noise("fur", FastNoiseLite.TYPE_CELLULAR, 0.18, 31, {"octaves": 1, "fractal": FastNoiseLite.FRACTAL_NONE, "cell_ret": FastNoiseLite.RETURN_DISTANCE, "size": 512}),
		"fibers": noise("fibers", FastNoiseLite.TYPE_SIMPLEX, 0.05, 23, {"octaves": 3, "size": 256}),
	}

static func wait_ready(tree: SceneTree) -> void:
	# NoiseTexture2D builds on a worker thread; wait until every texture has an image.
	for i in 600:
		var ok := true
		for t in _cache.values():
			if t.get_image() == null:
				ok = false
				break
		if ok:
			return
		await tree.process_frame
