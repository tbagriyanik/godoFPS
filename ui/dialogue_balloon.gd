extends DialogueManagerExampleBalloon
## Eklentinin örnek balonundan türetilmiş oyun balonu.
## Örnek balonun eklediği "bu bir örnek balondur" uyarısını kaldırır.
## Görsel düzen addon içindeki example_balloon.tscn'den kopyalanmıştır.

## Yazı yazma hızı (saniye/karakter). Varsayılan 0.02, burası 0.005 = 4x daha hızlı.
@export var typing_speed: float = 0.005

func _ready() -> void:
	super()
	dialogue_label.seconds_per_step = typing_speed
	for child in balloon.get_children():
		if child is Button and child.disabled:
			child.queue_free()

func _unhandled_input(event: InputEvent) -> void:
	# ESC ile diyalogu kapat
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		dialogue_line = null
		return
	super(event)
