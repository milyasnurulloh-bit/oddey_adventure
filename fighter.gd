extends Node2D
## Fighter untuk Mutant Battle Adventure.
## Memakai sprite karakter asli; efek defend/heal dibuat secara procedural.

const HUES := [0.0, 0.55, 0.32, 0.80]
const ANIMS := {"walk": 4, "attack": 4, "special": 4, "death": 4}
const FEET_OFFSET := 74.5

const SHADER_CODE := """
shader_type canvas_item;
uniform float hue_shift = 0.0;
vec3 rgb2hsv(vec3 c) {
    vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
    vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y);
    float e = 1.0e-10;
    return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    vec3 h = rgb2hsv(tex.rgb);
    h.x = fract(h.x + hue_shift);
    COLOR = vec4(hsv2rgb(h), tex.a) * COLOR;
}
"""

var sprite: AnimatedSprite2D
var base_pos := Vector2.ZERO
var busy := false
var _effect_nodes: Array[Node2D] = []

static func make_hue_material(h: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("hue_shift", h)
	return mat

func setup(mutant_index: int, face_right: bool, scale_f: float) -> void:
	sprite = AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	for anim in ANIMS:
		frames.add_animation(anim)
		frames.set_animation_loop(anim, anim == "walk")
		var fps := 8.0
		if anim == "attack":
			fps = 12.0
		elif anim == "special":
			fps = 10.0
		elif anim == "death":
			fps = 8.0
		frames.set_animation_speed(anim, fps)
		for i in range(1, int(ANIMS[anim]) + 1):
			var path := "res://assets/mutant/%s_%d.png" % [anim, i]
			frames.add_frame(anim, load(path))
	sprite.sprite_frames = frames
	sprite.scale = Vector2(scale_f, scale_f)
	sprite.flip_h = face_right
	sprite.position = Vector2(0, -FEET_OFFSET * scale_f)
	sprite.material = make_hue_material(HUES[clampi(mutant_index, 0, HUES.size() - 1)])
	add_child(sprite)
	play_idle()

func place(p: Vector2) -> void:
	position = p
	base_pos = p

func play_idle() -> void:
	if sprite == null:
		return
	sprite.speed_scale = 1.0
	sprite.play("walk")

func attack(anim: String, dir: float) -> void:
	if sprite == null or busy:
		return
	busy = true
	var move := create_tween()
	move.set_trans(Tween.TRANS_QUAD)
	move.set_ease(Tween.EASE_OUT)
	move.tween_property(self, "position:x", base_pos.x + dir * 135.0, 0.22)
	sprite.speed_scale = 1.0
	sprite.play("special" if anim == "special" else "attack")
	await sprite.animation_finished
	var back := create_tween()
	back.set_trans(Tween.TRANS_QUAD)
	back.set_ease(Tween.EASE_IN_OUT)
	back.tween_property(self, "position:x", base_pos.x, 0.22)
	await back.finished
	play_idle()
	busy = false

func hurt() -> void:
	if sprite == null:
		return
	sprite.modulate = Color(1.0, 0.35, 0.35)
	var color_tween := create_tween()
	color_tween.tween_property(sprite, "modulate", Color.WHITE, 0.35)
	var original_x := sprite.position.x
	var shake := create_tween()
	shake.set_trans(Tween.TRANS_SINE)
	shake.tween_property(sprite, "position:x", original_x + 14.0, 0.05)
	shake.tween_property(sprite, "position:x", original_x - 14.0, 0.07)
	shake.tween_property(sprite, "position:x", original_x + 8.0, 0.06)
	shake.tween_property(sprite, "position:x", original_x, 0.05)

## Kompatibel dengan pemanggilan flash() yang sudah ada di battle.gd.
## Biru = bertahan, hijau = pemulihan, warna lain = flash biasa.
func flash(c: Color) -> void:
	if sprite == null:
		return
	sprite.modulate = c
	var t := create_tween()
	t.set_trans(Tween.TRANS_CUBIC)
	t.set_ease(Tween.EASE_OUT)
	t.tween_property(sprite, "modulate", Color.WHITE, 0.45)
	if c.b > c.r and c.b > c.g:
		_show_ring(Color(0.35, 0.72, 1.0, 0.95), false)
	elif c.g > c.r and c.g > c.b * 0.65:
		_show_ring(Color(0.35, 1.0, 0.62, 0.95), true)

func defend() -> void:
	flash(Color(0.5, 0.7, 1.0))

func heal() -> void:
	flash(Color(0.5, 1.0, 0.5))

func _show_ring(ring_color: Color, healing: bool) -> void:
	var ring := Line2D.new()
	ring.width = 5.0 if healing else 6.0
	ring.default_color = ring_color
	ring.antialiased = true
	ring.z_index = 5
	var radius := 58.0 if healing else 64.0
	for i in range(49):
		var a := TAU * float(i) / 48.0
		ring.add_point(Vector2(cos(a), sin(a)) * radius)
	ring.position = Vector2(0, -105)
	ring.scale = Vector2(0.65, 0.65)
	ring.modulate.a = 0.0
	add_child(ring)
	_effect_nodes.append(ring)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "scale", Vector2(1.25, 1.25), 0.48)
	tw.tween_property(ring, "modulate:a", 1.0, 0.10)
	tw.tween_property(ring, "modulate:a", 0.0, 0.34).set_delay(0.12)

	if healing:
		_add_heal_sparkles(ring_color)
	tw.chain().tween_callback(func():
		if is_instance_valid(ring):
			ring.queue_free()
		_effect_nodes.erase(ring)
	)

func _add_heal_sparkles(c: Color) -> void:
	# Tiga tanda tambah kecil muncul mengelilingi karakter ketika HP pulih.
	for offset in [Vector2(-48, -142), Vector2(46, -128), Vector2(0, -178)]:
		var mark := Label.new()
		mark.text = "+"
		mark.position = offset
		mark.add_theme_font_size_override("font_size", 24)
		mark.add_theme_color_override("font_color", c)
		mark.add_theme_color_override("font_outline_color", Color(0.05, 0.2, 0.12, 0.8))
		mark.add_theme_constant_override("outline_size", 2)
		mark.z_index = 6
		add_child(mark)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(mark, "position:y", mark.position.y - 28.0, 0.55)
		tw.tween_property(mark, "modulate:a", 0.0, 0.55)
		tw.chain().tween_callback(mark.queue_free)
func die() -> void:
	if sprite == null:
		return
	busy = true
	sprite.speed_scale = 1.0
	sprite.play("death")
	await sprite.animation_finished
	busy = false
