extends Control
## Alur layar: Menu (isi nama) -> Pilih Mutant -> Battle (peta acak) -> Hasil.

const GameThemeScript := preload("res://scripts/game_theme.gd")
const FighterScript := preload("res://scripts/fighter.gd")
const BattleScript := preload("res://scripts/battle.gd")

const BG_PATHS := [
	"res://assets/bg/bg_gua_lava.png",
	"res://assets/bg/bg_kota_hancur.png",
	"res://assets/bg/bg_rawa_beracun.png",
]

var player_name := ""
var mutant_idx := 0
var difficulty_idx := 1
var current: Control = null


func _ready() -> void:
	randomize()
	theme = GameThemeScript.build()
	_show_menu()


func _swap(node: Control) -> void:
	if current != null:
		current.queue_free()
	current = node
	add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _fullrect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _title(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	return l


func _button(text: String, min_size: Vector2 = Vector2(260, 56)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	return b


func _background(path: String) -> Control:
	var root := Control.new()
	var bg := TextureRect.new()
	bg.texture = load(path)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	root.add_child(bg)
	_fullrect(bg)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	root.add_child(dim)
	_fullrect(dim)
	return root


# ---------------------------------------------------------------- MENU
func _show_menu() -> void:
	var root := _background(BG_PATHS[randi() % BG_PATHS.size()])
	_swap(root)

	var center := CenterContainer.new()
	root.add_child(center)
	_fullrect(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var t := _title("ODDEY\nADVENTURE", 46)
	t.add_theme_color_override("font_color", Color(1.0, 0.72, 0.3))
	vb.add_child(t)

	var sub := Label.new()
	sub.text = "Jawab soal dengan benar untuk menyerang. Kalahkan Enemys!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sub)

	var name_lbl := Label.new()
	name_lbl.text = "Nama pemain:"
	vb.add_child(name_lbl)

	var edit := LineEdit.new()
	edit.placeholder_text = "Ketik namamu di sini..."
	edit.text = player_name
	edit.max_length = 14
	edit.custom_minimum_size = Vector2(0, 48)
	vb.add_child(edit)

	var start := _button("MULAI")
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(start)
	var quit := _button("KELUAR")
	quit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(quit)

	var go := func() -> void:
		var n := edit.text.strip_edges()
		player_name = n if n != "" else "Pemain"
		_show_select()
	start.pressed.connect(go)
	edit.text_submitted.connect(func(_t: String) -> void: go.call())
	quit.pressed.connect(func() -> void: get_tree().quit())
	edit.grab_focus()


# ---------------------------------------------------------------- PILIH MUTANT
func _show_select() -> void:
	var root := _background(BG_PATHS[randi() % BG_PATHS.size()])
	_swap(root)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	root.add_child(vb)
	_fullrect(vb)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER

	var t := _title("%s, pilih mutant-mu!" % player_name, 40)
	t.add_theme_color_override("font_color", Color(1.0, 0.72, 0.3))
	vb.add_child(t)

	var hint := _title("Lawan (Enemys) otomatis memakai mutant berikutnya. Peta pertarungan diacak.", 20)
	vb.add_child(hint)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	vb.add_child(row)

	for i in range(4):
		var card := PanelContainer.new()
		row.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)

		var nm := Label.new()
		nm.text = "Mutant %d" % (i + 1)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_size_override("font_size", 26)
		cv.add_child(nm)

		var pic := TextureRect.new()
		pic.texture = load("res://assets/mutant/walk_1.png")
		pic.flip_h = true
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(230, 170)
		pic.material = FighterScript.make_hue_material(FighterScript.HUES[i])
		cv.add_child(pic)

		var foe := Label.new()
		foe.text = "Lawan: Mutant %d" % (i + 1)
		foe.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		foe.add_theme_color_override("font_color", Color(1.0, 0.8, 0.6))
		cv.add_child(foe)

		var pick := _button("PILIH", Vector2(200, 52))
		pick.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(pick)
		pick.pressed.connect(_on_pick.bind(i))

	var back := _button("< KEMBALI", Vector2(200, 52))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_show_menu)
	vb.add_child(back)


func _on_pick(i: int) -> void:
	mutant_idx = i
	_show_difficulty_select()


# ---------------------------------------------------------------- PILIH KESULITAN
func _show_difficulty_select() -> void:
	# Latar umum untuk layar pemilihan tingkat ancaman.
	var root := _background("res://assets/bg/extra/bg_arena_night.png")
	_swap(root)

	var center := CenterContainer.new()
	root.add_child(center)
	_fullrect(center)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(layout)

	var title := _title("PILIH TINGKAT ANCAMAN", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.65))
	layout.add_child(title)

	var selected := _title("MUTANT %d TERPILIH" % (mutant_idx + 1), 18)
	layout.add_child(selected)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	layout.add_child(row)

	var difficulty_cards := [
		{
			"rank": "I",
			"name": "SURVIVOR",
			"description": "Ancaman rendah",
			"stats": "HP 80%  |  DMG 80%  |  40 DETIK",
			"color": Color(0.35, 0.95, 0.55),
			"image": "res://assets/bg/difficulty/bg_difficulty_survivor.png"
		},
		{
			"rank": "II",
			"name": "HUNTER",
			"description": "Mutant mulai beradaptasi",
			"stats": "HP 100%  |  DMG 100%  |  30 DETIK",
			"color": Color(1.0, 0.72, 0.25),
			"image": "res://assets/bg/difficulty/bg_difficulty_hunter.png"
		},
		{
			"rank": "III",
			"name": "APEX",
			"description": "Ancaman ekstrem",
			"stats": "HP 130%  |  DMG 125%  |  22 DETIK",
			"color": Color(1.0, 0.32, 0.32),
			"image": "res://assets/bg/difficulty/bg_difficulty_apex.png"
		}
	]

	for i in range(difficulty_cards.size()):
		var data: Dictionary = difficulty_cards[i]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(225, 0)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.055, 0.035, 0.075, 0.94)
		card_style.border_color = data["color"]
		card_style.set_border_width_all(2)
		card_style.set_corner_radius_all(8)
		card_style.content_margin_left = 10
		card_style.content_margin_right = 10
		card_style.content_margin_top = 10
		card_style.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel", card_style)
		row.add_child(card)

		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 7)
		card.add_child(content)

		var preview := TextureRect.new()
		preview.texture = load(data["image"])
		preview.custom_minimum_size = Vector2(0, 118)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		content.add_child(preview)

		var name_label := _title("%s  %s" % [data["rank"], data["name"]], 23)
		name_label.add_theme_color_override("font_color", data["color"])
		content.add_child(name_label)

		var description := Label.new()
		description.text = data["description"]
		description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		description.add_theme_font_size_override("font_size", 14)
		content.add_child(description)

		var stats := Label.new()
		stats.text = data["stats"]
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stats.add_theme_font_size_override("font_size", 11)
		stats.add_theme_color_override("font_color", data["color"])
		content.add_child(stats)

		var choose := _button("PILIH", Vector2(180, 42))
		choose.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		content.add_child(choose)
		choose.pressed.connect(_on_difficulty_pick.bind(i))

	var back := _button("< KEMBALI", Vector2(190, 42))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_show_select)
	layout.add_child(back)

func _on_difficulty_pick(i: int) -> void:
	difficulty_idx = clampi(i, 0, 2)
	_start_battle()


# ---------------------------------------------------------------- BATTLE
func _start_battle() -> void:
	var enemy_idx := (mutant_idx + 1) % 4   # Mutant 1 -> lawan Mutant 2, dst.
	var map_idx := randi() % 3              # peta acak
	var b = BattleScript.new()
	b.setup(player_name, mutant_idx, enemy_idx, map_idx, difficulty_idx)
	b.rematch.connect(_start_battle)
	b.to_menu.connect(_show_menu)
	_swap(b)
