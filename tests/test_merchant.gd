extends Node3D
## Tüccar yürüyüş animasyonu doğrulama testi (headless).
## Basış (stance) sırasında ayak dünya konumunda sabit kalmalı (kayma olmamalı).

const TestBody := preload("res://tests/test_merchant_body.gd")

var merchant: CharacterBody3D
var _last_feet: Array[Vector3] = []
var _max_stance_slip := 0.0
var _max_swing_slip := 0.0
var _straight_slip := 0.0
var _straight_frames := 0
var _frames := 0
var _step_count := 0
var _last_cycle := -1.0
var _last_rot := 0.0
var _seeded := false
var _worst_frame := -1
var _worst_rot := 0.0
var _worst_slip := 0.0
var _worst_foot_z := 0.0
var _worst_phase := 0.0

func _ready() -> void:
	merchant = TestBody.new()
	merchant.name = "Merchant"
	add_child(merchant)
	merchant.global_position = Vector3.ZERO
	merchant._world = self
	merchant._pick_target()
	merchant.measured.connect(_on_measured)
	_last_feet = [Vector3.ZERO, Vector3.ZERO]

func _on_measured(foot_world: Array, cycle: float) -> void:
	if _frames < 20:
		return
	if not _seeded:
		_seeded = true
		for i in foot_world.size():
			_last_feet[i] = foot_world[i]
		return
	var c: float = cycle
	for i in foot_world.size():
		var gp: Vector3 = foot_world[i]
		var slip := Vector2(gp.x - _last_feet[i].x, gp.z - _last_feet[i].z).length()
		var foot_phase: float = c + (0.0 if i == 0 else 0.5)
		foot_phase = foot_phase - floor(foot_phase)
		var in_stance := foot_phase < TestBody.STEP_STANCE_FRACTION
		if in_stance:
			if slip > _worst_slip:
				_worst_slip = slip
				_worst_frame = _frames
				_worst_rot = absf(wrapf(merchant.rotation.y - _last_rot, -PI, PI))
				_worst_foot_z = (merchant._feet[i] as Node3D).position.z
				_worst_phase = foot_phase
			_max_stance_slip = maxf(_max_stance_slip, slip)
			var rot_now := absf(wrapf(merchant.rotation.y - _last_rot, -PI, PI))
			if rot_now < 0.005:
				_straight_slip = maxf(_straight_slip, slip)
				_straight_frames += 1
		else:
			_max_swing_slip = maxf(_max_swing_slip, slip)
		_last_feet[i] = gp

func _physics_process(_delta: float) -> void:
	if merchant == null:
		return
	_frames += 1
	var cycle: float = merchant._walk_distance / TestBody.STEP_CYCLE_DISTANCE
	var c: float = cycle - floor(cycle)
	if _last_cycle >= 0.0 and c < _last_cycle:
		_step_count += 1
	_last_cycle = c
	_last_rot = merchant.rotation.y

	if _frames >= 180:
		var speed: float = merchant.velocity.length()
		var dist: float = merchant._walk_distance
		print("=== TÜCCAR YÜRÜYÜŞ TESTİ ===")
		print("kare: %d" % _frames)
		print("yürüme hızı: %.3f m/s" % speed)
		print("kat edilen mesafe: %.3f m" % dist)
		print("adım döngüsü sayısı: %d" % _step_count)
		print("beklenen döngü frekansı (hız/mesafe): %.2f" % (speed / TestBody.STEP_CYCLE_DISTANCE))
		print("basış sırasında max kayma: %.5f m" % _max_stance_slip)
		print("düz yürüyüş karelerinde max kayma: %.5f m (%d kare)" % [_straight_slip, _straight_frames])
		print("kaldırma sırasında max kayma: %.4f m" % _max_swing_slip)
		print("en kötü kare: %d (kayma %.4f, dönüş %.4f rad, ayak z %.3f, faz %.3f)" % [_worst_frame, _worst_slip, _worst_rot, _worst_foot_z, _worst_phase])
		print("ayak zeminden yüksekliği (sol): %.3f" % (merchant._feet[0] as Node3D).position.y)
		get_tree().quit()
