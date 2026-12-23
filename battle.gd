extends Control
## Pertarungan turn-based berbasis kuis.
## Giliran pemain: jawab soal -> benar = pilih aksi, salah/waktu habis = otomatis bertahan.

signal rematch
signal to_menu

const UI := "res://assets/ui/"
const FighterScript := preload("res://scripts/fighter.gd")
const PlayerFighterScript := preload("res://scripts/player_fighter.gd")
const QuestionBankScript := preload("res://scripts/question_bank.gd")

# ---- Pengaturan ----
const BASE_HP := 10000
const BUFF_HP := 13000
const MAX_MP := 100
const START_MP := 50
const BASE_TIME := 30.0
const ENEMY_BUFF_TIME := 40.0
const PLAYER_BUFF_TIME := 20.0
const ULT_STREAK := 3
const LAVA_ATK_MULT := 1.3
const LAVA_REC_MULT := 1.5

const COST_POUNCE := 30
const COST_HEAL := 30
const COST_ULT := 10
const GAIN_DEFEND := 30
const GAIN_FAIL := 8
const HEAL_AMOUNT := 1800
const ULT_HEAL := 600
const FLOOR_Y := 590.0

# ---- Hadiah Combo ----
const COMBO_TARGET := 3
const COMBO_HEAL_AMOUNT := 2500
const COMBO_BUFF_MULT := 1.5
const COMBO_DEBUFF_MULT := 0.6
const COMBO_EFFECT_TURNS := 3

const MAPS := [
	{"name": "Goa Lava", "bg": "res://assets/bg/bg_gua_lava.png", "buff": "lava"},
	{"name": "Kota Hancur", "bg": "res://assets/bg/bg_kota_hancur.png", "buff": "city"},
	{"name": "Rawa Beracun", "bg": "res://assets/bg/bg_rawa_beracun.png", "buff": "swamp"},
]

enum Phase { QUESTION, ACTION, BUSY, OVER }

# ---- Konfigurasi dari main ----
var player_name := "Pemain"
var p_idx := 0
var e_idx := 1
var map_idx := 0
var difficulty_idx := 1

# ---- Status pertarungan ----
var buff_side := "none"
var buff_kind := ""
var time_limit := BASE_TIME
var time_left := 0.0
var phase: Phase = Phase.BUSY

var p_hp := BASE_HP
var p_hp_max := BASE_HP
var p_mp := START_MP
var e_hp := BASE_HP
var e_hp_max := BASE_HP
var e_mp := START_MP

var p_def := false
var e_def := false

var correct_streak := 0
var wrong_streak := 0
var ult_ready := false
var enemy_ult_ready := false

# ---- Combo Reward ----
var quiz_combo := 0
var player_reward_buff := 0
var enemy_reward_debuff := 0

var current_q: Dictionary = {}
var bank

# ---- Node ----
var player_f
var enemy_f

var p_hp_bars: Array = []
var p_mp_bars: Array = []
var e_hp_bars: Array = []
var e_mp_bars: Array = []

var p_hp_lbl: Label
var p_mp_lbl: Label
var e_hp_lbl: Label
var e_mp_lbl: Label

var p_status_lbl: Label
var e_status_lbl: Label
var log_lbl: Label

var qpanel: PanelContainer
var content: VBoxContainer
var time_bar: ProgressBar
var time_lbl: Label
var answer_buttons: Array = []


func setup(pname: String, player_idx: int, enemy_idx: int, map_index: int, level_index: int = 1) -> void:
	player_name = pname
	p_idx = clampi(player_idx, 0, 3)
	e_idx = clampi(enemy_idx, 0, 3)
	map_idx = clampi(map_index, 0, MAPS.size() - 1)
	difficulty_idx = clampi(level_index, 0, 2)


func _ready() -> void:
	randomize()
	bank = QuestionBankScript.new()
	_apply_map_buffs()
	_build_scene()
	_build_hud()
	_build_panel()
	_refresh_hud(true)
	_intro()


# ======================================================================
# TINGKAT KESULITAN
# ======================================================================

func _difficulty_name() -> String:
	return ["SURVIVOR", "HUNTER", "APEX"][difficulty_idx]


func _enemy_damage_multiplier() -> float:
	return [0.80, 1.0, 1.25][difficulty_idx]


func _enemy_hp_multiplier() -> float:
	return [0.80, 1.0, 1.30][difficulty_idx]


func _difficulty_time() -> float:
	return [40.0, 30.0, 22.0][difficulty_idx]


# ======================================================================
# BUFF PETA
# ======================================================================

func _apply_map_buffs() -> void:
	var m: Dictionary = MAPS[map_idx]
	p_hp_max = BASE_HP
	e_hp_max = BASE_HP

	match m["buff"]:
		"city":
			buff_side = "enemy"
			buff_kind = "hp"
			e_hp_max = BUFF_HP
		"swamp":
			buff_side = "player"
			buff_kind = "hp"
			p_hp_max = BUFF_HP
		"lava":
			buff_side = "player" if randi() % 2 == 0 else "enemy"
			buff_kind = "stats"

	e_hp_max = int(round(e_hp_max * _enemy_hp_multiplier()))
	p_hp = p_hp_max
	e_hp = e_hp_max
	p_mp = START_MP
	e_mp = START_MP
	time_limit = _difficulty_time()

	if buff_side == "enemy":
		time_limit += 5.0
	elif buff_side == "player":
		time_limit = maxf(15.0, time_limit - 5.0)


func _atk(side: String) -> float:
	return LAVA_ATK_MULT if buff_kind == "stats" and buff_side == side else 1.0


func _rec(side: String) -> float:
	return LAVA_REC_MULT if buff_kind == "stats" and buff_side == side else 1.0


func _buff_text() -> String:
	var m: Dictionary = MAPS[map_idx]
	var who := player_name if buff_side == "player" else "Enemys"
	var line := ""

	if buff_kind == "hp":
		line = "%s mendapat BUFF HP (%d)" % [who, BUFF_HP]
	else:
		line = "%s mendapat BUFF Serangan x%.1f, MP & HP pulih x%.1f" % [
			who, LAVA_ATK_MULT, LAVA_REC_MULT
		]

	return "%s | LEVEL %d: %s\n%s | Waktu menjawab: %d detik" % [
		m["name"], difficulty_idx + 1, _difficulty_name(), line, int(time_limit)
	]


# ======================================================================
# MEMBANGUN SCENE
# ======================================================================

func _build_scene() -> void:
	var m: Dictionary = MAPS[map_idx]

	var bg := TextureRect.new()
	bg.texture = load(m["bg"])
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Karakter utama: seluruh animasi dikelola oleh player_fighter.gd.
	player_f = PlayerFighterScript.new()
	player_f.setup(0.75)
	player_f.place(Vector2(250, FLOOR_Y - 60.0))
	add_child(player_f)

	# Mutant lawan.
	enemy_f = FighterScript.new()
	enemy_f.setup(e_idx, false, 1.35)
	enemy_f.place(Vector2(850, FLOOR_Y))
	add_child(enemy_f)


func _trainer_attack(dir: float, move_set: String = "attack_1") -> void:
	if player_f != null:
		await player_f.attack(dir, move_set)


func _play_trainer_skill(skill_name: String) -> void:
	if player_f != null:
		await player_f.play_skill(skill_name)


func _trainer_hurt() -> void:
	if player_f != null:
		await player_f.hurt()


func _make_bar(parent: Control, pos: Vector2, sc: float, fill_path: String, rtl: bool, tint: Color) -> Array:
	var under := TextureRect.new()
	under.texture = load(UI + "bar_under.png")
	under.position = pos
	under.scale = Vector2(sc, sc)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(under)

	var out: Array = [under]
	var paths := [UI + "bar_fill_delay.png", fill_path]
	for p in paths:
		var b := TextureProgressBar.new()
		b.texture_progress = load(p)
		b.position = pos
		b.scale = Vector2(sc, sc)
		b.min_value = 0
		b.max_value = 100
		b.value = 100
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if rtl:
			b.fill_mode = TextureProgressBar.FILL_RIGHT_TO_LEFT
		parent.add_child(b)
		out.append(b)

	(out[2] as TextureProgressBar).tint_progress = tint
	return out


func _bar_label(parent: Control, pos: Vector2, sz: Vector2, font_size: int, align: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build_hud() -> void:
	var hud := Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var white := Color(1, 1, 1)
	var mp_tint := Color(0.45, 0.7, 1.0)

	# Pemain
	var heart := TextureRect.new()
	heart.texture = load(UI + "icon_heart.png")
	heart.position = Vector2(18, 30)
	hud.add_child(heart)

	var pn := _bar_label(hud, Vector2(80, 4), Vector2(300, 28), 20, HORIZONTAL_ALIGNMENT_LEFT)
	pn.text = "%s  (Mutant %d)" % [player_name, p_idx + 1]
	p_hp_bars = _make_bar(hud, Vector2(80, 32), 1.25, UI + "bar_fill_player.png", false, white)
	p_hp_lbl = _bar_label(hud, Vector2(80, 32), Vector2(280, 50), 18, HORIZONTAL_ALIGNMENT_CENTER)
	p_mp_bars = _make_bar(hud, Vector2(80, 84), 0.8, UI + "bar_fill_player.png", false, mp_tint)
	p_mp_lbl = _bar_label(hud, Vector2(80, 84), Vector2(179, 32), 15, HORIZONTAL_ALIGNMENT_CENTER)
	p_status_lbl = _bar_label(hud, Vector2(80, 116), Vector2(300, 24), 15, HORIZONTAL_ALIGNMENT_LEFT)
	p_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))

	# Musuh
	var skull := TextureRect.new()
	skull.texture = load(UI + "icon_skull.png")
	skull.position = Vector2(1218, 28)
	hud.add_child(skull)
	var en := _bar_label(hud, Vector2(900, 4), Vector2(300, 28), 20, HORIZONTAL_ALIGNMENT_RIGHT)
	en.text = "musuh  (Mutant %d)" % (e_idx + 1)
	e_hp_bars = _make_bar(hud, Vector2(920, 32), 1.25, UI + "bar_fill_enemy.png", true, white)
	e_hp_lbl = _bar_label(hud, Vector2(920, 32), Vector2(280, 50), 18, HORIZONTAL_ALIGNMENT_CENTER)
	e_mp_bars = _make_bar(hud, Vector2(1021, 84), 0.8, UI + "bar_fill_player.png", true, mp_tint)
	e_mp_lbl = _bar_label(hud, Vector2(1021, 84), Vector2(179, 32), 15, HORIZONTAL_ALIGNMENT_CENTER)
	e_status_lbl = _bar_label(hud, Vector2(900, 116), Vector2(300, 24), 15, HORIZONTAL_ALIGNMENT_RIGHT)
	e_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))

	# Banner peta
	var banner := _bar_label(hud, Vector2(390, 4), Vector2(500, 64), 16, HORIZONTAL_ALIGNMENT_CENTER)
	banner.text = _buff_text()
	banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))

	# Log pesan
	var lp := PanelContainer.new()
	lp.position = Vector2(150, 622)
	lp.custom_minimum_size = Vector2(980, 84)
	lp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(lp)
	log_lbl = Label.new()
	log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	log_lbl.add_theme_font_size_override("font_size", 20)
	log_lbl.custom_minimum_size = Vector2(920, 50)
	lp.add_child(log_lbl)
		# Tombol kembali ke menu
	var quit_button := Button.new()
	quit_button.text = "KELUAR"
	quit_button.position = Vector2(18, 155)
	quit_button.custom_minimum_size = Vector2(150, 45)
	hud.add_child(quit_button)

	quit_button.pressed.connect(_on_quit_pressed)
func _on_quit_pressed() -> void:
	to_menu.emit()

func _build_panel() -> void:
	qpanel = PanelContainer.new()
	qpanel.position = Vector2(240, 150)
	qpanel.custom_minimum_size = Vector2(800, 0)
	qpanel.visible = false
	add_child(qpanel)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	qpanel.add_child(content)


# ======================================================================
# HUD
# ======================================================================

func _set_bar(bars: Array, value: int, maxv: int, instant: bool) -> void:
	if bars.size() < 3:
		return
	var delay: TextureProgressBar = bars[1]
	var fill: TextureProgressBar = bars[2]
	fill.max_value = maxv
	delay.max_value = maxv
	fill.value = value
	if instant:
		delay.value = value
	else:
		var t := create_tween()
		t.tween_property(delay, "value", float(value), 0.5).set_delay(0.4)


func _status_text(side: String) -> String:
	var parts: Array = []
	if buff_side == side:
		parts.append("BUFF PETA")

	if side == "player":
		parts.append("COMBO: %d/3" % quiz_combo)
		if player_reward_buff > 0:
			parts.append("BUFF DMG x1.5 (%d)" % player_reward_buff)
		if p_def:
			parts.append("Bertahan")
		if ult_ready:
			parts.append("ULTIMATE SIAP!")
		else:
			parts.append("Benar beruntun: %d" % correct_streak)
	else:
		if enemy_reward_debuff > 0:
			parts.append("DEBUFF DMG x0.6 (%d)" % enemy_reward_debuff)
		if e_def:
			parts.append("Bertahan")
		if enemy_ult_ready:
			parts.append("SIAP ULTIMATE!")
		else:
			parts.append("Salahmu: %d" % wrong_streak)
	return " | ".join(parts)


func _refresh_hud(instant := false) -> void:
	_set_bar(p_hp_bars, p_hp, p_hp_max, instant)
	_set_bar(e_hp_bars, e_hp, e_hp_max, instant)
	_set_bar(p_mp_bars, p_mp, MAX_MP, true)
	_set_bar(e_mp_bars, e_mp, MAX_MP, true)
	p_hp_lbl.text = "HP %d / %d" % [p_hp, p_hp_max]
	e_hp_lbl.text = "HP %d / %d" % [e_hp, e_hp_max]
	p_mp_lbl.text = "MP %d/%d" % [p_mp, MAX_MP]
	e_mp_lbl.text = "MP %d/%d" % [e_mp, MAX_MP]
	p_status_lbl.text = _status_text("player")
	e_status_lbl.text = _status_text("enemy")


func _log(text: String) -> void:
	log_lbl.text = text


func _float_text(pos: Vector2, text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.position = pos - Vector2(50, 0)
	l.z_index = 50
	add_child(l)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(l, "position:y", pos.y - 70.0, 0.9)
	t.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.5)
	t.chain().tween_callback(l.queue_free)


func _head_pos(side: String) -> Vector2:
	if side == "player":
		return player_f.position + Vector2(0, -145)
	return enemy_f.position + Vector2(0, -290)


# ======================================================================
# PANEL SOAL DAN AKSI
# ======================================================================

func _clear_content() -> void:
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()
	answer_buttons.clear()
	time_bar = null
	time_lbl = null


func _mk_button(text: String, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b


func _build_question_ui() -> void:
	_clear_content()
	qpanel.visible = true

	var top := HBoxContainer.new()
	content.add_child(top)
	var info := Label.new()
	info.text = "GILIRANMU - jawab dengan benar!"
	if ult_ready:
		info.text = "ULTIMATE SIAP! Jawab benar untuk melepaskannya!"
		info.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)

	time_lbl = Label.new()
	time_lbl.text = "%d dtk" % int(time_limit)
	top.add_child(time_lbl)

	time_bar = ProgressBar.new()
	time_bar.min_value = 0
	time_bar.max_value = time_limit
	time_bar.value = time_limit
	time_bar.show_percentage = false
	time_bar.custom_minimum_size = Vector2(0, 12)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.06, 0.18)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color(1.0, 0.65, 0.2)
	time_bar.add_theme_stylebox_override("background", bg)
	time_bar.add_theme_stylebox_override("fill", fg)
	content.add_child(time_bar)

	var q := Label.new()
	q.text = current_q["q"]
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.custom_minimum_size = Vector2(740, 52)
	q.add_theme_font_size_override("font_size", 22)
	q.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8))
	content.add_child(q)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)
	var choices: Array = current_q["choices"]
	for i in range(choices.size()):
		var b := _mk_button("%s. %s" % [char(65 + i), choices[i]], Vector2(360, 50))
		b.pressed.connect(_on_answer.bind(i))
		grid.add_child(b)
		answer_buttons.append(b)


func _show_actions() -> void:
	phase = Phase.ACTION
	_clear_content()
	qpanel.visible = true
	var t := Label.new()
	t.text = "BENAR! Pilih aksimu:"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	content.add_child(t)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)

	var b1 := _mk_button("Serangan Biasa", Vector2(360, 56))
	b1.tooltip_text = "Damage sedang, tanpa biaya MP."
	b1.pressed.connect(_on_action.bind("attack"))
	grid.add_child(b1)

	var b2 := _mk_button("Terkam  (-%d MP)  damage besar" % COST_POUNCE, Vector2(360, 56))
	b2.disabled = p_mp < COST_POUNCE
	b2.pressed.connect(_on_action.bind("pounce"))
	grid.add_child(b2)

	var b3 := _mk_button("Bertahan  (+%d MP)" % int(GAIN_DEFEND * _rec("player")), Vector2(360, 56))
	b3.pressed.connect(_on_action.bind("defend"))
	grid.add_child(b3)

	var b4 := _mk_button("Pulihkan HP  (-%d MP)" % COST_HEAL, Vector2(360, 56))
	b4.disabled = p_mp < COST_HEAL or p_hp >= p_hp_max
	b4.pressed.connect(_on_action.bind("heal"))
	grid.add_child(b4)
	_log("Soal dijawab BENAR! Pilih serangan, bertahan, atau pemulihan.")

	if ult_ready:
		var b5 := _mk_button("ULTIMATE  (-%d MP)" % COST_ULT, Vector2(360, 56))
		b5.disabled = p_mp < COST_ULT
		b5.tooltip_text = "Serangan pamungkas dengan damage besar dan pemulihan HP."
		b5.pressed.connect(_on_action.bind("ultimate"))
		grid.add_child(b5)
# =======================
func _show_combo_rewards() -> void:
	phase = Phase.ACTION
	_clear_content()
	qpanel.visible = true

	var title := Label.new()
	title.text = "COMBO x3! PILIH SATU HADIAH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
	content.add_child(title)

	var desc := Label.new()
	desc.text = "Hebat! Kamu menjawab 3 soal dengan benar berturut-turut."
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(desc)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	content.add_child(grid)

	grid.add_child(_make_combo_reward_card(
		"HEALING",
		"Pulihkan 2.500 HP",
		"res://assets/ui/combo/reward_healing.png",
		"heal"
	))

	grid.add_child(_make_combo_reward_card(
		"BUFF",
		"Damage +50%\n3 serangan",
		"res://assets/ui/combo/reward_buff.png",
		"buff"
	))

	grid.add_child(_make_combo_reward_card(
		"DEBUFF MUSUH",
		"Damage musuh -40%\n3 serangan",
		"res://assets/ui/combo/reward_debuff.png",
		"debuff"
	))

	_log("COMBO x3! Pilih satu hadiah untuk melanjutkan pertarungan.")

func _make_combo_reward_card(
	reward_name: String,
	description: String,
	image_path: String,
	reward_type: String
) -> PanelContainer:

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(235, 220)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 5)
	card.add_child(layout)

	var reward_image := TextureRect.new()
	reward_image.texture = load(image_path)
	reward_image.custom_minimum_size = Vector2(120, 120)
	reward_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	reward_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	layout.add_child(reward_image)

	var name_label := Label.new()
	name_label.text = reward_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 20)
	layout.add_child(name_label)

	var desc_label := Label.new()
	desc_label.text = description
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(desc_label)

	var choose_button := Button.new()
	choose_button.text = "PILIH"
	choose_button.custom_minimum_size = Vector2(0, 38)
	choose_button.pressed.connect(_choose_combo_reward.bind(reward_type))
	layout.add_child(choose_button)

	return card

func _choose_combo_reward(reward: String) -> void:
	if phase != Phase.ACTION:
		return
	phase = Phase.BUSY
	qpanel.visible = false

	match reward:
		"heal":
			await _play_trainer_skill("heal")
			var amount := mini(COMBO_HEAL_AMOUNT, p_hp_max - p_hp)
			p_hp = mini(p_hp_max, p_hp + COMBO_HEAL_AMOUNT)
			_float_text(_head_pos("player"), "+%d HP" % amount, Color(0.5, 1.0, 0.5))
			_log("Hadiah HEALING! Kamu memulihkan %d HP." % amount)
		"buff":
			await _play_trainer_skill("buff")
			player_reward_buff = COMBO_EFFECT_TURNS
			_log("Hadiah BUFF! Damage seranganmu naik 50% selama 3 serangan.")
		"debuff":
			await _play_trainer_skill("debuff")
			enemy_reward_debuff = COMBO_EFFECT_TURNS
			_log("Hadiah DEBUFF! Damage musuh turun 40% selama 3 serangan.")

	_refresh_hud()
	await get_tree().create_timer(1.3).timeout
	if _someone_dead():
		return
	await _enemy_turn()


# ======================================================================
# ALUR GILIRAN
# ======================================================================

func _intro() -> void:
	phase = Phase.BUSY
	_log("Pertarungan dimulai di %s!" % MAPS[map_idx]["name"])
	await get_tree().create_timer(1.8).timeout
	_begin_player_turn()


func _begin_player_turn() -> void:
	if phase == Phase.OVER:
		return
	p_def = false
	current_q = bank.next_question(p_idx)
	time_left = time_limit
	phase = Phase.QUESTION
	_build_question_ui()
	_refresh_hud()
	_log("Giliran %s! Jawab sebelum waktu habis." % player_name)


func _process(delta: float) -> void:
	if phase != Phase.QUESTION or time_bar == null:
		return
	time_left -= delta
	time_bar.value = maxf(time_left, 0.0)
	time_lbl.text = "%d dtk" % ceili(maxf(time_left, 0.0))
	if time_left <= 0.0:
		_on_answer(-1)


func _on_answer(i: int) -> void:
	if phase != Phase.QUESTION:
		return
	phase = Phase.BUSY
	var correct: int = current_q["correct"]
	for b in answer_buttons:
		b.disabled = true
	if correct >= 0 and correct < answer_buttons.size():
		(answer_buttons[correct] as Button).modulate = Color(0.5, 1.0, 0.5)
	if i >= 0 and i != correct and i < answer_buttons.size():
		(answer_buttons[i] as Button).modulate = Color(1.0, 0.45, 0.45)
	await get_tree().create_timer(0.8).timeout
	if i == correct:
		await _on_correct()
	else:
		await _on_wrong(i == -1)



func _on_correct() -> void:
	correct_streak += 1
	wrong_streak = 0
	quiz_combo += 1

	# Tiga jawaban benar berturut-turut membuka pilihan hadiah.
	if quiz_combo >= COMBO_TARGET:
		quiz_combo = 0
		_refresh_hud()
		_show_combo_rewards()
		return

	# Ultimate hanya tersedia sebagai pilihan, tidak otomatis menyerang.
	if correct_streak >= ULT_STREAK:
		ult_ready = true

	_refresh_hud()
	_show_actions()
func _on_wrong(timeout: bool) -> void:
	correct_streak = 0
	quiz_combo = 0
	ult_ready = false
	wrong_streak += 1
	p_def = true
	var gain := int(GAIN_FAIL * _rec("player"))
	p_mp = mini(MAX_MP, p_mp + gain)
	qpanel.visible = false
	_float_text(_head_pos("player"), "+%d MP" % gain, Color(0.5, 0.8, 1.0))
	var why := "Waktu habis!" if timeout else "Jawaban salah!"
	var msg := "%s Kesempatan menyerang hilang - otomatis bertahan (+%d MP)." % [why, gain]
	if wrong_streak > ULT_STREAK:
		enemy_ult_ready = true
		wrong_streak = 0
		msg += "\nSalah lebih dari 3 kali! Enemys bersiap melancarkan ULTIMATE!"
	_log(msg)
	_refresh_hud()
	await get_tree().create_timer(1.3).timeout
	await _enemy_turn()


func _on_action(kind: String) -> void:
	if phase != Phase.ACTION:
		return
	phase = Phase.BUSY
	qpanel.visible = false

	match kind:
		"attack":
			await _do_attack("player", "Serangan Biasa", randi_range(700, 1000), "attack", 0, 0)
		"pounce":
			await _do_attack("player", "TERKAM", randi_range(1600, 2100), "attack", COST_POUNCE, 0)
		"defend":
			await _play_trainer_skill("buff")
			p_def = true
			var gain := int(GAIN_DEFEND * _rec("player"))
			p_mp = mini(MAX_MP, p_mp + gain)
			_float_text(_head_pos("player"), "+%d MP" % gain, Color(0.5, 0.8, 1.0))
			_log("%s bertahan: +%d MP, damage berikutnya dikurangi 50%%." % [player_name, gain])
			_refresh_hud()
			await get_tree().create_timer(1.2).timeout
		"heal":
			await _play_trainer_skill("heal")
			p_mp -= COST_HEAL
			var amount := int(HEAL_AMOUNT * _rec("player"))
			p_hp = mini(p_hp_max, p_hp + amount)
			_float_text(_head_pos("player"), "+%d HP" % amount, Color(0.5, 1.0, 0.5))
			_log("%s memulihkan %d HP (-%d MP)." % [player_name, amount, COST_HEAL])
			_refresh_hud()
			await get_tree().create_timer(1.2).timeout

		"ultimate":
			if not ult_ready or p_mp < COST_ULT:
				phase = Phase.ACTION
				_show_actions()
				return

			ult_ready = false
			correct_streak = 0
			_log("ULTIMATE! %s melepaskan serangan pamungkas!" % player_name)
			await _do_attack("player", "ULTIMATE", randi_range(3000, 3600), "special", COST_ULT, ULT_HEAL)
	if _someone_dead():
		return
	await _enemy_turn()


func _enemy_turn() -> void:
	if phase == Phase.OVER:
		return
	phase = Phase.BUSY
	qpanel.visible = false
	e_def = false
	await get_tree().create_timer(0.6).timeout
	e_mp = mini(MAX_MP, e_mp + int(6 * _rec("enemy")))
	_refresh_hud()

	var choice := "attack"
	if enemy_ult_ready:
		choice = "ultimate"
	else:
		var r := randf()
		if e_hp < int(e_hp_max * 0.35) and e_mp >= COST_HEAL and r < 0.5:
			choice = "heal"
		elif e_mp >= COST_POUNCE and r < 0.4:
			choice = "pounce"
		elif r > 0.88:
			choice = "defend"

	match choice:
		"ultimate":
			enemy_ult_ready = false
			_log("ULTIMATE! Enemys menyerang dengan kekuatan penuh!")
			await _do_attack("enemy", "ULTIMATE", randi_range(3000, 3600), "special", COST_ULT, ULT_HEAL)
		"pounce":
			await _do_attack("enemy", "Terkam", randi_range(1500, 2000), "attack", COST_POUNCE, 0)
		"heal":
			e_mp -= COST_HEAL
			var amount := int(HEAL_AMOUNT * _rec("enemy"))
			e_hp = mini(e_hp_max, e_hp + amount)
			_float_text(_head_pos("enemy"), "+%d HP" % amount, Color(0.5, 1.0, 0.5))
			_log("Enemys memulihkan %d HP." % amount)
			_refresh_hud()
			await get_tree().create_timer(1.2).timeout
		"defend":
			e_def = true
			var gain := int(GAIN_DEFEND * _rec("enemy"))
			e_mp = mini(MAX_MP, e_mp + gain)
			_float_text(_head_pos("enemy"), "+%d MP" % gain, Color(0.5, 0.8, 1.0))
			_log("Enemys bertahan dan memulihkan MP.")
			_refresh_hud()
			await get_tree().create_timer(1.2).timeout
		_:
			await _do_attack("enemy", "Serangan", randi_range(600, 900), "attack", 0, 0)

	if _someone_dead():
		return
	_begin_player_turn()


# ======================================================================
# SERANGAN
# ======================================================================

func _do_attack(side: String, title: String, base: int, anim: String, cost: int, self_heal: int) -> void:
	var target_side := "enemy" if side == "player" else "player"
	var dir := 1.0 if side == "player" else -1.0
	var difficulty_mult := _enemy_damage_multiplier() if side == "enemy" else 1.0
	var reward_mult := 1.0

	if side == "player" and player_reward_buff > 0:
		reward_mult = COMBO_BUFF_MULT
	elif side == "enemy" and enemy_reward_debuff > 0:
		reward_mult = COMBO_DEBUFF_MULT

	var dmg := int(base * _atk(side) * difficulty_mult * reward_mult)
	var guarded := false

	if side == "player":
		p_mp = maxi(p_mp - cost, 0)
		guarded = e_def
		e_def = false
	else:
		e_mp = maxi(e_mp - cost, 0)
		guarded = p_def
		p_def = false

	if guarded:
		dmg = int(dmg * 0.5)

	var who := player_name if side == "player" else "Enemy"
	_log("%s memakai %s!" % [who, title])
	_refresh_hud()

	# MC menyerang musuh
	if side == "player":
		if not is_instance_valid(player_f) or not is_instance_valid(enemy_f):
			push_error("Objek fighter tidak tersedia saat serangan pemain.")
			return
		var player_move := "attack_1"
		if anim == "special":
			player_move = "attack_3"
		elif title.to_lower().contains("terkam"):
			player_move = "attack_2"
		await _trainer_attack(dir, player_move)
		e_hp = maxi(e_hp - dmg, 0)
		enemy_f.hurt()

	# Mutant musuh menyerang MC
	else:
		if not is_instance_valid(player_f) or not is_instance_valid(enemy_f):
			push_error("Objek fighter tidak tersedia saat serangan musuh.")
			return
		await enemy_f.attack(anim, dir)
		p_hp = maxi(p_hp - dmg, 0)
		await _trainer_hurt()

	var txt := "-%d" % dmg
	if guarded:
		txt += " (tahan)"

	_float_text(_head_pos(target_side), txt, Color(1.0, 0.35, 0.3))

	if self_heal > 0:
		var amount := int(self_heal * _rec(side))

		if side == "player":
			p_hp = mini(p_hp_max, p_hp + amount)
		else:
			e_hp = mini(e_hp_max, e_hp + amount)

		_float_text(_head_pos(side) + Vector2(0, 40), "+%d HP" % amount, Color(0.5, 1.0, 0.5))

	if side == "player" and player_reward_buff > 0:
		player_reward_buff -= 1
	elif side == "enemy" and enemy_reward_debuff > 0:
		enemy_reward_debuff -= 1

	_refresh_hud()
	await get_tree().create_timer(0.3).timeout


func _someone_dead() -> bool:
	if p_hp <= 0 or e_hp <= 0:
		_end_battle(e_hp <= 0)
		return true
	return false
# ======================================================================
# AKHIR GAME
# ======================================================================

func _end_battle(player_won: bool) -> void:
	if phase == Phase.OVER:
		return
	phase = Phase.OVER
	qpanel.visible = false
	_refresh_hud()

	if player_won:
		_log("Enemys tumbang!")
		await enemy_f.die()
	else:
		_log("%s tumbang!" % player_name)
		if player_f != null:
			await player_f.die()

	await get_tree().create_timer(0.8).timeout
	_show_result(player_won)


func _show_result(player_won: bool) -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.6)
	overlay.z_index = 100
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var t := Label.new()
	t.text = "KAMU MENANG!" if player_won else "KAMU KALAH..."
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 46)
	t.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6) if player_won else Color(1.0, 0.45, 0.4))
	t.add_theme_color_override("font_outline_color", Color.BLACK)
	t.add_theme_constant_override("outline_size", 8)
	vb.add_child(t)

	var info := Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if player_won:
		info.text = "%s mengalahkan Enemys di %s!\nLevel: %d (%s)\nSisa HP: %d / %d" % [
			player_name, MAPS[map_idx]["name"], difficulty_idx + 1, _difficulty_name(), p_hp, p_hp_max
		]
	else:
		info.text = "Enemys menang di %s.\nLevel: %d (%s)\nSisa HP Enemys: %d / %d" % [
			MAPS[map_idx]["name"], difficulty_idx + 1, _difficulty_name(), e_hp, e_hp_max
		]
	vb.add_child(info)

	var again := _mk_button("MAIN LAGI (peta acak baru)", Vector2(0, 56))
	again.pressed.connect(func() -> void: rematch.emit())
	vb.add_child(again)
	var menu := _mk_button("MENU UTAMA", Vector2(0, 56))
	menu.pressed.connect(func() -> void: to_menu.emit())
	vb.add_child(menu)
