extends Node
## Resolves asset ids to models, sprite looks and sounds. Autoloaded as `Assets`.
## data/assets.json is the manifest; mods/assets.json overrides or adds entries by id.
## Files are loaded loose from disk at runtime (.glb, .ogg, .wav), relative to the game
## folder. A missing id or file logs a warning and gives a visible placeholder.

const FALLBACK_SPRITE := {"color": [1.0, 0.0, 1.0], "intensity": 3.0, "width": 2.0, "length": 2.0, "core": 0.3}

var manifest: Dictionary = {}
var _model_cache: Dictionary = {}   # id -> Mesh or PackedScene-like Node3D template
var _sound_cache: Dictionary = {}   # id -> AudioStream, Array of them, or String (synth name)
var _warned: Dictionary = {}
var _modded_sounds: Dictionary = {}   # ids a mod replaced: they play whatever the sound style setting says
var _texture_cache: Dictionary = {}  # id -> Texture2D or null
var _texture_average: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	manifest = {"models": {}, "sprites": {}, "sounds": {}, "shield_visuals": {}, "palettes": {}, "textures": {}}
	_merge(DataStore.read_json(Data.root_dir.path_join("data/assets.json")))
	var mod_path := Data.root_dir.path_join("mods/assets.json")
	_modded_sounds.clear()
	if FileAccess.file_exists(mod_path):
		var mod: Variant = DataStore.read_json(mod_path)
		_merge(mod)
		if mod is Dictionary and (mod as Dictionary).get("sounds") is Dictionary:
			for id: String in (mod["sounds"] as Dictionary):
				_modded_sounds[id] = true
	for node: Variant in _model_cache.values():
		if node is Node:
			(node as Node).queue_free()
	_model_cache.clear()
	_sound_cache.clear()
	_texture_cache.clear()
	_texture_average.clear()
	_warned.clear()


func _merge(d: Variant) -> void:
	if not (d is Dictionary):
		return
	for section: String in manifest:
		var entries: Variant = d.get(section, {})
		if entries is Dictionary:
			(manifest[section] as Dictionary).merge(entries, true)


func has(section: String, id: String) -> bool:
	return (manifest.get(section, {}) as Dictionary).has(id)


func _warn_once(key: String, message: String) -> void:
	if not _warned.has(key):
		_warned[key] = true
		push_warning(message)


## Absolute path for a manifest file entry; mods/ takes priority over the game folder.
func _file_path(rel: String) -> String:
	var modded := Data.root_dir.path_join("mods").path_join(rel)
	if FileAccess.file_exists(modded):
		return modded
	return Data.root_dir.path_join(rel)


# ---------------------------------------------------------------- models

## Returns a new node showing the model: a MeshInstance3D for placeholders, or an
## instance of the loaded glTF scene. The caller owns the node.
## The model templates are never in the scene tree, so nothing frees them when the game
## closes. Left alone they outlive the renderer, and the release build then crashes on the
## way out, which Windows answers by holding the closed game for seconds to write a report.
func _exit_tree() -> void:
	release_all()


## Frees everything kept between stages: model templates, meshes and materials.
func release_all() -> void:
	for node: Variant in _model_cache.values():
		if node is Node and is_instance_valid(node):
			(node as Node).free()
	_model_cache.clear()
	_sound_cache.clear()
	_texture_cache.clear()
	PlaceholderModels.release_all()
	TerrainBackground.release_all()


func instantiate_model(id: String) -> Node3D:
	if not _model_cache.has(id):
		_model_cache[id] = _load_model(id)
	var source: Variant = _model_cache[id]
	if source is Mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = source
		return mi
	return (source as Node3D).duplicate() as Node3D


func _load_model(id: String) -> Variant:
	var entry: Dictionary = (manifest["models"] as Dictionary).get(id, {})
	if entry.is_empty():
		_warn_once("model:" + id, "No model entry for asset id '%s', using placeholder" % id)
		return PlaceholderModels.get_mesh("")
	if entry.has("file"):
		var path := _file_path(entry["file"])
		if FileAccess.file_exists(path):
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_file(path, state) == OK:
				var scene := doc.generate_scene(state)
				if scene is Node3D:
					if entry.has("surface"):
						_dress(scene, String(entry["surface"]), float(entry.get("panel", 0.0)))
					var holder := Node3D.new()
					holder.add_child(scene)
					var sc: float = entry.get("scale", 1.0)
					(scene as Node3D).scale = Vector3(sc, sc, sc)
					return holder
		_warn_once("model:" + id, "Model file for '%s' could not be loaded (%s), using placeholder" % [id, path])
		return PlaceholderModels.get_mesh(String(entry.get("placeholder", "")))
	return PlaceholderModels.get_mesh(String(entry.get("placeholder", "")))


## Gives every material of a loaded model that does not glow the game's own hull surface
## (panel lines, wear, rim light), keeping its colour, metal and roughness.
func _dress(node: Node, kind: String, panel: float) -> void:
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null:
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m != null and not m.emission_enabled:
				mi.mesh.surface_set_material(i, PlaceholderModels.surface_material(kind, m.albedo_color, m.metallic, m.roughness, panel))
	for child in node.get_children():
		_dress(child, kind, panel)


# ---------------------------------------------------------------- sprites and colours

func sprite(id: String) -> Dictionary:
	var sprites: Dictionary = manifest["sprites"]
	if sprites.has(id):
		# The chosen palette (options, accessibility) may override parts of a sprite's look.
		var palette: Dictionary = (manifest["palettes"] as Dictionary).get(String(Settings.values["palette"]), {})
		var swap: Dictionary = palette.get("sprites", {})
		if swap.has(id):
			var merged: Dictionary = (sprites[id] as Dictionary).duplicate()
			merged.merge(swap[id], true)
			return merged
		return sprites[id]
	_warn_once("sprite:" + id, "No sprite entry for asset id '%s', using placeholder" % id)
	return FALLBACK_SPRITE


func shield_color(id: String) -> Color:
	var entry: Dictionary = (manifest["shield_visuals"] as Dictionary).get(id, {})
	var c: Array = entry.get("color", [0.25, 0.6, 1.0])
	return Color(c[0], c[1], c[2])


# ---------------------------------------------------------------- textures

## An image from the manifest as a texture with mipmaps (.jpg, .png or .webp), or null when the
## id is empty, unknown or its file is missing; callers fall back to their painted look.
func texture(id: String) -> Texture2D:
	if id == "":
		return null
	if _texture_cache.has(id):
		return _texture_cache[id]
	var result: Texture2D = null
	var entry: Dictionary = (manifest["textures"] as Dictionary).get(id, {})
	if entry.is_empty():
		_warn_once("texture:" + id, "No texture entry for asset id '%s'" % id)
	else:
		var path := _file_path(String(entry.get("file", "")))
		if FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				result = ImageTexture.create_from_image(img)
		if result == null:
			_warn_once("texture:" + id, "Texture file for '%s' could not be loaded (%s), using the painted look" % [id, path])
	_texture_cache[id] = result
	return result


## The average colour of a texture in linear light (what a shader sees), or mid grey when the
## texture is missing. Lets a shader use a photo for detail only.
func texture_average(id: String) -> Color:
	if _texture_average.has(id):
		return _texture_average[id]
	var avg := Color(0.5, 0.5, 0.5)
	var tex := texture(id)
	if tex != null:
		var img := tex.get_image()
		img.clear_mipmaps()
		img.resize(1, 1, Image.INTERPOLATE_LANCZOS)
		avg = img.get_pixel(0, 0).srgb_to_linear()
	_texture_average[id] = avg
	return avg


# ---------------------------------------------------------------- sounds

## Returns [sound, volume]. The sound is an AudioStream, an Array of them (several takes of one
## sound), or a String naming a built-in placeholder; null for an unknown id.
func sound(id: String) -> Array:
	var entry: Dictionary = (manifest["sounds"] as Dictionary).get(id, {})
	if entry.is_empty():
		_warn_once("sound:" + id, "No sound entry for asset id '%s'" % id)
		return [null, 1.0]
	# The settings choose between the new sounds and music and the classic ones. In classic
	# mode a sound the first version did not have stays silent.
	var style: String = Settings.values["music_style" if id.begins_with("music.") else "sfx_style"]
	if style == "classic" and not _is_modded(id):
		if not entry.has("classic"):
			return [null, 1.0]
		entry = entry["classic"]
	var key := id + ":" + style
	if not _sound_cache.has(key):
		_sound_cache[key] = _load_sound(id, entry)
	return [_sound_cache[key], float(entry.get("volume", 1.0))]


## A sound a mod has put in is the player's own choice: it plays in both styles.
func _is_modded(id: String) -> bool:
	return _modded_sounds.has(id)


func _load_sound(id: String, entry: Dictionary) -> Variant:
	# "files": several takes of one sound, picked at random each time; "file": just one.
	var names: Array = entry.get("files", [])
	if entry.has("file"):
		names = [entry["file"]]
	var streams: Array = []
	for rel: Variant in names:
		var path := _file_path(String(rel))
		var stream: AudioStream = null
		if FileAccess.file_exists(path):
			if path.ends_with(".ogg"):
				stream = AudioStreamOggVorbis.load_from_file(path)
			elif path.ends_with(".wav"):
				stream = AudioStreamWAV.load_from_file(path)
		if stream == null:
			_warn_once("sound:" + id, "Sound file for '%s' could not be loaded (%s)" % [id, path])
			continue
		if bool(entry.get("loop", false)):
			_make_loop(stream)
		streams.append(stream)
	if streams.size() == 1:
		return streams[0]
	if streams.size() > 1:
		return streams
	return String(entry.get("synth", "tick"))


## Sets a stream to repeat from end to start.
func _make_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = w.data.size() / (2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1) / (2 if w.stereo else 1)
