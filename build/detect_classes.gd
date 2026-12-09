extends SceneTree
## Writes a Godot feature build profile (slime.gdbuild) listing the engine
## classes this project never uses, so the export templates can leave them out.
##
## Run it with the official Godot 4.7.2 editor, from the project folder:
##
##     godot --headless --path . --script res://build/detect_classes.gd -- build/slime.gdbuild
##
## It follows the editor's Project > Tools > Engine Compilation Configuration
## Editor > "Detect from Project", but keeps a class whenever in doubt:
##
## * Every file that loads as a resource keeps its type, and scenes and
##   resources keep every `type="..."` they mention.
## * Every identifier in a script (or scene) that names a class keeps it.
## * Then, until nothing changes: for every kept class, each of its methods,
##   properties and signals whose name appears anywhere in the project keeps
##   the classes it returns, holds or passes. (The editor resolves each name
##   in context; this matches names only, so it can keep more, never less.)
## * The classes the editor always keeps, plus a few engine internals below.
##
## As in the editor, only classes deriving from Node or Resource are disabled,
## and only the topmost class of each unused branch is listed. The output is
## sorted so it diffs cleanly; CI regenerates it and fails if the committed
## copy is out of date.

## The editor always keeps these and everything deriving from them.
const ALWAYS_KEEP_TREES: Array[String] = ["Font", "InputEvent", "ShaderInclude", "StyleBox", "Window"]

## Classes the engine needs that a project doesn't name. Some switch features
## on or off by whether the class is enabled. Others are created inside nodes
## the game uses: a disabled class still works when the engine creates it
## (it is registered on first use), but only after its constructor has run,
## which skips the project settings some classes define, so keep them. Their
## code is in the binary either way.
const ALWAYS_KEEP: Array[String] = [
	"Image",  # Registers the image loaders; the window icon is loaded at startup.
	"Shader",  # Registers the .gdshader loader.
	"World2D",  # Every viewport has one of each.
	"World3D",
	"StandardMaterial3D",  # SceneTree's default material.
	"Label",  # Tooltips.
	# Inside PopupMenu (the right-click menu) and its ScrollContainer.
	"HScrollBar",
	"LineEdit",
	"Panel",
	"PanelContainer",
	"ScrollContainer",
	"TextureRect",
	"Timer",
	"VBoxContainer",
	"VScrollBar",
]

var _used := {}  # Class name -> true.
var _words := {}  # Every identifier in the project's scripts and scenes.
var _members := {}  # Class name -> {member name -> [class names]}.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("usage: godot --headless --path . --script res://build/detect_classes.gd -- <output.gdbuild>")
		quit(2)
		return

	var files: Array[String] = []
	_walk("res://", files)
	for path in files:
		_scan_file(path)
	for word in _words:
		_use(word)
	for root in ALWAYS_KEEP_TREES:
		_use(root)
		for c in ClassDB.get_inheriters_from_class(root):
			_use(c)
	for c in ALWAYS_KEEP:
		_use(c)

	_index_members()
	var changed := true
	while changed:
		changed = false
		for c in _used.keys():
			var p := String(ClassDB.get_parent_class(c))
			if p != "" and not _used.has(p):
				_used[p] = true
				changed = true
			var members: Dictionary = _members.get(c, {})
			for member in members:
				if not _words.has(member):
					continue
				for k in members[member]:
					if not _used.has(k):
						_used[k] = true
						changed = true

	var disabled: Array[String] = []
	for c in ClassDB.get_class_list():
		if not _is_runtime(c) or _used.has(c):
			continue
		if c != "Node" and c != "Resource" and not ClassDB.is_parent_class(c, "Node") and not ClassDB.is_parent_class(c, "Resource"):
			continue
		var parent := String(ClassDB.get_parent_class(c))
		if parent == "" or _used.has(parent):
			disabled.append(c)
	disabled.sort()

	var out_path := args[0]
	if out_path.is_relative_path():
		out_path = ProjectSettings.globalize_path("res://").path_join(out_path)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		printerr("Can't write %s: %s" % [out_path, error_string(FileAccess.get_open_error())])
		quit(1)
		return
	f.store_string(JSON.stringify({"type": "build_profile", "disabled_classes": disabled}, "\t") + "\n")
	f.close()
	print("Kept %d classes; disabled %d unused class trees in %s" % [_used.size(), disabled.size(), out_path])
	if OS.get_environment("DETECT_CLASSES_VERBOSE") != "":
		var kept := _used.keys()
		kept.sort()
		print("Kept: ", " ".join(kept))
	quit(0)


## Editor-only classes never ship in a game.
func _is_runtime(c: String) -> bool:
	return ClassDB.class_exists(c) and ClassDB.class_get_api_type(c) == ClassDB.API_CORE


func _use(c: String) -> void:
	if _is_runtime(c):
		_used[c] = true


func _walk(dir_path: String, out: Array[String]) -> void:
	if FileAccess.file_exists(dir_path.path_join(".gdignore")):
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for file in dir.get_files():
		if file.get_extension() not in ["import", "uid"]:
			out.append(dir_path.path_join(file))
	for sub in dir.get_directories():
		if not sub.begins_with("."):
			_walk(dir_path.path_join(sub), out)


func _scan_file(path: String) -> void:
	# The type the file loads as (PackedScene, GDScript, Shader, an imported
	# texture...). Files exported as-is, like the PNG icon, aren't resources.
	var import := ConfigFile.new()
	var importer := ""
	if import.load(path + ".import") == OK:
		importer = import.get_value("remap", "importer", "")
	if importer not in ["keep", "skip"] and ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res != null:
			_use(res.get_class())

	var ext := path.get_extension()
	if ext not in ["gd", "tscn", "tres"]:
		return
	var text := FileAccess.get_file_as_string(path)
	if ext != "gd":
		var types := RegEx.create_from_string("(?:type=\"|Object\\()(\\w+)")
		for m in types.search_all(text):
			_use(m.get_string(1))
	var ident := RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*")
	for m in ident.search_all(text):
		_words[m.get_string()] = true


## For every engine class: member name -> classes the member returns, holds,
## or passes to signal handlers.
func _index_members() -> void:
	for c in ClassDB.get_class_list():
		if not _is_runtime(c):
			continue
		var members := {}
		for m in ClassDB.class_get_method_list(c, true):
			_index(members, m.name, m.return)
		for p in ClassDB.class_get_property_list(c, true):
			_index(members, p.name, p)
		for s in ClassDB.class_get_signal_list(c, true):
			for a in s.args:
				_index(members, s.name, a)
		if not members.is_empty():
			_members[String(c)] = members


func _index(members: Dictionary, member: String, info: Dictionary) -> void:
	var names: Array[String] = [String(info.get("class_name", ""))]
	# Resource-typed properties and typed arrays name their class in the hint
	# ("Texture2D", "24/17:Node"...).
	for part in String(info.get("hint_string", "")).split(",", false):
		names.append(part.get_slice(":", part.get_slice_count(":") - 1).strip_edges())
	for n in names:
		if _is_runtime(n):
			if not members.has(member):
				members[member] = []
			if not members[member].has(n):
				members[member].append(n)
