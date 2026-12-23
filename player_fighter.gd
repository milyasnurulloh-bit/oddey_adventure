extends Node2D
## Animasi karakter pemain Mutant Battle Adventure.
## Tugasnya hanya mengurus sprite/gerakan visual pemain; gameplay tetap di battle.gd.

const CHARACTER_DIR := "res://assets/player/Character/"
const SKILL_DIR := "res://assets/player/skills/"

const IDLE_FRAMES := 4
const ATTACK_FRAMES := 5
const RETURN_FRAMES := 4

const IDLE_FPS := 8.0
const ATTACK_FPS := 14.0
const RETURN_FPS := 12.0
const SKILL_FPS := 12.0

const SKILL_FILES := {
	"heal": ["heal_pose.png", "heal_effect.png", "idle_end.png"],
	"buff": ["guard_pose.png", "shield.png", "stance.png"],
	"debuff": ["attack_windup.png", "attack_slash.png", "attack_recover.png"]
}

var sprite: AnimatedSprite2D
var base_pos := Vector2.ZERO
var busy := false
var _scale_factor := 0.75


func setup(scale_f: float = 0.75) -> void:
	_scale_factor = scale_f
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = _build_frames()
	sprite.scale = Vector2.ONE * _scale_factor
	sprite.centered = true
	sprite.animation = "idle"
	add_child(sprite)
	play_idle()


func place(p: Vector2) -> void:
	position = p
	base_pos = p


func _build_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	_add_sequence(frames, "idle", "idle", IDLE_FRAMES, IDLE_FPS, true)
	_add_sequence(frames, "attack_1", "attack_1", ATTACK_FRAMES, ATTACK_FPS, false)
	_add_sequence(frames, "attack_2", "attack_2", ATTACK_FRAMES, ATTACK_FPS, false)
	_add_sequence(frames, "attack_3", "attack_3", ATTACK_FRAMES, ATTACK_FPS, false)
	_add_sequence(frames, "return_idle", "return_idle", RETURN_FRAMES, RETURN_FPS, false)

	for anim_name in SKILL_FILES:
		_add_named_sequence(frames, anim_name, SKILL_FILES[anim_name], SKILL_FPS)

	# Fallback ke idle.png lama di assets/player jika rangkaian Character belum lengkap.
	if not frames.has_animation("idle") or frames.get_frame_count("idle") == 0:
		var fallback_path := "res://assets/player/idle.png"
		if ResourceLoader.exists(fallback_path):
			frames.add_animation("idle")
			frames.set_animation_loop("idle", true)
			var fallback_texture := load(fallback_path) as Texture2D
			if fallback_texture != null:
				frames.add_frame("idle", fallback_texture)
	return frames


func _add_sequence(frames: SpriteFrames, anim_name: String, prefix: String, count: int, fps: float, looped: bool) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_loop(anim_name, looped)
	frames.set_animation_speed(anim_name, fps)
	for i in range(1, count + 1):
		var path := CHARACTER_DIR + "%s_%d.png" % [prefix, i]
		if ResourceLoader.exists(path):
			var texture := load(path) as Texture2D
			if texture != null:
				frames.add_frame(anim_name, texture)
	if frames.get_frame_count(anim_name) == 0:
		frames.remove_animation(anim_name)


func _add_named_sequence(frames: SpriteFrames, anim_name: String, file_names: Array, fps: float) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_loop(anim_name, false)
	frames.set_animation_speed(anim_name, fps)
	for file_name in file_names:
		var path := SKILL_DIR + str(file_name)
		if ResourceLoader.exists(path):
			var texture := load(path) as Texture2D
			if texture != null:
				frames.add_frame(anim_name, texture)
	if frames.get_frame_count(anim_name) == 0:
		frames.remove_animation(anim_name)


func play_idle() -> void:
	if sprite == null or not sprite.sprite_frames.has_animation("idle"):
		return
	sprite.speed_scale = 1.0
	sprite.play("idle")


func attack(dir: float, move_set: String = "attack_1") -> void:
	if sprite == null or busy:
		return
	busy = true

	var selected := move_set
	if not sprite.sprite_frames.has_animation(selected):
		selected = "attack_1"
	if not sprite.sprite_frames.has_animation(selected):
		selected = "idle"

	if selected == "idle":
		play_idle()
		busy = false
		return

	sprite.speed_scale = 1.0
	sprite.play(selected)

	# Gerakan maju dan mundur berjalan bersamaan dengan frame attack,
	# bukan menunggu tween selesai dahulu.
	var move := create_tween()
	move.set_trans(Tween.TRANS_QUAD)
	move.set_ease(Tween.EASE_OUT)
	move.tween_property(self, "position", base_pos + Vector2(dir * 145.0, -12.0), 0.16)
	move.set_trans(Tween.TRANS_QUAD)
	move.set_ease(Tween.EASE_IN_OUT)
	move.tween_property(self, "position", base_pos, 0.20)

	await sprite.animation_finished
	await move.finished
	await _play_return_idle()
	busy = false


func play_skill(skill_name: String) -> void:
	if sprite == null or busy:
		return
	busy = true
	if sprite.sprite_frames.has_animation(skill_name):
		sprite.speed_scale = 1.0
		sprite.play(skill_name)
		await sprite.animation_finished
	else:
		# Fallback visual ringan jika aset skill belum disalin.
		var old_color := sprite.modulate
		var tint := Color(0.45, 1.0, 0.65) if skill_name == "heal" else Color(0.45, 0.75, 1.0)
		var flash := create_tween()
		flash.tween_property(sprite, "modulate", tint, 0.12)
		flash.tween_property(sprite, "modulate", Color.WHITE, 0.25)
		await flash.finished
		sprite.modulate = old_color
	await _play_return_idle()
	busy = false


func hurt() -> void:
	if sprite == null:
		return
	var old_color := sprite.modulate
	sprite.modulate = Color(1.0, 0.35, 0.35)
	var shake := create_tween()
	shake.set_trans(Tween.TRANS_SINE)
	shake.tween_property(self, "position:x", base_pos.x - 10.0, 0.045)
	shake.tween_property(self, "position:x", base_pos.x + 10.0, 0.055)
	shake.tween_property(self, "position:x", base_pos.x - 5.0, 0.045)
	shake.tween_property(self, "position:x", base_pos.x, 0.055)
	shake.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.22)
	await shake.finished
	sprite.modulate = old_color if old_color != Color(1.0, 0.35, 0.35) else Color.WHITE


func die() -> void:
	if sprite == null:
		return
	busy = true
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.7)
	await fade.finished


func _play_return_idle() -> void:
	if sprite != null and sprite.sprite_frames.has_animation("return_idle"):
		sprite.speed_scale = 1.0
		sprite.play("return_idle")
		await sprite.animation_finished
	play_idle()
