extends Node

## Şehir dışındayken yürümeye devam eden ve birbirleriyle iletişim kuran
## şehre mahsus NPC yaşam simülasyonu. Pedestrian durumlarını hafızada tutar,
## zamanı/GÜNÜ ilerletir, açlık/yorgunluğu, günlük rutinleri ve sosyal ilişkiyi
## (buluşma, gossiplik, arkadaşlık) günceller. Oyuncu tekrar şehre girdiğinde
## bu durumlar yeniden spawn edilen yayalara uygulanır.

signal states_taken(count: int)
signal city_day_advanced(day: int)

const HUNGER_DECAY := 0.12          # city_pedestrian.HUNGER_DECAY ile aynı
const FATIGUE_RATE := 0.05          # city_pedestrian.FATIGUE_RATE ile aynı
const SLEEP_RECOVERY_RATE := 0.16   # city_pedestrian.FATIGUE_SLEEP_RATE ile aynı
const STARVATION_DAMAGE := 1.5      # city_pedestrian._update_needs ile aynı
const NATURAL_HEAL_RATE := 0.6      # city_pedestrian._update_needs ile aynı
const CITY_DAY_LENGTH_SECONDS := 28800.0
const SOCIAL_INTERVAL_SECONDS := 30
const SOCIAL_MEET_CHANCE := 0.12
const PROFESSION_WAGES := {
	"Fırıncı": 5, "Baker": 5,
	"Öğretmen": 6, "Teacher": 6,
	"Doktor": 8, "Doctor": 8,
	"Postacı": 4, "Mail carrier": 4,
	"Öğrenci": 2, "Student": 2,
	"Bakkal": 5, "Grocer": 5,
	"Mühendis": 9, "Engineer": 9,
	"Emekli": 3, "Retiree": 3,
}
const GOSSIP_SHARE_CHANCE := 0.6    # Buluşmada gossi paylaşma ihtimali
const MAX_GOSSIP := 12              # city_pedestrian.MAX_SAVED_GOSSIP
const MAX_HISTORY := 8              # city_pedestrian.MAX_SAVED_HISTORY
const FRIEND_MEETINGS := 3          # city_pedestrian.FRIEND_MEETINGS
const FRIEND_AFFINITY := 15.0       # FRIEND_MEETINGS * 5 affinity artışı

var city_time: float = 0.3
var city_day_count: int = 1
var _in_city: bool = false
var _in_city_paused: bool = false
var pending_save_states: Array[Dictionary] = []
## city_pedestrian.get_save_state() biçimindeki pedestrian durumları.
var pedestrian_states: Array[Dictionary] = []
var _sec_timer: float = 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()

## Şehre girişte çağrılır: arka-plan simülasyonu durdurulur ve
## kaydedilmiş pedestrian durumları NPC'lere uygulanır.
func enter_city() -> void:
	_in_city = true
	# Kaydedilmiş pedestrian durumlarını geri yükle ve temizle
	var state_count := pedestrian_states.size()
	for s in pedestrian_states:
		if s is Dictionary:
			_apply_save_state_to_pedestrian(s)
	pedestrian_states = []
	# Arka-plan simülasyonunu durdur
	_in_city_paused = true
	if has_method("_set_city_paused"):
		_set_city_paused(true)
	# Signal that states were taken
	states_taken.emit(state_count)

## Şehirden çıkışta çağrılır: mevcut pedestrian durumlarını kiralır, zamanı
## kaydeder ve arka-plan simülasyonunu başlatır.
func exit_city(states: Array, time: float = 0.3, day: int = 1) -> void:
	_in_city = false
	var typed_states: Array[Dictionary] = []
	for s in states:
		if s is Dictionary:
			typed_states.append((s as Dictionary).duplicate(true))
	pedestrian_states = typed_states
	city_time = time
	city_day_count = day
	_sec_timer = 0.0

## Şehre dönüşte çağrılır: simüle edilmiş durumları döndürür ve şehre-moduna geçer.
func take_states() -> Array[Dictionary]:
	_in_city = true
	var out := pedestrian_states.duplicate(true)
	pedestrian_states = []
	return out

func has_states() -> bool:
	return not pedestrian_states.is_empty()

func get_city_time() -> float:
	return city_time

func get_city_day_count() -> int:
	return city_day_count

func _process(delta: float) -> void:
	if _in_city or pedestrian_states.is_empty():
		return
	_sec_timer += delta
	while _sec_timer >= 1.0:
		_sec_timer -= 1.0
		_advance_simulation_second()

func _advance_simulation_second() -> void:
	# 1 gerçek saniye = 1 oyun saniyesi (arka-plan yaşamı gerçek-zamanla ilerler).
	var day_fraction := 1.0 / CITY_DAY_LENGTH_SECONDS
	city_time += day_fraction
	var day_wrapped := false
	while city_time >= 1.0:
		city_time -= 1.0
		city_day_count += 1
		day_wrapped = true
	if day_wrapped:
		city_day_advanced.emit(city_day_count)

	var hour := city_time * 24.0
	var is_weekend := is_weekend_day(city_day_count)

	for i in pedestrian_states.size():
		var s := pedestrian_states[i]
		if not (s is Dictionary):
			continue
		_simulate_pedestrian(s, hour, is_weekend, i)

func _simulate_pedestrian(s: Dictionary, hour: float, is_weekend: bool, self_idx: int = -1) -> void:
	# --- İhtiyaçlar (city_pedestrian._update_needs ile eşdeğer, toysuz) ---
	var hunger := clampf(float(s.get("hunger", 100.0)) - HUNGER_DECAY, 0.0, 100.0)
	var fatigue := clampf(float(s.get("fatigue", 20.0)) + FATIGUE_RATE, 0.0, 100.0)
	var health := clampf(float(s.get("health", 100.0)), 0.0, 100.0)
	var money := maxi(int(s.get("money", 0)), 0)

	# --- Günlük rutin (city_pedestrian._update_daily_routine ile eşdeğer, soyut) ---
	var next_activity := ""
	if hour >= 22.0 or hour < 6.0:
		next_activity = "sleep"
	elif is_weekend and hour >= 9.0 and hour < 19.0:
		next_activity = "park"
	elif hour >= 6.0 and hour < 12.0:
		next_activity = "work"
	elif hour >= 12.0 and hour < 14.0:
		next_activity = "lunch"
	else:
		next_activity = "home"
	var sleeping := next_activity == "sleep"
	if sleeping:
		fatigue = maxf(fatigue - SLEEP_RECOVERY_RATE, 0.0)
	if hunger <= 0.0:
		health = maxf(health - STARVATION_DAMAGE, 0.0)
	elif hunger > 50.0 and health < 100.0:
		health = minf(health + NATURAL_HEAL_RATE, 100.0)
	var current_activity := str(s.get("daily_activity", ""))
	if next_activity != current_activity:
		s["daily_activity"] = next_activity
		if _rng.randf() < 0.3:
			_add_social_history(s, "%s %s." % [str(s.get("name", "Bilinmeyen")), _activity_text(next_activity)])

	# Errand ihtiyacı (soyut; pozisyon yok olduğu için hareket etmez, niyet kaydedilir)
	var errand := str(s.get("errand", s.get("_errand", "")))
	var food_count := 0
	var bag: Variant = s.get("bag", {})
	if bag is Dictionary:
		for food in bag.keys():
			food_count += maxi(int(bag[food]), 0)
	if hunger < 70.0 and food_count > 0:
		var preferred_food := ""
		for food in bag.keys():
			if int(bag[food]) > 0:
				preferred_food = str(food)
				break
		if not preferred_food.is_empty():
			bag[preferred_food] = int(bag[preferred_food]) - 1
			hunger = minf(hunger + _food_hunger_value(preferred_food), 100.0)
	match next_activity:
		"work":
			if errand.is_empty() or errand == "work" or current_activity != "work":
				errand = "work"
				s["destination"] = _work_label(str(s.get("profession", "")))
		"lunch":
			if errand.is_empty() or errand == "shop" or current_activity != "lunch":
				errand = "shop"
				s["destination"] = "Pazar"
		"home", "sleep":
			if errand.is_empty() or errand == "home" or current_activity != next_activity:
				errand = "home"
				s["destination"] = "Ev"
		"park":
			if errand.is_empty() or errand == "park" or current_activity != "park":
				errand = "park"
				s["destination"] = "Park"
	if errand.is_empty():
		if hunger < 45.0 and food_count == 0 and money >= 3:
			errand = "shop"
			s["destination"] = "Pazar"
		elif fatigue >= 55.0:
			errand = "home"
			s["destination"] = "Ev"
	s["errand"] = errand
	s.erase("_errand")
	s["errand_corner"] = int(s.get("errand_corner", s.get("dest_corner", 0)))

	# --- Para akışı (mesai) ---
	if next_activity == "work":
		var wage := int(PROFESSION_WAGES.get(str(s.get("profession", "")), 3))
		money += _rng.randi_range(wage, wage + 2)

	s["hunger"] = hunger
	s["fatigue"] = fatigue
	s["health"] = health
	s["money"] = money

	# --- Sosyal: kendi arası buluşma ve iletişim (gossi, arkadaşlık) ---
	var social_tick := int(city_time * CITY_DAY_LENGTH_SECONDS) % SOCIAL_INTERVAL_SECONDS == 0
	if social_tick and _rng.randf() < SOCIAL_MEET_CHANCE and pedestrian_states.size() >= 2:
		var other_idx := _rng.randi_range(0, pedestrian_states.size() - 1)
		if other_idx == self_idx:
			other_idx = (other_idx + 1) % pedestrian_states.size()
		var other := pedestrian_states[other_idx]
		if other is Dictionary and _can_socially_meet(s, other):
			_simulate_meeting(s, other)

## Ortak hafta sonu kuralı (şehir olayları ve arka-plan simülasyonu bunu kullanır).
## Gün 1 = Pazartesi: Pazartesi=0 ... Pazar=6.
static func is_weekend_day(day: int) -> bool:
	var weekday := posmod(day - 1, 7)
	return weekday >= 5

func _can_socially_meet(a: Dictionary, b: Dictionary) -> bool:
	var a_name := str(a.get("name", ""))
	var b_name := str(b.get("name", ""))
	if a_name.is_empty() or b_name.is_empty() or a_name == b_name:
		return false
	var affinity: Variant = a.get("affinity", {})
	if affinity is Dictionary and float(affinity.get(b_name, 0.0)) <= -50.0:
		return false
	var meetings: Variant = a.get("meetings", {})
	if meetings is Dictionary and int(meetings.get(b_name, 0)) >= FRIEND_MEETINGS * 4:
		return false
	return true

func _simulate_meeting(a: Dictionary, b: Dictionary) -> void:
	var a_name := str(a.get("name", "Bilinmeyen"))
	var b_name := str(b.get("name", "Bilinmeyen"))
	if a_name.is_empty() or b_name.is_empty() or a_name == b_name:
		return

	# Buluşma sayacı (iki tarafta eş zamanlı artırılır)
	var a_meetings := (a.get("meetings", {}) as Dictionary).duplicate()
	var b_meetings := (b.get("meetings", {}) as Dictionary).duplicate()
	var a_count := maxi(int(a_meetings.get(b_name, 0)) + 1, 1)
	var b_count := maxi(int(b_meetings.get(a_name, 0)) + 1, 1)
	a_meetings[b_name] = a_count
	b_meetings[a_name] = b_count
	a["meetings"] = a_meetings
	b["meetings"] = b_meetings

	# Artişlik artar
	var a_affinity := (a.get("affinity", {}) as Dictionary).duplicate()
	var b_affinity := (b.get("affinity", {}) as Dictionary).duplicate()
	var a_aff := clampf(float(a_affinity.get(b_name, 0.0)) + 5.0, -100.0, 100.0)
	var b_aff := clampf(float(b_affinity.get(a_name, 0.0)) + 5.0, -100.0, 100.0)
	a_affinity[b_name] = a_aff
	b_affinity[a_name] = b_aff
	a["affinity"] = a_affinity
	b["affinity"] = b_affinity

	# Arkadaşlık eşiğine ulaştığında iki tarafta da arkadaş olur
	if a_count >= FRIEND_MEETINGS:
		_add_friend(a, b_name)
		_add_friend(b, a_name)
	elif b_count >= FRIEND_MEETINGS:
		_add_friend(b, a_name)
		_add_friend(a, b_name)

	# Gossi paylaşımı (hedef/mevkut bilgisi)
	if _rng.randf() < GOSSIP_SHARE_CHANCE:
		_share_gossip(a, b)
	if _rng.randf() < GOSSIP_SHARE_CHANCE:
		_share_gossip(b, a)

	# Sosyal geçmişe not
	_add_social_history(a, "%s ile buluştu, %s hakkında konuştu." % [b_name, _activity_text(str(b.get("daily_activity", "")))])
	_add_social_history(b, "%s ile buluştu, %s hakkında konuştu." % [a_name, _activity_text(str(a.get("daily_activity", "")))])

func _add_friend(s: Dictionary, friend_name: String) -> void:
	var friends := (s.get("friends", []) as Array).duplicate()
	if not friends.has(friend_name):
		friends.append(friend_name)
	s["friends"] = friends

func _share_gossip(from_s: Dictionary, to_s: Dictionary) -> void:
	var subject := str(from_s.get("name", "Bilinmeyen"))
	var destination := str(from_s.get("destination", "şehir"))
	if subject.is_empty():
		return
	var gossip := {
		"id": "%s:%s:%d" % [subject, destination, _rng.randi()],
		"subject": subject,
		"destination": destination,
	}
	var gossip_notes := (to_s.get("gossip", []) as Array).duplicate()
	if not _knows_gossip(gossip_notes, str(gossip.get("id", ""))):
		gossip_notes.append(gossip)
		while gossip_notes.size() > MAX_GOSSIP:
			gossip_notes.pop_front()
	to_s["gossip"] = gossip_notes

func _knows_gossip(notes: Array, note_id: String) -> bool:
	for n in notes:
		if n is Dictionary and str(n.get("id", "")) == note_id:
			return true
	return false

func _add_social_history(s: Dictionary, line: String) -> void:
	var history := (s.get("social_history", []) as Array).duplicate()
	history.append(line)
	while history.size() > MAX_HISTORY:
		history.pop_front()
	s["social_history"] = history

func _activity_text(activity: String) -> String:
	var tr := {
		"work": "işte",
		"lunch": "öğle yemeğinde",
		"home": "evde",
		"park": "parkta",
		"sleep": "uyku",
	}
	if tr.has(activity):
		return str(tr[activity])
	return activity

func _work_label(profession: String) -> String:
	var workplace := {
		"Fırıncı": "İş · Pazar", "Baker": "Work · Market",
		"Bakkal": "İş · Pazar", "Grocer": "Work · Market",
		"Doktor": "İş · Hastane", "Doctor": "Work · Hospital",
		"Postacı": "İş · Postane", "Mail carrier": "Work · Post office",
		"Öğretmen": "İş · Okul", "Teacher": "Work · School",
		"Öğrenci": "İş · Okul", "Student": "Work · School",
		"Mühendis": "İş · Ofis", "Engineer": "Work · Office",
		"Emekli": "İş · Park", "Retiree": "Work · Park",
	}
	return str(workplace.get(profession, "İş · Park"))

func _food_hunger_value(food: String) -> float:
	return {
		"apple": 22.0,
		"milk": 28.0,
		"corn": 18.0,
		"potato": 24.0,
	}.get(food, 20.0)

## Apply a saved pedestrian state to the current NPC.
## This restores all pedestrian properties from the saved state dictionary.
## Called during enter_city() to restore states for newly spawned NPCs.
## The state is taken from pedestrian_states array via take_states().
func _apply_save_state_to_pedestrian(state: Dictionary) -> void:
	if not state.is_empty():
		# Store the state for application by city_npc.gd during spawn
		# The actual application happens in city_npc.gd::_spawn_pedestrians
		# when NPCs are created and i < saved_pedestrians.size()
		pending_save_states.append(state.duplicate(true))

## Pause the background city simulation when entering the city.
## This prevents state desynchronization between the city simulation
## and the background world simulation.
## Called by enter_city() to halt time progression while the city is active.
func _set_city_paused(paused: bool) -> void:
	_in_city_paused = paused
	if paused:
		# Stop the simulation timer
		_sec_timer = 0.0
	else:
		# Resume simulation (handled by _process when _in_city is false)
		_sec_timer = 0.0
