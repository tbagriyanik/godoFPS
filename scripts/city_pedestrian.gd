extends Node3D

const NpcModels := preload("res://scripts/npc_models.gd")
const GroupCache := preload("res://scripts/group_cache.gd")
const WalkerAvoidance := preload("res://scripts/city_walker_avoidance.gd")
const NpcAwareness := preload("res://scripts/npc_awareness.gd")
const NpcGOAP := preload("res://scripts/npc_goap.gd")

const AVOID_RADIUS := 2.2
const CHAT_RADIUS := 2.4
const VEHICLE_YIELD_DIST := 4.2
## Araç/ızgara yakınlığı nedeniyle iki yayanın birbirini kilitlememesi için
## yavaşlama eşikleri: bu süreden sonra yavaşlamak yerine yanal geçiş zorlanır.
const CLUSTER_SLOW_LIMIT := 1.8
const CHAT_START_CHANCE_SCALE := 0.8
const CHAT_MIN_COOLDOWN := 14.0
const CHAT_MAX_COOLDOWN := 24.0

const VEHICLE_CALM_DIST := 14.0
## Sohbet başlatma için araç yakınlık sınırı: kaldırımda geçen araçlar
## sohbeti engellemesin; çok yakın araç yine de başlatmayı keser.
## Araç yüzünden mevcut sohbetin kesilmesi ayrı bir mekanizmadır.
const CHAT_VEHICLE_DIST := 6.0
const FLEE_SPEED := 3.2
const CHAT_SPEAK_GAP := 3.6
## Bu kadar sohbetten sonra iki yaya dost olur ve etiketlerinde ♥ görünür.
const FRIEND_MEETINGS := 3
const CHAT_MIN_PAIRS := 5
const CHAT_MAX_PAIRS := 10
const MAX_SAVED_MEETINGS := 80
const MAX_SAVED_SOCIAL_LINES := 6
const MAX_SAVED_GOSSIP := 12
## Oyuncunun yapıp yaptıklarının kalıcı günlüğü ve NPC'nin diğer kişiler hakkında bildikleri.
const MAX_PLAYER_LOG := 16
const MAX_KNOWLEDGE := 20
const MAX_SAVED_HISTORY := 8

const GREETING_PAIRS_TR := [
	["Selam!", "Selam, nasılsın?"],
	["Günaydın komşu!", "Günaydın, hayırlı işler."],
	["Merhaba!", "Merhaba, iyi günler."],
]
const GREETING_PAIRS_EN := [
	["Hi!", "Hey, how are you?"],
	["Good morning, neighbor!", "Morning, good luck today."],
	["Hello!", "Hello, have a nice day."],
]
const PROFESSIONS_TR := ["Fırıncı", "Öğretmen", "Doktor", "Postacı", "Öğrenci", "Bakkal", "Mühendis", "Emekli"]
const PROFESSIONS_EN := ["Baker", "Teacher", "Doctor", "Mail carrier", "Student", "Grocer", "Engineer", "Retiree"]
const PLACES_TR := ["köşe başı", "ana cadde", "meydan", "sahil yolu", "çarşı"]
const PLACES_EN := ["the corner", "the main street", "the square", "the waterfront", "the market district"]

const FOLLOWUP_PAIRS_TR := [
	["Hava bugün ne güzel, değil mi?", "Gerçekten, güneş açtı."],
	["İşler nasıl gidiyor?", "Yoğun ama idare ediyoruz."],
	["Çocuklar iyi mi?", "Çok iyiler, teşekkürler."],
	["Mahalleye yeni bir kafe açılmış.", "Duydum, bakmaya gideceğim."],
	["Yarın pazara gidecek misin?", "Evet, sabah erken giderim."],
	["Geçen gün seni görmedim.", "Şehir dışındaydım, yeni döndüm."],
	["Bu sabah trafik çok yoğundu.", "Evet, yollar tıka basa doluydu."],
	["Akşam bir çay içelim mi?", "Olur, güzel olur."],
]
const FOLLOWUP_PAIRS_EN := [
	["Lovely weather today, isn't it?", "It really is, the sun is out."],
	["How's work going?", "Busy, but we're managing."],
	["How are the kids?", "Doing great, thanks."],
	["A new cafe opened in the neighborhood.", "I heard, I'll go check it out."],
	["Are you going to the market tomorrow?", "Yes, I'll go early in the morning."],
	["I didn't see you the other day.", "I was out of town, just got back."],
	["Traffic was heavy this morning.", "Yes, the roads were packed."],
	["Shall we have tea this evening?", "Sure, that sounds nice."],
]
const NAMES_TR_MALE := ["Ali", "Mehmet", "Emre", "Can", "Mert", "Kerem", "Arda", "Berk", "Efe", "Kaan", "Burak", "Deniz"]
const NAMES_TR_FEMALE := ["Ayşe", "Zeynep", "Elif", "Selin", "Ece", "Defne", "Derya", "İrem", "Ceren", "Aslı", "Melis", "Sude"]
const NAMES_EN_MALE := ["Alex", "Liam", "Noah", "Ethan", "Mason", "Lucas", "Henry", "Owen", "Jack", "Leo", "Ryan", "Daniel"]
const NAMES_EN_FEMALE := ["Emma", "Olivia", "Mia", "Ava", "Sofia", "Isla", "Grace", "Lily", "Chloe", "Ella", "Nora", "Ruby"]

var display_name := ""
var persistent_id := ""
var player_name := ""
var player_trust := 0.0
var player_helps: Array[String] = []
## {kind: "help" | "attack", text: String}; uzun vadeli oyuncu hafızası.
var player_log: Array[Dictionary] = []
## Konu kişi adı -> {destination, heard_from}; dedikodudan öğrenilen bilgiler.
var knowledge: Dictionary = {}
var is_player_friend := false
## city_npc.gd, modelin cinsiyetine göre atar; isim bu cinsiyete uygun seçilir.
var is_female := false
var profession := ""
var destination_name := ""
var health := 100.0
const MAX_HEALTH := 100.0
const CITY_NAME := "Birşehir"
var age := 0
var last_petted_animal := ""
var money := 0
var _dest_corner := 0
var _tag_label: Label3D = null
var _last_transcript := ""
## Karşılaşma sayısı ve dostlar (instance id -> isim); her iki yaya da kendi tarafında tutar.
var _meetings: Dictionary = {}
var _friends: Dictionary = {}
var _gossip_notes: Array[Dictionary] = []
var _social_history: Array[String] = []
var _chat_transcript: Array[String] = []
var _movement_history: Array[String] = []
var _route: Array[Vector3] = []
var _target_index := 0
var _base_speed := 1.2
var _speed := 1.2
var _cruise_speed := 1.2
var _wait_timer := 0.0
var _waiting := false
var _current_anim := ""
var _walk_anim := "Walking_A"
var _rng := RandomNumberGenerator.new()
var personality := "friendly"
## Dinamik beğeni/sevme: hayvan sevgisi sabit bir eğilimdir; kişi beğenisi ve ruh hali oyunla değişir.
var animal_fondness := 0.5
var _affinity: Dictionary = {}
var _mood := 0.0
var city_goal := "walk"
var _vehicle_wait_timer := 0.0
## Araç beklerken süre dolunca, kısa süre araçları yok sayıp yoluna devam eder.
var _vehicle_grace_timer := 0.0
## Son çakışmada engel oluşturan yayanın id'si; yanal kayma yönünü
## (sağ/sol) deterministik ve simetri kırar biçimde seçmek için kullanılır.
var _last_blocker_id := 0

# Sohbet durumu
var _chatting := false
var _chat_partner: Node3D = null
var _chat_timer := 0.0
var _chat_next := 0
var _chat_lines: Array[String] = []
var _ai_chat_request: HTTPRequest = null
var _ai_chat_pending := false
var _ai_chat_request_id := ""
var _ai_chat_partner: Node3D = null
var _chat_is_initiator := false
var _pending_gossip: Dictionary = {}
var _chat_cooldown := 0.0
var _pet_cooldown := 0.0
var _chat_check_t := 0.0
var _chat_label: Label3D = null
var _bubble_timer := 0.0
var _flee_timer := 0.0
var _flee_dir := Vector3.ZERO
## Oyuncu itmesi: konumu tek karede zıplatmak yerine hedefe yumuşakça yürür.
var _has_pending_push := false
var _push_target := Vector3.ZERO
## Oyuncunun attığı taş (ya da çok yakın tehdit) sonrası öfke: bu süre
## boyunca oyuncuyla konuşmaz, başında kırmızı "!" belirir.
const ANGER_TIME := 45.0
var _anger_timer := 0.0
var _anger_mark: Label3D = null
var _hazard_flee_cooldown := 0.0
var _vehicle_scan_t := 0.0
var _player_push_cooldown := 0.0
var taxi_service: RefCounted = null
var _in_taxi := false
const TAXI_CALL_CHANCE := 0.3
# Şehir olayları (CityEvents): meta bayrakları _on_city_event ile okunur.
var _event_speed_scale := 1.0
var _event_chat_scale := 1.0
var _evacuating := false
var _evac_hold := false
var _safe_point := Vector3.INF
var _has_umbrella := false
var _umbrella: Node3D = null
var _fair_point := Vector3.INF
# Yaya ekonomisi: market fiyatları (₺), açlık kazanımı (oyuncu FOOD_HUNGER ile aynı).
const FOOD_PRICES := {"apple": 3, "milk": 6, "corn": 4, "potato": 5}
const TRADE_GOODS := [
	{"id": "meat", "var": "meat_count", "tr": "Et", "en": "Meat", "price": 5},
	{"id": "cooked_meat", "var": "cooked_meat_count", "tr": "Pişmiş et", "en": "Cooked meat", "price": 8},
	{"id": "dried_meat", "var": "dried_meat_count", "tr": "Kurutulmuş et", "en": "Dried meat", "price": 8},
	{"id": "wood", "var": "wood_count", "tr": "Odun", "en": "Wood", "price": 6},
	{"id": "arrow", "var": "arrow_count", "tr": "Ok", "en": "Arrow", "price": 2},
	{"id": "bolt", "var": "bolt_count", "tr": "bolt", "en": "Bolt", "price": 3},
	{"id": "fruit", "var": "fruit_count", "tr": "Meyve", "en": "Fruit", "price": 4},
	{"id": "apple", "var": "apple_count", "tr": "Elma", "en": "Apple", "price": 3},
	{"id": "potato", "var": "potato_count", "tr": "Patates", "en": "Potato", "price": 5},
	{"id": "corn", "var": "corn_count", "tr": "Mısır", "en": "Corn", "price": 4},
	{"id": "milk", "var": "milk_count", "tr": "Süt", "en": "Milk", "price": 6},
	{"id": "meal", "var": "meal_count", "tr": "Yemek", "en": "Meal", "price": 8},
	{"id": "venom", "var": "venom_count", "tr": "Hayvan zehri", "en": "Animal venom", "price": 10},
]
const MAX_TRADE_STOCK := 20
const FOOD_HUNGER := {"apple": 15.0, "potato": 20.0, "corn": 20.0, "milk": 8.0}
const HUNGER_DECAY := 0.12 # saniyede
const HUNGER_EAT_LIMIT := 40.0
const SHOP_HUNGER_LIMIT := 45.0
const PARK_HEALTH_LIMIT := 12.0
const HELP_HEALTH_GAIN := 10.0
const SIT_RECOVER_HEALTH := 55.0
const SIT_MAX_TIME := 12.0
const SHOP_COOLDOWN := 120.0
const MIN_SHOP_MONEY := 3
## GOAP ihtiyaçları: yorgunluk oyuncunun açlığına benzer şekilde birikir;
## oturmak/uyumak düşürür. Eşik aşılınca planlayıcı yeni hedef seçer.
const FATIGUE_RATE := 0.05
const FATIGUE_TIRED := 55.0
const FATIGUE_REST_RATE := 9.0
const FATIGUE_SLEEP_RATE := 14.0
const GOAP_REPLAN_MIN := 14.0
const GOAP_REPLAN_VAR := 10.0
const GOAP_HURT_LIMIT := 35.0
const GOAP_PLAYER_NEAR := 14.0
const GOAP_SOCIAL_CHANCE := 0.4
const GOAP_SOCIAL_COOLDOWN := 120.0
const GOAP_GREET_COOLDOWN := 45.0
## Yardım isteyen yaya oyuncunun yanında bu kadar saniye bekler; bu sürede
## başında "?" işareti görünür, sonra normal rutinine döner.
const HELP_ASK_TIME := 30.0
## Duygu (mutlu/üzgün/kızgın/korkmuş) bu süre sonra normale döner;
## NPC'ler kalıcı olarak "takılı" duygu taşımaz.
const EMOTION_CALM_TIME := 60.0
## Meslek -> işyeri türü (şehir POI'ları "city_workplaces" grubunda).
const WORKPLACE_KIND := {
	"Fırıncı": "shop", "Baker": "shop",
	"Bakkal": "shop", "Grocer": "shop",
	"Doktor": "hospital", "Doctor": "hospital",
	"Postacı": "post", "Mail carrier": "post",
	"Öğretmen": "school", "Teacher": "school",
	"Öğrenci": "school", "Student": "school",
	"Mühendis": "office", "Engineer": "office",
	"Emekli": "park", "Retiree": "park",
}
const PLACE_NAME_BY_KIND := {
	"shop": ["Pazar", "Market"], "hospital": ["Hastane", "Hospital"],
	"post": ["Postane", "Post office"], "school": ["Okul", "School"],
	"office": ["Ofis", "Office"], "park": ["Park", "Park"],
	"fair": ["Panayır", "Fair"],
}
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
var hunger := 100.0
var bag: Dictionary = {"apple": 0, "milk": 0, "corn": 0, "potato": 0}
var trade_goods: Dictionary = {}
var _errand := "" # "" | "shop" | "park"
var _errand_corner := -1
var _shop_point := Vector3.ZERO
var _park_points: Array[Vector3] = []
var _rest_spots: Array[Node3D] = []
var _sitting := false
var _sit_timer := 0.0
var _need_check_t := 0.0
var _shop_cooldown := 0.0
var _distance_update_t := 0.0
var _accum_delta := 0.0
var _lod_level := 0
var _nearby_vehicles: Array = []
var _nearby_walkers: Array = []
var _local_scan_timer := 0.0
var _daily_activity := "" # "work" | "lunch" | "home" | "park" | "sleep"
var _day_index := 0
var _last_tod := -1.0
# GOAP karar katmanı: ihtiyaçlar (açlık/yorgunluk/sağlık), sosyal bağlar,
# meslek ve oyuncu güveni dünya durumuna çevrilip NpcGOAP.plan ile planlanır.
var _goap := NpcGOAP.new()
var _goap_plan: Array = []
var _goap_activity := ""
var _goap_replan_t := 0.0
var _goap_social_t := 0.0
var _last_goap_emotion := NpcGOAP.Emotion.NEUTRAL
var _emotion_calm_t := 0.0
var _greet_cooldown := 0.0
var _fatigue := 20.0
var _home_spot: Node3D = null
var _errand_point := Vector3.ZERO
var _sleeping := false
var _help_bubble_shown := false
## Yardım isteme bölümü: "help" errand'ı oyuncuya yürür (başında "!"),
## varınca _help_ask_timer süresince yanında bekler (başında "?").
var _help_asking := false
var _help_ask_timer := 0.0
var _help_mark: Label3D = null
# Park bankına gitme/oturma durumu: hedef bank boşsa işgal edilir.
var _seat_target: Node3D = null
var _seat_spot: Node3D = null
static var _used_city_names: Dictionary = {}

func configure_route(points: Array[Vector3], start_index: int, walking_speed: float, seed: int = 0, segment_t: float = 0.0) -> void:
	_route = points.duplicate()
	if _route.size() < 2:
		return
	_rng.seed = seed
	if persistent_id.is_empty():
		persistent_id = "ped_%d" % seed
	personality = ["friendly", "curious", "reserved", "hurried"][posmod(seed, 4)]
	# Ayrı RNG: yayanın mevcut rastgele dizisini bozmadan hayvan sevgisi eğilimi üretilir.
	var trait_rng := RandomNumberGenerator.new()
	trait_rng.seed = seed + 1013
	animal_fondness = trait_rng.randf()
	money = trait_rng.randi_range(10, 250)
	for food in bag.keys():
		bag[food] = trait_rng.randi_range(0, 2)
	hunger = trait_rng.randf_range(60.0, 100.0)
	_chat_cooldown = _rng.randf_range(3.0, 9.0)
	var names: Array
	if LanguageManager.lang == "en":
		names = NAMES_EN_FEMALE if is_female else NAMES_EN_MALE
	else:
		names = NAMES_TR_FEMALE if is_female else NAMES_TR_MALE
	display_name = _claim_unique_name(names, seed)
	personality = _personality_for_name(display_name, is_female, seed)
	var en := LanguageManager.lang == "en"
	var profs: Array = PROFESSIONS_EN if en else PROFESSIONS_TR
	profession = str(profs[_rng.randi_range(0, profs.size() - 1)])
	if profession == "Öğrenci" or profession == "Student":
		age = trait_rng.randi_range(18, 25)
	elif profession == "Emekli" or profession == "Retiree":
		age = trait_rng.randi_range(60, 78)
	else:
		age = trait_rng.randi_range(24, 58)
	_dest_corner = _rng.randi_range(0, _route.size() - 1)
	_pick_place_name()
	var start := posmod(start_index, _route.size())
	_target_index = posmod(start + 1, _route.size())
	global_position = _route[start].lerp(_route[_target_index], clampf(segment_t, 0.0, 0.95))
	_base_speed = maxf(walking_speed, 0.1)
	_walk_anim = ["Walking_A", "Walking_B", "Walking_C"][posmod(seed, 3)]
	var personality_speed := {"friendly": 0.95, "curious": 1.05, "reserved": 0.88, "hurried": 1.28}
	_base_speed *= float(personality_speed.get(personality, 1.0))
	_cruise_speed = _base_speed * _rng.randf_range(0.92, 1.08)
	_speed = _cruise_speed
	_record_movement("started", destination_name)
	_ensure_chat_label()
	_ensure_tag_label()
	_assign_home_spot()
	_goap_replan_t = _rng.randf_range(6.0, 20.0)
	var dialogue := get_node_or_null("/root/AINPCDialogue")
	if dialogue != null and dialogue.has_method("load_pedestrian_social_memory"):
		var saved_social: Variant = dialogue.call("load_pedestrian_social_memory", _social_memory_key())
		if saved_social is Dictionary and not saved_social.is_empty():
			apply_save_state(saved_social)

func _claim_unique_name(names: Array, seed: int) -> String:
	var start := posmod(abs(seed), names.size())
	for offset in names.size():
		var candidate := str(names[(start + offset) % names.size()])
		if not _used_city_names.has(candidate):
			_used_city_names[candidate] = true
			return candidate
	var suffix := 2
	var base := str(names[start])
	while _used_city_names.has("%s %d" % [base, suffix]):
		suffix += 1
	var unique_name := "%s %d" % [base, suffix]
	_used_city_names[unique_name] = true
	return unique_name

func _personality_for_name(person_name: String, female: bool, seed: int) -> String:
	var profiles := ["friendly", "curious", "reserved", "hurried"]
	var name_hash := person_name.hash() + (7919 if female else 0) + seed
	return str(profiles[posmod(name_hash, profiles.size())])

func _ensure_tag_label() -> void:
	_tag_label = Label3D.new()
	_tag_label.name = "PedestrianTag"
	_tag_label.position = Vector3(0.0, 2.4, 0.0)
	_tag_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag_label.font_size = 18
	_tag_label.pixel_size = 0.004
	_tag_label.modulate = Color(0.85, 0.92, 1.0)
	_tag_label.outline_size = 5
	_tag_label.outline_modulate = Color(0.08, 0.1, 0.14, 0.9)
	add_child(_tag_label)
	_update_tag()

func _update_tag() -> void:
	if _tag_label != null and is_instance_valid(_tag_label):
		var dest := destination_name
		if _errand == "help" or _help_asking:
			dest = _errand_label("help")
		var text := "%s · %s → %s" % [display_name, profession, dest]
		for friend_name in _friends.values():
			text += "\n♥ %s" % friend_name
		_tag_label.text = text

# Rutin hedefi şehirdeki gerçek bir kamusal alan adıyla eşleştir; rastgele yer
# isimleri, yayanın gerçekten gitmediği bir mekâna gittiğini söylemesine yol açar.
func _pick_place_name() -> void:
	var places: Array = PLACES_EN if LanguageManager.lang == "en" else PLACES_TR
	var place_index := posmod(_dest_corner, places.size())
	destination_name = str(places[place_index])
	_remember_gossip({
		"id": _current_gossip_id(),
		"subject": display_name,
		"destination": destination_name,
	})
	_update_tag()

func _current_gossip_id() -> String:
	return "%s:%s:%s:%s" % [display_name, profession, destination_name, get_instance_id()]

func _remember_gossip(note: Dictionary) -> void:
	var note_id := str(note.get("id", ""))
	if note_id.is_empty() or knows_gossip(note_id):
		return
	_gossip_notes.append(note.duplicate(true))
	if _gossip_notes.size() > 8:
		_gossip_notes.pop_front()
	_learn_about_subject(note)

## Başkasına dair bir not (kendi notumuz değilse) kişi bazlı bilgiye yazılır; eski kayıt yenisiyle değişir.
func _learn_about_subject(note: Dictionary) -> void:
	var subject := str(note.get("subject", "")).strip_edges()
	var destination := str(note.get("destination", "")).strip_edges()
	if subject.is_empty() or destination.is_empty() or subject == display_name:
		return
	knowledge.erase(subject)
	knowledge[subject] = {"destination": destination, "heard_from": str(note.get("heard_from", "rumor"))}
	while knowledge.size() > MAX_KNOWLEDGE:
		knowledge.erase(knowledge.keys()[0])

func _log_player_action(kind: String, text: String) -> void:
	var detail := text.strip_edges()
	if detail.is_empty():
		return
	player_log.append({"kind": kind, "text": detail})
	while player_log.size() > MAX_PLAYER_LOG:
		player_log.pop_front()

func knows_gossip(note_id: String) -> bool:
	for note in _gossip_notes:
		if str(note.get("id", "")) == note_id:
			return true
	return false

func receive_gossip(note: Dictionary) -> void:
	_remember_gossip(note)

func _gossip_exchange(partner: Node3D) -> Array:
	var shareable: Array[Dictionary] = []
	for note in _gossip_notes:
		var note_id := str(note.get("id", ""))
		if note_id.is_empty():
			continue
		if not partner.has_method("knows_gossip") or not bool(partner.call("knows_gossip", note_id)):
			shareable.append(note)
	if shareable.is_empty():
		return []
	var note: Dictionary = shareable[_rng.randi_range(0, shareable.size() - 1)]
	var subject := str(note.get("subject", ""))
	var destination := str(note.get("destination", ""))
	var lines: Array
	if LanguageManager.lang == "en":
		lines = ["Have you heard? %s is heading to the %s." % [subject, destination],
			"Really? I'll keep that in mind."]
	else:
		lines = ["Duydun mu? %s %s'e gidiyormuş." % [subject, destination],
			"Öyle mi? Aklımda olsun."]
	_pending_gossip = note.duplicate(true)
	return lines

func _arrive_at_destination() -> void:
	var errand := _errand
	_errand = ""
	_goap_plan.clear()
	_goap_replan_t = minf(_goap_replan_t, 3.0)
	if errand == "evacuate":
		# Güvenli noktada toplan: tahliye bitene dek bekler.
		_evac_hold = true
		_waiting = true
		_wait_timer = 3600.0
		_speed = 0.0
		_record_movement("arrived", destination_name)
		_update_tag()
		return
	if errand == "park" and _daily_activity != "park":
		_destination_after_arrival("park")
		_request_bench_seat()
		return
	if errand == "home":
		# Akşam rutini "sleep" ise eve varınca uyur; gündüz yorgunluğu dinlenerek atar.
		if _daily_activity == "sleep" and _flee_timer <= 0.0:
			_begin_sleeping()
			_destination_after_arrival("home")
			return
		if not _start_sitting(_home_spot, 3.5):
			# Ev önü işaretçisi bazen kaldırım köşesinden uzaktır; dinlenmek için kısa bekle.
			_waiting = true
			_wait_timer = _rng.randf_range(4.0, 7.0)
			_speed = 0.0
		_record_movement("arrived", destination_name)
		_destination_after_arrival("home")
		_finish_daily_arrival()
		return
	_record_movement("arrived", destination_name)
	match errand:
		"shop":
			_shop_trade()
		"visit":
			# Arkadaş ziyareti: yakınsa sohbet şansı artsın, bağı biraz güçlensin.
			var friend := _nearest_friend()
			if friend != null and global_position.distance_to(friend.global_position) < 25.0:
				_chat_cooldown = minf(_chat_cooldown, 3.0)
				_adjust_affinity(str(friend.get("display_name")), 3.0)
			_goap_social_t = GOAP_SOCIAL_COOLDOWN
		"work":
			# Mesai: işyerinde kısa süre durur, küçük yevmiye alır.
			_waiting = true
			_wait_timer = _rng.randf_range(6.0, 10.0)
			_speed = 0.0
			money += _rng.randi_range(_profession_wage(), _profession_wage() + 2)
			_goap_social_t = GOAP_SOCIAL_COOLDOWN
		"help":
			_arrive_help_request()
			var help_player := _player_node()
			if needs_help() and help_player != null \
					and global_position.distance_to(help_player.global_position) <= 10.0:
				# Oyuncunun yanında bekleyip işaretle yardım ister.
				_help_asking = true
				_help_ask_timer = HELP_ASK_TIME
				_waiting = true
				_wait_timer = HELP_ASK_TIME
				_speed = 0.0
		"greet":
			_arrive_greeting()
	_dest_corner = posmod(_dest_corner + _rng.randi_range(1, _route.size() - 1), _route.size())
	_pick_place_name()
	_record_movement("started", destination_name)
	if errand == "":
		_maybe_call_taxi()
	else:
		_destination_after_arrival(errand)
	if errand == "work":
		destination_name = _errand_label("work")
		_update_tag()
	_finish_daily_arrival()

func _destination_after_arrival(kind: String) -> void:
	if kind == "home" or kind == "park":
		destination_name = _errand_label(kind)
		_update_tag()

func _finish_daily_arrival() -> void:
	if _daily_activity == "park" and _errand.is_empty():
		_request_bench_seat()
	elif _daily_activity == "sleep" and _errand.is_empty() and not _sleeping:
		_begin_sleeping()

## Market ve park konumları (city_world sabitleri); yaya bu noktalara en yakın kaldırım köşesine gider.
func set_errand_points(shop_point: Vector3, park_points: Array, rest_spots: Array = [], fair_point: Vector3 = Vector3.INF, safe_point: Vector3 = Vector3.INF) -> void:
	_shop_point = shop_point
	_fair_point = fair_point
	_safe_point = safe_point
	_park_points.clear()
	for park in park_points:
		_park_points.append(park)
	_rest_spots.clear()
	for spot in rest_spots:
		if spot is Node3D:
			_rest_spots.append(spot)

func _can_rest_at(point: Vector3) -> bool:
	for park in _park_points:
		if point.distance_to(park) <= 4.2:
			return true
	for spot in _rest_spots:
		if is_instance_valid(spot) and point.distance_to(spot.global_position) <= 1.8:
			return true
	return false

func _nearest_corner(point: Vector3) -> int:
	var best := 0
	var best_d := INF
	for i in _route.size():
		var d := _route[i].distance_squared_to(point)
		if d < best_d:
			best_d = d
			best = i
	return best

func _nearest_park_point() -> Vector3:
	var best := _park_points[0] if not _park_points.is_empty() else _shop_point
	for park in _park_points:
		if park.distance_squared_to(global_position) < best.distance_squared_to(global_position):
			best = park
	return best

## Errand hedef noktası: market, park, ev (dinlenme/uyku), arkadaş, işyeri
## veya yardım istenecek oyuncu konumu. Yaya bu noktaya en yakın kaldırım
## köşesine gider.
func _errand_target_point(kind: String) -> Vector3:
	match kind:
		"shop":
			return _shop_point
		"park":
			return _nearest_park_point()
		"home", "sleep":
			return _home_position()
		"visit":
			var friend := _nearest_friend()
			return friend.global_position if friend != null else global_position
		"work":
			return _work_position()
		"fair":
			return _fair_point
		"evacuate":
			return _safe_point if _safe_point != Vector3.INF else _home_position()
		"help", "greet":
			var player := _player_node()
			return player.global_position if player != null else global_position
	return global_position

func _errand_label(kind: String) -> String:
	var en := LanguageManager.lang == "en"
	match kind:
		"shop":
			return "Market" if en else "Pazar"
		"park":
			return "Park"
		"home", "sleep":
			return "Home" if en else "Ev"
		"visit":
			var friend := _nearest_friend()
			return str(friend.get("display_name")) if friend != null else ("Friend" if en else "Arkadaş")
		"work":
			var names: Array = PLACE_NAME_BY_KIND.get(_workplace_kind(), ["Park", "Park"])
			return ("Work · %s" % str(names[1])) if en else ("İş · %s" % str(names[0]))
		"help":
			return "Help" if en else "Yardım"
		"greet":
			return "Hello" if en else "Selam"
		"fair":
			return "Festival" if en else "Panayır"
		"evacuate":
			return "Evacuation" if en else "Tahliye"
		"roam":
			var places: Array = PLACES_EN if en else PLACES_TR
			return str(places[posmod(_dest_corner, places.size())])
	return destination_name

func _start_errand(kind: String) -> void:
	if _evacuating or _route.size() < 2 or (kind == "fair" and _fair_point == Vector3.INF):
		return
	_help_asking = false
	_help_ask_timer = 0.0
	_errand = kind
	_errand_point = _errand_target_point(kind)
	_errand_corner = _nearest_corner(_errand_point)
	_dest_corner = _errand_corner
	destination_name = _errand_label(kind)
	_record_movement("started", destination_name)
	_remember_gossip({
		"id": _current_gossip_id(),
		"subject": display_name,
		"destination": destination_name,
	})
	_update_tag()

func start_daily_routine(activity: String) -> void:
	_daily_activity = activity
	match activity:
		"work":
			_start_errand("work")
		"lunch":
			_start_errand("shop")
		"home", "sleep":
			_start_errand("home")
		"park":
			_start_errand("park")

## Tahliyede güvenli noktaya (hastane toplanma alanı) doğru yola çıkar.
## _start_errand tahliye sırasında kapalı olduğu için alanlar doğrudan kurulur.
func _begin_evacuation() -> void:
	if _route.size() < 2:
		return
	_errand = "evacuate"
	_errand_point = _errand_target_point("evacuate")
	_errand_corner = _nearest_corner(_errand_point)
	_dest_corner = _errand_corner
	destination_name = _errand_label("evacuate")
	_record_movement("started", destination_name)
	_remember_gossip({
		"id": _current_gossip_id(),
		"subject": display_name,
		"destination": destination_name,
	})
	_update_tag()

## --- GOAP karar katmanı -------------------------------------------------
## Dünya durumu: ihtiyaçlar, sosyal bağlar, meslek ve oyuncu güveni
## NpcGOAP.plan tarafından okunabilecek boolean'lara çevrilir.

func _player_node() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D

func _nearest_friend() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for p in GroupCache.nodes_in_group(get_tree(), "city_pedestrians", 0.3):
		if p == self or not is_instance_valid(p):
			continue
		if not _friends.has(str(p.get("display_name"))):
			continue
		var d := global_position.distance_squared_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best

## Evin önündeki dinlenme noktası: ev işaretçileri parklara tercih edilir.
func _assign_home_spot() -> void:
	_home_spot = null
	var best_score := INF
	for spot in _rest_spots:
		if not is_instance_valid(spot):
			continue
		# Ev önü işaretçileri "Home" adı taşır; park noktaları ceza puanı alır.
		var score := global_position.distance_squared_to(spot.global_position)
		if not str(spot.name).contains("Home"):
			score += 900.0
		if score < best_score:
			best_score = score
			_home_spot = spot

func _home_position() -> Vector3:
	if _home_spot != null and is_instance_valid(_home_spot):
		return _home_spot.global_position
	return _nearest_park_point()

func _workplace_kind() -> String:
	return str(WORKPLACE_KIND.get(profession, "park"))

func _profession_wage() -> int:
	return int(PROFESSION_WAGES.get(profession, 3))

## Mesleğe uygun işyeri konumu: "city_workplaces" grubundaki POI'lar
## (dükkân, hastane, postane, okul, ofis, panayır); yoksa parka düşer.
func _work_position() -> Vector3:
	var kind := _workplace_kind()
	if kind == "shop" and _shop_point != Vector3.ZERO:
		return _shop_point
	if kind != "shop" and kind != "park":
		for node in GroupCache.nodes_in_group(get_tree(), "city_workplaces", 0.3):
			if is_instance_valid(node) and str(node.get_meta("work_kind", "")) == kind:
				return node.global_position
	if not _park_points.is_empty():
		return _nearest_park_point()
	return _shop_point if _shop_point != Vector3.ZERO else global_position

func _goap_world_state() -> Dictionary:
	var player := _player_node()
	var player_dist := INF
	if player != null:
		player_dist = global_position.distance_to(player.global_position)
	return {
		"danger": not NpcAwareness.nearest_threat(get_tree(), global_position).is_empty(),
		"hungry": hunger < SHOP_HUNGER_LIMIT,
		"has_food": _food_count() > 0,
		"tired": _fatigue >= FATIGUE_TIRED,
		"hurt": health < GOAP_HURT_LIMIT,
		"has_money": money >= MIN_SHOP_MONEY,
		"has_friend": not _friends.is_empty() and _nearest_friend() != null,
		"work_time": _daily_activity == "work",
		"player_near": player_dist <= GOAP_PLAYER_NEAR,
		"player_trusted": trusts_player(),
		"player_friend": is_player_friend,
		"player_hostile": distrusts_player(),
	}

## Eylemler: her biri önkoşul (preconditions) ve durum etkisi (effects) taşır.
## Planlayıcı bunları birleştirerek hedefe giden en ucuz eylem dizisini bulur.
func _goap_actions() -> Array:
	return [
		{"name": "flee", "cost": 0.2,
			"preconditions": {"danger": true}, "effects": {"safe": true}},
		{"name": "avoid_player", "cost": 0.8,
			"preconditions": {"player_hostile": true, "player_near": true}, "effects": {"avoided": true}},
		{"name": "call_for_help", "cost": 1.0,
			"preconditions": {"hurt": true, "player_near": true, "player_trusted": true}, "effects": {"helped": true}},
		{"name": "eat", "cost": 0.5,
			"preconditions": {"hungry": true, "has_food": true}, "effects": {"fed": true}},
		{"name": "buy_food", "cost": 3.0,
			"preconditions": {"hungry": true, "has_food": false, "has_money": true}, "effects": {"has_food": true}},
		{"name": "recover", "cost": 2.0,
			"preconditions": {"hurt": true}, "effects": {"healthy": true}},
		{"name": "rest", "cost": 1.5,
			"preconditions": {"tired": true}, "effects": {"rested": true}},
		{"name": "greet_player", "cost": 1.2,
			"preconditions": {"player_friend": true, "player_near": true}, "effects": {"greeted": true}},
		{"name": "go_work", "cost": 2.0,
			"preconditions": {"work_time": true}, "effects": {"worked": true}},
		{"name": "visit_friend", "cost": 3.0,
			"preconditions": {"has_friend": true}, "effects": {"social": true}},
	]

## Öncelik sırasına göre ilk karşılanmamış hedefi döndürür; hepsi tamamsa boş.
func _goap_choose_goal(state: Dictionary) -> Dictionary:
	if state["danger"]:
		return {"name": "safe", "desired": {"safe": true}}
	if state["player_hostile"] and state["player_near"]:
		return {"name": "keep_distance", "desired": {"avoided": true}}
	if state["hurt"] and state["player_near"] and state["player_trusted"]:
		return {"name": "get_help", "desired": {"helped": true}}
	if state["hurt"]:
		return {"name": "recover", "desired": {"healthy": true}}
	if state["hungry"]:
		if state["has_food"] or state["has_money"]:
			return {"name": "eat", "desired": {"fed": true}}
		return {}
	if state["tired"]:
		return {"name": "rest", "desired": {"rested": true}}
	if state["player_friend"] and state["player_near"] and _greet_cooldown <= 0.0:
		return {"name": "greet", "desired": {"greeted": true}}
	if state["work_time"]:
		if state["has_friend"] and _goap_social_t <= 0.0 and _rng.randf() < GOAP_SOCIAL_CHANCE:
			return {"name": "socialize", "desired": {"social": true}}
		return {"name": "work", "desired": {"worked": true}}
	if state["has_friend"] and _goap_social_t <= 0.0 and _rng.randf() < GOAP_SOCIAL_CHANCE:
		return {"name": "socialize", "desired": {"social": true}}
	return {}

func _goap_tick(delta: float) -> void:
	if not _sitting and _daily_activity != "sleep":
		_fatigue = minf(_fatigue + FATIGUE_RATE * delta, 100.0)
	_goap_social_t = maxf(_goap_social_t - delta, 0.0)
	_greet_cooldown = maxf(_greet_cooldown - delta, 0.0)
	# Duygu zamanla söner: olay tepkileri kalıcı davranışa dönüşmez.
	if _goap.emotion != _last_goap_emotion:
		_last_goap_emotion = _goap.emotion
		_emotion_calm_t = 0.0
		_roll_cruise_speed()
	elif _goap.emotion != NpcGOAP.Emotion.NEUTRAL:
		_emotion_calm_t += delta
		if _emotion_calm_t >= EMOTION_CALM_TIME:
			_goap.emotion = NpcGOAP.Emotion.NEUTRAL
			_roll_cruise_speed()
	_goap_replan_t -= delta
	if _goap_replan_t > 0.0:
		return
	_goap_replan_t = _rng.randf_range(GOAP_REPLAN_MIN, GOAP_REPLAN_MIN + GOAP_REPLAN_VAR)
	if _sitting or _sleeping or _in_taxi or _chatting or _evacuating or _help_asking \
			or _daily_activity == "sleep" or _flee_timer > 0.0:
		return
	_goap_replan()

## Hedef önceliği: küçük sayı daha acil. Yürüyülen errand'ı yalnızca daha
## acil bir hedef çıkarsa keser; böylece planlar sürekli birbirini ezmez.
func _goap_rank(goal_name: String) -> int:
	match goal_name:
		"safe", "keep_distance": return 0
		"get_help", "recover": return 1
		"eat": return 2
		"rest": return 3
		"greet": return 4
		"work": return 5
		"socialize": return 6
	return 9

func _errand_rank(errand: String) -> int:
	match errand:
		"help", "park": return 1
		"shop": return 2
		"home": return 3
		"greet": return 4
		"work": return 5
		"visit": return 6
		"fair": return 7
	return 9

func _goap_replan() -> void:
	var state := _goap_world_state()
	var goal := _goap_choose_goal(state)
	_goap_plan = []
	_goap_activity = ""
	if goal.is_empty():
		return
	# Devam eden errand daha acilse ya da eşitse yeni planı uygulama.
	if _errand != "" and _goap_rank(str(goal.get("name", ""))) >= _errand_rank(_errand):
		return
	_goap_plan = NpcGOAP.plan(goal, _goap_actions(), state)
	if _goap_plan.is_empty():
		return
	_execute_goap_action(str(_goap_plan[0].get("name", "")))

## Planın ilk eylemini gerçek davranışa çevirir; kalan adımlar sonraki
## yeniden planlamalarda güncel dünya durumuyla tekrar hesaplanır.
func _execute_goap_action(action_name: String) -> void:
	_goap_activity = action_name
	match action_name:
		"flee":
			pass # kaçış refleksi _process içindeki NpcAwareness taramasıyla zaten çalışır
		"avoid_player":
			apply_city_goal("reverse")
			_chat_cooldown = maxf(_chat_cooldown, 12.0)
		"call_for_help":
			_help_bubble_shown = false
			_start_errand("help")
		"eat":
			_eat_if_hungry(SHOP_HUNGER_LIMIT)
		"buy_food":
			_start_errand("shop")
		"recover":
			_start_errand("park")
		"rest":
			_start_errand("home")
		"greet_player":
			_greet_cooldown = GOAP_GREET_COOLDOWN
			_start_errand("greet")
		"go_work":
			_start_errand("work")
		"visit_friend":
			_start_errand("visit")

## Oyuncunun yanına gidip yardım isteyen kısa mesaj; bir kez gösterilir.
func _arrive_help_request() -> void:
	var player := _player_node()
	if player == null or _help_bubble_shown or not needs_help():
		return
	if global_position.distance_to(player.global_position) > 7.0:
		return
	var en := LanguageManager.lang == "en"
	var lines := [
		"Yardım edebilir misin? Çok yaralıyım!" if not en else "Can you help? I'm badly hurt!",
		"Açlıktan ölüyorum, yiyecek var mı?" if not en else "I'm starving, got any food?",
		"Lütfen, biraz yardım lazım." if not en else "Please, I could use some help.",
	]
	_show_bubble(lines[_rng.randi_range(0, lines.size() - 1)], 5.0)
	_help_bubble_shown = true

func _arrive_greeting() -> void:
	var en := LanguageManager.lang == "en"
	var lines := [
		"Selam! Nasılsın?" if not en else "Hey! How are you?",
		"İyisin umarım, görüşmek güzel!" if not en else "Hope you're well, good to see you!",
		"Merhaba! Uzun zamandır görüşemedik." if not en else "Hello! Long time no see.",
	]
	_show_bubble(lines[_rng.randi_range(0, lines.size() - 1)], 4.0)

## Gece uykusu: eve vardıktan sonra uyur; aktivite bitince uyanır.
func _begin_sleeping() -> void:
	_sleeping = true
	_waiting = true
	_speed = 0.0
	_current_anim = "Idle"
	NpcModels.sync(self, "Idle", 0.0)
	_update_tag()

func _update_sleep(delta: float) -> void:
	_fatigue = maxf(_fatigue - FATIGUE_SLEEP_RATE * delta, 0.0)
	if _sleeping:
		_current_anim = "Idle"
		NpcModels.sync(self, "Idle", 0.0)
		return
	# Uyku vaktinde eve varmaları gerekir; errand yarıda kaldıysa (ör. gece
	# açlıktan markete saptıysa) eve dönüşü yeniden planla.
	if _errand == "":
		_start_errand("home")

## Market: fazla eşyayı %60 fiyata sat, yanında 2'şer adet yiyecek olacak kadar al.
func _shop_trade() -> void:
	_shop_cooldown = SHOP_COOLDOWN
	for food in FOOD_PRICES.keys():
		var surplus := int(bag[food]) - 2
		if surplus > 0:
			bag[food] = 2
			money += surplus * maxi(1, int(FOOD_PRICES[food] * 0.6))
	for food in FOOD_PRICES.keys():
		var price: int = FOOD_PRICES[food]
		while int(bag[food]) < 2 and money >= price:
			money -= price
			bag[food] = int(bag[food]) + 1

func _bag_items() -> Array[String]:
	var items: Array[String] = []
	for food in bag.keys():
		if int(bag[food]) > 0:
			items.append("%s x%d" % [str(food), int(bag[food])])
	return items

func _food_count() -> int:
	var total := 0
	for food in bag.keys():
		total += int(bag[food])
	return total

func _has_surplus() -> bool:
	for food in bag.keys():
		if int(bag[food]) > 2:
			return true
	return false

func needs_help() -> bool:
	return health < GOAP_HURT_LIMIT

# Oyuncudan gelen yiyecek: çantaya girer, aç ise hemen yenir; can biraz toparlanır.
func receive_help(food: String) -> void:
	if not FOOD_HUNGER.has(food):
		return
	bag[food] = int(bag[food]) + 1
	health = minf(health + HELP_HEALTH_GAIN, MAX_HEALTH)
	_eat_if_hungry()
	# Yeterince toparlandıysa bekleyişi erken bitir; işaret söner.
	if _help_asking and not needs_help():
		_help_asking = false
		_help_ask_timer = 0.0
		_waiting = false
		_wait_timer = 0.0
		# _speed'e dokunma: yürüme bloğu ivmeyle hedef hıza yaklaştırır.

func _eat_if_hungry(limit: float = HUNGER_EAT_LIMIT) -> void:
	if hunger >= limit:
		return
	var best := ""
	for food in FOOD_HUNGER.keys():
		if int(bag[food]) > 0 and (best == "" or float(FOOD_HUNGER[food]) > float(FOOD_HUNGER[best])):
			best = food
	if best == "":
		return
	bag[best] = int(bag[best]) - 1
	hunger = minf(hunger + float(FOOD_HUNGER[best]), 100.0)

## Açlık azalır; aç kalınca can düşer, tokken can yavaş yavaş dolar. Gerekirse market/park görevi başlatır.
func _update_needs(delta: float) -> void:
	hunger = maxf(hunger - HUNGER_DECAY * delta, 0.0)
	if hunger <= 0.0:
		health = maxf(health - 1.5 * delta, 0.0)
	elif hunger > 50.0 and health < MAX_HEALTH:
		health = minf(health + 0.6 * delta, MAX_HEALTH)
	_shop_cooldown = maxf(_shop_cooldown - delta, 0.0)
	_need_check_t -= delta
	if _need_check_t > 0.0:
		return
	_need_check_t = 8.0
	_eat_if_hungry()
	if _errand != "" or _sitting or _in_taxi or _evacuating or _help_asking:
		return
	if _shop_cooldown <= 0.0 and ((hunger < SHOP_HUNGER_LIMIT and _food_count() == 0 and money >= MIN_SHOP_MONEY) or _has_surplus()):
		_start_errand("shop")
		return
	# Park yalnızca ciddi yaralanmada son çare; günlük hedef/işler öncelikli.
	if health < PARK_HEALTH_LIMIT and not _park_points.is_empty() and _rng.randf() < 0.18:
		_start_errand("park")

## Duygu.hız: mutsuz/sakin daha ağır, heyecanlı/kızgın/korkmuş daha hızlı.
func _emotion_speed_scale() -> float:
	match _goap.emotion:
		NpcGOAP.Emotion.HAPPY: return 1.06
		NpcGOAP.Emotion.SAD: return 0.9
		NpcGOAP.Emotion.ANGRY: return 1.12
		NpcGOAP.Emotion.SCARED: return 1.18
	return 1.0

## Duygu.sohbet: mutlu daha çok laflar, üzgün/kızgın daha az, korkmuş hiç girmez.
func _emotion_chat_scale() -> float:
	match _goap.emotion:
		NpcGOAP.Emotion.HAPPY: return 1.6
		NpcGOAP.Emotion.SAD: return 0.6
		NpcGOAP.Emotion.ANGRY: return 0.8
		NpcGOAP.Emotion.SCARED: return 0.3
	return 1.0

func _roll_cruise_speed() -> void:
	# Taban yürüme hızı: takılmadan akış için taban hızı biraz yükseltilmiş
	# aralıkla çevrilir; hastalık/yorgunluk/duygu çarpanları korunur.
	var sprint := 1.0
	if not _evacuating and _route.size() >= 2 \
			and global_position.distance_to(_route[_dest_corner]) > 30.0:
		# Çok uzak hedefe yaya yürüyerek/koşarak gider; ışınlanmaz.
		sprint = 2.0
	_cruise_speed = _base_speed * sprint * _event_speed_scale * _emotion_speed_scale() * _rng.randf_range(0.95, 1.18)

## CityEvents bir bayrak değiştirdiğinde çağrılır; tüm aktif bayrakları meta'dan
## yeniden hesaplar (birden çok olay aynı anda yaya üzerinde birleşebilir).
func _on_city_event(_meta_key: String = "", _active: bool = true) -> void:
	_has_umbrella = bool(get_meta("has_umbrella", false))
	if _has_umbrella:
		_ensure_umbrella()
		if _umbrella != null:
			_umbrella.visible = true
	elif _umbrella != null:
		_umbrella.visible = false
	var was_evacuating := _evacuating
	_evacuating = bool(get_meta("evacuating", false))
	_event_speed_scale = 1.0
	_event_chat_scale = 1.0
	if _evacuating:
		# Tahliye: koşar tempoda yürür, sohbet etmez, dinlenme görevine girmez.
		_event_speed_scale = 3.0
		_event_chat_scale = 0.0
		if _sitting:
			_stand_up()
		if _chatting:
			# Sohbeti iki tarafta da bitir; karşı taraf da yürümeye devam etsin.
			var partner := _chat_partner
			_end_chat()
			if partner != null and is_instance_valid(partner) and partner.has_method("interrupt_chat"):
				partner.call("interrupt_chat")
		_sleeping = false
		_waiting = false
		_wait_timer = 0.0
		_help_asking = false
		_help_ask_timer = 0.0
		_vehicle_wait_timer = 0.0
		_seat_target = null
		if not was_evacuating:
			_begin_evacuation()
	elif was_evacuating:
		# Tahliye bitti: güvenli noktadaki bekleyişi ve tahliye hedefini temizle.
		if _evac_hold:
			_evac_hold = false
			_waiting = false
			_wait_timer = 0.0
		if _errand == "evacuate":
			_errand = ""
			_errand_corner = -1
			_dest_corner = posmod(_dest_corner + _rng.randi_range(1, _route.size() - 1), _route.size())
			_pick_place_name()
			_goap_replan_t = minf(_goap_replan_t, 3.0)
	elif bool(get_meta("night_calm", false)):
		# Sakin gece: daha yavaş, daha az sohbet.
		_event_speed_scale = 0.55
		_event_chat_scale = 0.35
	if bool(get_meta("festival_mode", false)):
		_event_speed_scale *= 1.12
		_event_chat_scale *= 1.7
		if not _evacuating and not _sitting and _errand == "" and _fair_point != Vector3.INF and _rng.randf() < 0.65:
			_start_errand("fair")
	elif bool(get_meta("market_day", false)):
		_event_speed_scale *= 1.05
		_event_chat_scale *= 1.4
		if not _evacuating and not _sitting and _errand == "" and _shop_point != Vector3.ZERO and _rng.randf() < 0.5:
			_start_errand("shop")
	_roll_cruise_speed()
	# _speed'e dokunma: yürüme bloğu ivmeyle hedef hıza yaklaştırır.

## Yağmurda şemsiye: modelin üstünde basit bir tente + baston.
func _ensure_umbrella() -> void:
	if _umbrella != null and is_instance_valid(_umbrella):
		return
	_umbrella = Node3D.new()
	_umbrella.name = "Umbrella"
	var palette := [Color(0.72, 0.16, 0.16), Color(0.2, 0.35, 0.75), Color(0.85, 0.65, 0.15), Color(0.25, 0.55, 0.3)]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = palette[absi(persistent_id.hash()) % palette.size()]
	mat.roughness = 0.6
	var canopy := MeshInstance3D.new()
	var canopy_mesh := CylinderMesh.new()
	canopy_mesh.top_radius = 0.05
	canopy_mesh.bottom_radius = 0.55
	canopy_mesh.height = 0.26
	canopy_mesh.material = mat
	canopy.mesh = canopy_mesh
	canopy.position = Vector3(0.0, 2.5, 0.0)
	_umbrella.add_child(canopy)
	var stick := MeshInstance3D.new()
	var stick_mesh := CylinderMesh.new()
	stick_mesh.top_radius = 0.015
	stick_mesh.bottom_radius = 0.015
	stick_mesh.height = 1.15
	stick_mesh.material = mat
	stick.mesh = stick_mesh
	stick.position = Vector3(0.0, 1.9, 0.0)
	_umbrella.add_child(stick)
	_umbrella.visible = _has_umbrella
	add_child(_umbrella)

## Park errands'ı: önce boş bir bank oturağına yürümeyi dene; bank yoksa
## veya hepsi doluysa olduğu yerde kısa dinlenmeye düş.
func _request_bench_seat() -> void:
	var best: Node3D = null
	var best_d := 18.0
	for spot in _rest_spots:
		if not is_instance_valid(spot) or not spot.has_meta("bench"):
			continue
		var occupant: Variant = spot.get_meta("bench_occupant", null)
		if occupant != null and int(occupant) != get_instance_id():
			continue
		var d := global_position.distance_to(spot.global_position)
		if d < best_d:
			best_d = d
			best = spot
	if best != null:
		_seat_target = best
	else:
		_start_sitting()

## Bankın önüne varınca otur: pozisyon bankın önündeki işaretçide, bakış
## bankın "bench_yaw" yönünde (gölge/park merkezine dönük).
func _sit_on_bench(spot: Node3D) -> void:
	_seat_spot = spot
	spot.set_meta("bench_occupant", get_instance_id())
	# Konumu zıplatarak işaretçiye taşıma; yaya zaten yürüyerek oraya vardı.
	var yaw: Variant = spot.get_meta("bench_yaw", null)
	if yaw != null:
		rotation.y = float(yaw)
	_sitting = true
	_waiting = true
	_speed = 0.0
	_sit_timer = SIT_MAX_TIME * _rng.randf_range(0.8, 1.4)
	_update_tag()
	_record_movement("sat")

func _start_sitting(extra_spot: Node3D = null, extra_radius := 0.0) -> bool:
	var near_extra := extra_spot != null and is_instance_valid(extra_spot) \
		and global_position.distance_to(extra_spot.global_position) <= extra_radius
	if not _can_rest_at(global_position) and not near_extra:
		return false
	_sitting = true
	_waiting = true
	_speed = 0.0
	_sit_timer = SIT_MAX_TIME
	_update_tag()
	return true

func _stand_up() -> void:
	_sitting = false
	_waiting = false
	if _seat_spot != null and is_instance_valid(_seat_spot):
		if int(_seat_spot.get_meta("bench_occupant", 0)) == get_instance_id():
			_seat_spot.set_meta("bench_occupant", null)
	_seat_spot = null
	_seat_target = null
	_roll_cruise_speed()
	# _speed ani sıfırlanmasın; normal akışın yumuşak ivmelenmesi devralır.
	_update_tag()

func _locomotion_anim() -> String:
	# Çok yaralı yaya topallar.
	return "Walking_B" if health < PARK_HEALTH_LIMIT else _walk_anim

## Yaya taksiyle ışınlanmaz/belirmeden başka yerde bitmez; uzak hedefe koşar.
## (Taksi çağrısı kapatıldı; eski taksi API'si geriye dönük uyumluluk için duruyor.)
func _maybe_call_taxi() -> void:
	return

func start_taxi_ride() -> void:
	_in_taxi = true
	visible = false
	set_process(false)

func finish_taxi_ride(drop_pos: Vector3) -> void:
	_in_taxi = false
	global_position = drop_pos
	visible = true
	set_process(true)
	_target_index = posmod(_dest_corner + 1, _route.size())
	_arrive_at_destination()
	if _evacuating and _errand != "evacuate" and not _evac_hold:
		_begin_evacuation()

## Üstel yumuşatma: lerp(..., delta * k) yüksek delta'da (LOD) 1'i aşıp
## ters yönde savrulabiliyordu; bu form her hızda kare hızından bağımsız
## ve asla overshoot etmez.
static func _damp(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)

func _record_movement(action: String, place: String = "") -> void:
	var en := LanguageManager.lang == "en"
	var entry := ""
	match action:
		"started":
			entry = ("Set out on foot for %s." if en else "%s yönüne yürüyerek yola çıktın.") % place
		"arrived":
			entry = ("Reached %s." if en else "%s noktasına ulaştın.") % place
		"rerouted":
			entry = "Changed route because of traffic." if en else "Trafik nedeniyle güzergâhını değiştirdin."
		"fled_vehicle":
			entry = "Moved away from an approaching vehicle." if en else "Yaklaşan bir araçtan uzaklaştın."
		"fled_fire":
			entry = "Stepped away from a fire." if en else "Ateşten uzaklaştın."
		"fled_predator":
			entry = "Ran away from a wild predator." if en else "Vahşi bir yırtıcıdan kaçtın."
		"sat":
			entry = "Sat down on a park bench to rest." if en else "Dinlenmek için parktaki banklara oturdun."
	if entry.is_empty():
		return
	_movement_history.append(entry)
	while _movement_history.size() > 10:
		_movement_history.pop_front()

func movement_history_summary() -> String:
	if _movement_history.is_empty():
		return ""
	return " ".join(_movement_history)

# Sabit replikler yalnızca yapay zekâ sohbeti kapalıyken kullanılır.
func _build_chat_lines(partner: Node3D) -> Array:
	var en := LanguageManager.lang == "en"
	var kind := _rng.randi_range(0, 2)
	if kind == 0:
		var greetings: Array = GREETING_PAIRS_EN if en else GREETING_PAIRS_TR
		return greetings[_rng.randi_range(0, greetings.size() - 1)]
	var other_prof := _partner_text(partner, "profession")
	var other_place := _partner_text(partner, "destination_name")
	if kind == 1:
		if en:
			return ["I'm a %s, heading to the %s." % [profession, destination_name],
				"I'm a %s too, heading to the %s." % [other_prof, other_place]]
		return ["Ben bir %s, hedefim %s." % [profession, destination_name],
			"Ben de bir %s, hedefim %s." % [other_prof, other_place]]
	if en:
		return ["The city is busy today, isn't it?", "Yes, it's busy around the %s." % other_place]
	return ["Şehir bugün çok canlı, değil mi?", "Evet, %s civarı çok kalabalık." % other_place]

func _partner_text(partner: Node3D, key: String) -> String:
	var value: Variant = partner.get(key)
	return str(value) if value != null else ""

func _ensure_chat_label() -> void:
	if _chat_label != null and is_instance_valid(_chat_label):
		return
	_chat_label = Label3D.new()
	_chat_label.name = "PedestrianChatLabel"
	_chat_label.position = Vector3(0.0, 2.75, 0.0)
	_chat_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_chat_label.font = UITheme.chat_font()
	_chat_label.font_size = 26
	_chat_label.pixel_size = 0.0052
	_chat_label.modulate = Color(0.98, 0.99, 1.0)
	_chat_label.outline_size = 6
	_chat_label.outline_modulate = Color(0.08, 0.1, 0.14, 0.92)
	_chat_label.no_depth_test = false
	_chat_label.visible = false
	add_child(_chat_label)

func _ensure_anger_mark() -> void:
	if _anger_mark != null and is_instance_valid(_anger_mark):
		return
	_anger_mark = Label3D.new()
	_anger_mark.name = "PedestrianAngerMark"
	_anger_mark.position = Vector3(0.0, 3.45, 0.0)
	_anger_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_anger_mark.font_size = 72
	_anger_mark.pixel_size = 0.004
	_anger_mark.modulate = Color(1.0, 0.15, 0.1)
	_anger_mark.outline_size = 10
	_anger_mark.outline_modulate = Color(0.15, 0.0, 0.0, 0.9)
	_anger_mark.visible = false
	add_child(_anger_mark)

## Oyuncunun taşı isabeti ya da çok yakın düşmesi: yaya kızar, öfke süresi
## boyunca oyuncuyla konuşmaz ve güveni düşer ("düşman" eşiğinde GOAP
## oyuncudan uzak durma planı üretir). Tekrarlanan vuruşlar süreyi yeniler,
## güven cezasını yalnızca yeni öfke bölümünde uygular.
func anger_at_player() -> void:
	if _in_taxi:
		return
	var fresh := _anger_timer <= 0.0
	_anger_timer = ANGER_TIME
	_ensure_anger_mark()
	if _anger_mark != null:
		_anger_mark.visible = true
	if not fresh:
		return
	if _chatting:
		var partner := _chat_partner
		_end_chat()
		if partner != null and is_instance_valid(partner) and partner.has_method("interrupt_chat"):
			partner.call("interrupt_chat")
	_goap.set_emotion(NpcGOAP.Emotion.ANGRY)
	_emotion_calm_t = 0.0
	_roll_cruise_speed()
	adjust_player_trust(-25.0)
	var en := LanguageManager.lang == "en"
	_log_player_action("attack", "threw a stone at you" if en else "taş attı")
	_show_bubble("Don't throw stones!" if en else "Taş atma!", 3.0)

func is_npc_alerted() -> bool:
	return _anger_timer > 0.0

func _update_anger(delta: float) -> void:
	if _anger_timer <= 0.0:
		return
	_anger_timer = maxf(_anger_timer - delta, 0.0)
	if _anger_timer > 0.0:
		return
	if _anger_mark != null and is_instance_valid(_anger_mark):
		_anger_mark.visible = false
	if _goap.emotion == NpcGOAP.Emotion.ANGRY:
		_goap.set_emotion(NpcGOAP.Emotion.NEUTRAL)
		_roll_cruise_speed()

func _ensure_help_mark() -> void:
	if _help_mark != null and is_instance_valid(_help_mark):
		return
	_help_mark = Label3D.new()
	_help_mark.name = "PedestrianHelpMark"
	_help_mark.position = Vector3(0.0, 3.05, 0.0)
	_help_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_help_mark.font_size = 72
	_help_mark.pixel_size = 0.004
	_help_mark.modulate = Color(1.0, 0.55, 0.1)
	_help_mark.outline_size = 10
	_help_mark.outline_modulate = Color(0.1, 0.05, 0.0, 0.9)
	_help_mark.visible = false
	add_child(_help_mark)

## Baş üstü yardım işareti: oyuncuya yürürken "!", yanında beklerken "?".
## Can GOAP_HURT_LIMIT üstüne çıkınca (yardım alınınca ya da kendi iyileşince)
## bölüm erken kapanır.
func _update_help_mark(delta: float) -> void:
	_ensure_help_mark()
	if _help_mark == null or not is_instance_valid(_help_mark):
		return
	if _help_asking:
		_help_ask_timer -= delta
		if _help_ask_timer <= 0.0 or not needs_help():
			_help_asking = false
			_help_ask_timer = 0.0
			# Bekleyiş bizim başlattığımız süredir; başka bir bekleme
			# (_waiting) aynı anda yürüyemez.
			if _wait_timer > 0.0:
				_waiting = false
				_wait_timer = 0.0
	var asking := _errand == "help" or _help_asking
	if asking and not needs_help():
		asking = false
	if not asking:
		_help_mark.visible = false
		return
	_help_mark.text = "!" if _errand == "help" else "?"
	_help_mark.visible = true

func _show_bubble(text: String, duration: float = 2.6) -> void:
	if _chat_label == null or not is_instance_valid(_chat_label):
		return
	_chat_label.text = text
	_chat_label.visible = true
	_bubble_timer = duration

func is_chatting() -> bool:
	return _chatting

# Oyuncu E ile yayaya yaklaşınca AI sohbet paneli açılır; kişilik bu yayanın bilgilerinden kurulur.
func interact_hint() -> String:
	return "Sohbet et" if LanguageManager.lang == "tr" else "Talk"

func interact_with_player(player: Node) -> void:
	if is_npc_alerted():
		var en := LanguageManager.lang == "en"
		_show_bubble("Go away!" if en else "Uzak dur!", 2.5)
		return
	var persona := {
		"name": display_name,
		"personality": _persona_text(),
		"female": is_female,
		"memory_key": "city_pedestrian_%s" % name,
		"legacy_memory_key": "ped_%s_%s" % [display_name, profession],
	}
	var dialogue := get_node_or_null("/root/AINPCDialogue")
	if dialogue == null:
		push_error("AI NPC dialogue autoload is unavailable.")
		return
	var started := bool(dialogue.call("start", "ped_%s_%s" % [display_name, profession], player, self, "", persona))
	if not started:
		_show_offline_interaction(player)

func _show_offline_interaction(player: Node) -> void:
	var en := LanguageManager.lang == "en"
	var summary := "%s (%s) · %s" % [display_name, profession, destination_name]
	if not _social_history.is_empty():
		summary += "\n" + _social_history[_social_history.size() - 1]
	else:
		var fallback := "Going to %s right now." % destination_name if en else "Şu an %s yönüne gidiyorum." % destination_name
		summary += "\n" + fallback
	_show_bubble(summary, 6.0)
	if player != null and player.has_method("_show_toast"):
		player.call("_show_toast", summary)

func _persona_text() -> String:
	var phone_personality: Variant = get_meta("phone_contact_personality", {})
	if phone_personality is Dictionary:
		var localized_personality := str(phone_personality.get("en" if LanguageManager.lang == "en" else "tr", ""))
		if not localized_personality.is_empty():
			return localized_personality
	elif not str(phone_personality).is_empty():
		return str(phone_personality)
	var friend_names: Array = _friends.values()
	var best_friend := ""
	var best_friend_score := -INF
	for friend_key in _friends:
		var friend_score := float(_affinity.get(friend_key, 0.0))
		if friend_score > best_friend_score:
			best_friend_score = friend_score
			best_friend = str(friend_key)
	var en := LanguageManager.lang == "en"
	var personality_names := {
		"friendly": "friendly" if en else "samimi",
		"curious": "curious" if en else "meraklı",
		"reserved": "reserved" if en else "çekingen",
		"hurried": "hurried" if en else "aceleci",
	}
	var personality_label := str(personality_names.get(personality, personality))
	if en:
		var text := "You are %s, %d years old, a %s person living in %s. Your job is %s and you want to go to the %s." % [display_name, age, personality_label, CITY_NAME, profession, destination_name]
		if not friend_names.is_empty():
			text += " Your close friends: %s." % ", ".join(friend_names)
			if not best_friend.is_empty():
				text += " Your closest friend is %s." % best_friend
		if not last_petted_animal.is_empty():
			text += " The last animal friend you petted was a %s." % last_petted_animal
		if not player_name.is_empty():
			text += " You know the player's name is %s." % player_name
		if is_player_friend:
			text += " You consider the player a friend."
		elif distrusts_player():
			text += " You distrust the player."
		elif trusts_player():
			text += " You trust the player."
		if not player_helps.is_empty():
			text += " Past help from the player: %s." % ", ".join(player_helps)
		return text + " Speak naturally with varied replies, and do not repeat a stock line. You may talk about %s and yourself." % CITY_NAME + _traits_text()
	var text := "Sen %s adlı yerde yaşayan gerçek bir insansın. Adın %s, yaşın %d, kişiliğin %s, mesleğin %s ve %s'e gitmek istiyorsun." % [CITY_NAME, display_name, age, personality_label, profession, destination_name]
	if not friend_names.is_empty():
		text += " Yakın arkadaşların: %s." % ", ".join(friend_names)
		if not best_friend.is_empty():
			text += " En yakın arkadaşın %s." % best_friend
	if not last_petted_animal.is_empty():
		text += " Son sevdiğin hayvan arkadaşın bir %s idi." % last_petted_animal
	if not player_name.is_empty():
		text += " Oyuncunun adının %s olduğunu biliyorsun." % player_name
	if is_player_friend:
		text += " Oyuncuyu arkadaşın olarak görüyorsun."
	elif distrusts_player():
		text += " Oyuncuya güvenmiyorsun."
	elif trusts_player():
		text += " Oyuncuya güveniyorsun."
	if not player_helps.is_empty():
		text += " Oyuncunun geçmişteki yardımları: %s." % ", ".join(player_helps)
	return text + " Doğal ve birbirinden farklı cevaplar ver; hazır bir cümleyi tekrarlama. %s ve kendin hakkında konuşabilirsin." % CITY_NAME + _traits_text()

func can_chat() -> bool:
	if _in_taxi or _anger_timer > 0.0:
		return false
	return not _chatting and _chat_cooldown <= 0.0

func set_ai_thinking(active: bool) -> void:
	_ensure_chat_label()
	if _chat_label == null or not is_instance_valid(_chat_label):
		return
	if active:
		if not _chatting and _bubble_timer <= 0.0:
			_chat_label.text = "💭"
			_chat_label.visible = true
	elif _chat_label.text == "💭":
		_chat_label.visible = false
		_chat_label.text = ""

func apply_city_goal(action: String) -> void:
	if _route.size() < 2:
		return
	match action:
		"walk":
			city_goal = action
		"pause":
			if not _chatting and _can_rest_at(global_position):
				city_goal = action
				_start_sitting()
			else:
				city_goal = "walk"
		"reverse":
			city_goal = action
			var previous := posmod(_target_index - 1, _route.size())
			_route.reverse()
			_target_index = _route.size() - 1 - previous
			_dest_corner = _route.size() - 1 - _dest_corner

func start_chat_with(partner: Node3D, lines: Array, is_initiator: bool) -> void:
	_chatting = true
	_chat_partner = partner
	_chat_transcript.clear()
	_chat_is_initiator = is_initiator
	_chat_lines.clear()
	for l in lines:
		_chat_lines.append(str(l))
	_speed = 0.0
	_waiting = false
	# Satırlar sırayla dizilir: başlatan çift, karşı taraf tek indeksleri söyler.
	var partner_name := str(partner.get("display_name")) if partner.get("display_name") != null else "?"
	var first_name := display_name if is_initiator else partner_name
	var second_name := partner_name if is_initiator else display_name
	if _chat_lines.size() >= 2:
		_last_transcript = "%s: %s\n%s: %s" % [first_name, _chat_lines[0], second_name, _chat_lines[1]]
	if is_initiator:
		_chat_next = 0
		_chat_timer = 0.0
	else:
		_chat_next = 1
		_chat_timer = CHAT_SPEAK_GAP * 0.5

func _speak_chat_line() -> void:
	if _chat_next >= _chat_lines.size():
		_end_chat()
		return
	if not _chat_is_initiator and _chat_next == 3 and _chat_partner != null and is_instance_valid(_chat_partner):
		var shared_gossip: Variant = _chat_partner.get("_pending_gossip")
		if shared_gossip is Dictionary and not shared_gossip.is_empty():
			receive_gossip(shared_gossip)
			_chat_partner.set("_pending_gossip", {})
	_show_bubble("%s: %s" % [display_name, _chat_lines[_chat_next]], CHAT_SPEAK_GAP)
	var spoken_line := "%s: %s" % [display_name, _chat_lines[_chat_next]]
	_record_social_line(spoken_line)
	if _chat_partner != null and is_instance_valid(_chat_partner) \
			and _chat_partner.has_method("_record_social_line"):
		_chat_partner.call("_record_social_line", spoken_line)
	_chat_next += 2
	_chat_timer = CHAT_SPEAK_GAP

func _record_social_line(line: String) -> void:
	if _chat_transcript.is_empty() or _chat_transcript.back() != line:
		_chat_transcript.append(line)
		while _chat_transcript.size() > 6:
			_chat_transcript.pop_front()

# Partner araç yüzünden sohbeti bıraktığında çağrılır.
func interrupt_chat() -> void:
	if _chatting:
		_end_chat()

# Yaklaşık 1-2 dakikalık sohbet: ilk selamlaşma + takip konuşmaları.
func _build_chat_session(partner: Node3D) -> Array:
	_pending_gossip.clear()
	var pairs := _rng.randi_range(CHAT_MIN_PAIRS, CHAT_MAX_PAIRS)
	var followups: Array = FOLLOWUP_PAIRS_EN if LanguageManager.lang == "en" else FOLLOWUP_PAIRS_TR
	var lines: Array = []
	lines.append_array(_build_chat_lines(partner))
	if _rng.randf() < 0.75:
		var gossip: Array = _gossip_exchange(partner)
		if not gossip.is_empty():
			lines.append_array(gossip)
	for i in range(1, pairs):
		lines.append_array(followups[_rng.randi_range(0, followups.size() - 1)])
	return lines

func _build_ai_chat_prompt(partner: Node3D) -> String:
	var language := "Turkish" if LanguageManager.lang == "tr" else "English"
	var relationship := str(_affinity.get(_partner_text(partner, "display_name"), 0.0))
	var honesty_rule := "Shared city facts are verified. If a claim contradicts one, politely flag it and ask for clarification. Never knowingly lie." if LanguageManager.lang == "en" else "Ortak şehir bilgileri doğrulanmıştır. Çelişen iddiayı nazikçe belirt ve açıklama iste. Bilerek yalan söyleme."
	var own_state := dialogue_activity_context()
	var partner_state := ""
	if partner != null and partner.has_method("dialogue_activity_context"):
		partner_state = str(partner.call("dialogue_activity_context"))
	if own_state.is_empty():
		own_state = "unknown"
	if partner_state.is_empty():
		partner_state = "unknown"
	var angles_tr := [
		"hafif şakacı ve nüktedan bir ton kullanın",
		"mahallede gözünüze çarpan küçük bir ayrıntıdan yola çıkın",
		"biri diğerine içten bir merakla soru sorsun",
		"biri kısa bir anı ya da deneyim paylaşsın",
		"biri günün gidişatına dair küçük bir endişe veya umut dile getirsin",
		"biri karşısındakine beklenmedik ama doğal bir öneride bulunsun",
	]
	var angles_en := [
		"keep a lightly witty, playful tone",
		"start from a small detail you noticed around the neighborhood",
		"have one person ask the other a genuinely curious question",
		"let one person share a brief memory or observation",
		"let one person voice a small worry or hope about the day",
		"have one person offer an unexpected yet natural suggestion",
	]
	var angle_pool := angles_en if LanguageManager.lang == "en" else angles_tr
	var angle := str(angle_pool[_rng.randi_range(0, angle_pool.size() - 1)])
	var style_rule := (
		"Be creative and avoid generic repetitive greetings. Let at least one speaker briefly pause or think aloud naturally (e.g. 'Hmm...', 'Let me think...', 'Wait...'). Tone/angle: %s."
		if LanguageManager.lang == "en" else
		"Yaratıcı olun, tekdüze/klişe selamlaşmalardan kaçının. En az bir konuşmacı kısa bir an düşünüp öyle cevap versin (ör. 'Hmm...', 'Bir düşüneyim...', 'Dur bakayım...'). Sohbet tonu: %s."
	) % angle
	return ("Write 4 short alternating lines of natural everyday dialogue between two city pedestrians. Language: %s. " \
		+ "A: %s, %s, going to %s. B: %s, %s, going to %s. " \
		+ "Right now A is: %s. Right now B is: %s. Let the lines reflect what each person is actually doing. " \
		+ "Their familiarity/affinity score is %s on a scale from -100 (hostile) to 100 (close friends). " \
		+ "Use remembered details consistently; do not invent shared events. Memories: %s. %s %s Keep each line under 22 words, no labels or stage directions. An emoji may appear occasionally. Return exactly four lines.") % [
			language, display_name, profession, destination_name,
			_partner_text(partner, "display_name"), _partner_text(partner, "profession"),
			_partner_text(partner, "destination_name"), own_state, partner_state, relationship, dialogue_social_context(), honesty_rule, style_rule,
		]
func _request_ai_chat(partner: Node3D) -> void:
	if _ai_chat_pending or not GameSettings.ai_available():
		return
	# AIManager autoload'u; -s test modunda autoload yok, null güvenle fallback'e düşer.
	var manager := get_node_or_null("/root/AIManager")
	if manager == null or not manager.has_method("enqueue_request"):
		_chat_cooldown = 4.0
		return
	# Durum enqueue'dan ÖNCE kurulur: manager offline/kuyruk doluysa
	# request_finished'ı senkron emit eder ve handler hemen fallback sohbeti başlatır.
	_ai_chat_pending = true
	_ai_chat_request_id = "pedestrian:%s:%d" % [persistent_id, int(get_instance_id())]
	_ai_chat_partner = partner
	if not manager.request_finished.is_connected(_on_ai_chat_completed):
		manager.request_finished.connect(_on_ai_chat_completed)
	var prompt := _build_ai_chat_prompt(partner)
	var fallback := _build_chat_session(partner)
	var fallback_text := "\n".join(fallback) if not fallback.is_empty() else ""
	# Yaya-yaya sohbeti oyuncu mesafesine bağlı değildir; eşzamanlılık ve
	# kuyruk sınırı zaten AIManager'da uygulanır. Uzun diyaloglar kırpılmasın.
	# İki yayanın gerçek arası mesafe; 20 m LLM sınırı sahte 0 ile aşılmasın.
	var chat_distance := global_position.distance_to(partner.global_position) \
		if partner is Node3D else 0.0
	manager.enqueue_request(_ai_chat_request_id, prompt, chat_distance, fallback_text, "", 1400)

func _on_ai_chat_completed(request_id: String, ok: bool, response_text: String) -> void:
	if request_id != _ai_chat_request_id:
		return
	_ai_chat_pending = false
	_ai_chat_request_id = ""
	var partner := _ai_chat_partner
	_ai_chat_partner = null
	if partner == null or not is_instance_valid(partner) or not partner.has_method("start_chat_with"):
		_chat_cooldown = 4.0
		return
	var lines: Array[String] = []
	for raw_line in response_text.split("\n", false):
		var clean := raw_line.strip_edges().trim_prefix("- ").trim_prefix("A: ").trim_prefix("B: ")
		if not clean.is_empty():
			lines.append(clean)
	if lines.size() < 2:
		_chat_cooldown = 4.0
		return
	start_chat_with(partner, lines, true)
	partner.call("start_chat_with", self, lines, false)

func _end_chat() -> void:
	_chatting = false
	_chat_partner = null
	if not _chat_transcript.is_empty():
		_social_history.append(" ".join(_chat_transcript))
		while _social_history.size() > 8:
			_social_history.pop_front()
		_chat_transcript.clear()
		_persist_social_memory()
	# Son konuşma, isimleriyle birlikte kısa süre yanda kalır.
	if _last_transcript != "":
		_show_bubble(_last_transcript, 8.0)
	_chat_cooldown = _rng.randf_range(CHAT_MIN_COOLDOWN, CHAT_MAX_COOLDOWN)
	_roll_cruise_speed()
	# _speed sohbet boyunca 0 idi; ani tam hız yerine normal akışın
	# yumuşak ivmelenmesi devralır.

## Her karşılaşmada sayaç artar; eşiğe ulaşan iki yaya dost olur (iki taraf da aynı sayıyı tutar).
func _record_meeting(other: Node3D) -> void:
	var other_name := str(other.get("display_name"))
	if other_name.is_empty():
		return
	var count: int = int(_meetings.get(other_name, 0)) + 1
	_meetings[other_name] = count
	_adjust_affinity(other_name, 5.0)
	if count >= FRIEND_MEETINGS:
		_register_friend(other_name)
		# Arkadaşlık iki taraflıdır; sonraki karşılaşmada tekrar beklemeden
		# diğer NPC'nin sosyal hafızasına da yazılır.
		if other.has_method("register_friendship"):
			other.call("register_friendship", display_name)
	share_player_gossip_with(other)

func register_friendship(friend_name: String) -> void:
	_register_friend(friend_name)

func _register_friend(friend_name: String) -> void:
	if friend_name.is_empty() or _friends.has(friend_name):
		return
	_friends[friend_name] = friend_name
	_update_tag()
	_persist_social_memory()

func _adjust_affinity(other_name: String, amount: float) -> void:
	_affinity[other_name] = clampf(float(_affinity.get(other_name, 0.0)) + amount, -100.0, 100.0)
	_persist_social_memory()

func _persist_social_memory() -> void:
	if not is_inside_tree():
		return
	var dialogue := get_node_or_null("/root/AINPCDialogue")
	if dialogue != null and dialogue.has_method("save_pedestrian_social_memory"):
		dialogue.call("save_pedestrian_social_memory", _social_memory_key(), get_save_state())

func _social_memory_key() -> String:
	var contact_id := str(get_meta("phone_contact_id", ""))
	if not contact_id.is_empty():
		return contact_id
	if persistent_id.is_empty():
		persistent_id = "ped_%s" % name
	return persistent_id

func likes_person(other_name: String) -> bool:
	return float(_affinity.get(other_name, 0.0)) >= 30.0

func dislikes_person(other_name: String) -> bool:
	return float(_affinity.get(other_name, 0.0)) <= -30.0

func learn_player_name(new_name: String) -> void:
	var trimmed := new_name.strip_edges()
	if trimmed.is_empty() or trimmed == player_name:
		return
	player_name = trimmed
	_persist_social_memory()

func record_player_help(description: String, trust_gain: float = 15.0) -> void:
	var note := description.strip_edges()
	if not note.is_empty():
		player_helps.append(note)
		while player_helps.size() > 8:
			player_helps.pop_front()
		_log_player_action("help", note)
	adjust_player_trust(trust_gain)

func adjust_player_trust(amount: float) -> void:
	player_trust = clampf(player_trust + amount, -100.0, 100.0)
	if player_trust >= 50.0:
		is_player_friend = true
	elif player_trust <= -30.0:
		is_player_friend = false
	_persist_social_memory()

func trusts_player() -> bool:
	return player_trust >= 25.0

func distrusts_player() -> bool:
	return player_trust <= -25.0

func share_player_gossip_with(other: Node3D) -> void:
	if other == null or not is_instance_valid(other) or not other.has_method("receive_player_gossip"):
		return
	if player_name.is_empty() and player_helps.is_empty() and absf(player_trust) < 25.0:
		return
	other.call("receive_player_gossip", {
		"from": display_name,
		"player_name": player_name,
		"trust": player_trust,
		"is_friend": is_player_friend,
		"last_help": player_helps[player_helps.size() - 1] if not player_helps.is_empty() else "",
	})

func receive_player_gossip(note: Dictionary) -> void:
	var last_help_fact := str(note.get("last_help", "")).strip_edges()
	if not last_help_fact.is_empty():
		var dialogue := get_node_or_null("/root/AINPCDialogue")
		if dialogue != null and dialogue.has_method("record_city_fact"):
			var fact_id := "help:%s:%s" % [str(note.get("player_name", "player")), last_help_fact]
			dialogue.call("record_city_fact", fact_id, {"text": "%s helped: %s" % [str(note.get("player_name", "Player")), last_help_fact], "source": str(note.get("from", "neighbor")), "confidence": 1.0})
	var shared_name := str(note.get("player_name", "")).strip_edges()
	if player_name.is_empty() and not shared_name.is_empty():
		player_name = shared_name
	var shared_trust := float(note.get("trust", 0.0))
	if absf(shared_trust) >= 25.0:
		player_trust = clampf(player_trust + shared_trust * 0.25, -100.0, 100.0)
		if player_trust >= 50.0:
			is_player_friend = true
		elif player_trust <= -30.0:
			is_player_friend = false
	var last_help := str(note.get("last_help", "")).strip_edges()
	if not last_help.is_empty():
		var rumor := "%s: %s" % [str(note.get("from", "?")), last_help]
		if not player_helps.has(rumor):
			player_helps.append(rumor)
			while player_helps.size() > 8:
				player_helps.pop_front()
	_persist_social_memory()

## Yayanın kediyi/köpeği sevmesi: eğilimine göre ruh halini yükseltir ya da düşürür ve son sevilen hayvanı kaydeder.
func _on_petted_animal(pet: Node3D = null) -> void:
	var delta_mood := 0.3 if animal_fondness >= 0.5 else -0.1
	_mood = clampf(_mood + delta_mood, -1.0, 1.0)
	if pet != null and is_instance_valid(pet):
		var a_type := str(pet.get("animal_type"))
		var en := LanguageManager.lang == "en"
		if a_type == "cat":
			last_petted_animal = "cat" if en else "kedi"
		elif a_type == "dog":
			last_petted_animal = "dog" if en else "köpek"
		elif not a_type.is_empty():
			last_petted_animal = a_type

func _traits_text() -> String:
	var likes: Array = []
	var dislikes: Array = []
	for other_name in _affinity:
		var value := float(_affinity[other_name])
		if value >= 30.0:
			likes.append(str(other_name))
		elif value <= -30.0:
			dislikes.append(str(other_name))
	var en := LanguageManager.lang == "en"
	var text := ""
	if en:
		text += " You like these people: %s." % (", ".join(likes) if not likes.is_empty() else "none yet")
		text += " You don't like these people: %s." % (", ".join(dislikes) if not dislikes.is_empty() else "none")
		text += " You %s animals like cats and dogs." % ("love" if animal_fondness >= 0.5 else "are not fond of")
		text += " Your mood is %s." % ("good" if _mood > 0.2 else ("bad" if _mood < -0.2 else "neutral"))
	else:
		text += " Sevdiğin kişiler: %s." % (", ".join(likes) if not likes.is_empty() else "henüz yok")
		text += " Sevmediğin kişiler: %s." % (", ".join(dislikes) if not dislikes.is_empty() else "yok")
		text += " Kedi ve köpekleri %s." % ("çok seversin" if animal_fondness >= 0.5 else "pek sevmezsin")
		text += " Ruh halin %s." % ("iyi" if _mood > 0.2 else ("kötü" if _mood < -0.2 else "normal"))
	return text

func dialogue_status() -> Dictionary:
	var en := LanguageManager.lang == "en"
	var personality_names := {
		"friendly": "Friendly" if en else "Samimi",
		"curious": "Curious" if en else "Meraklı",
		"reserved": "Reserved" if en else "Çekingen",
		"hurried": "In a hurry" if en else "Aceleci",
	}
	var mood_name := ("Good" if en else "İyi") if _mood > 0.2 \
		else (("Low" if en else "Keyifsiz") if _mood < -0.2 else ("Neutral" if en else "Normal"))
	var connection_names: Array = _affinity.keys()
	connection_names.sort()
	var connections: Array[String] = []
	for other_name in connection_names:
		var score := int(round(float(_affinity[other_name])))
		var state := ("Friend" if en else "Dost") if score >= 30 \
			else (("Tense" if en else "Gergin") if score <= -30 else ("Acquaintance" if en else "Tanıdık"))
		connections.append("%s — %s (%+d)" % [str(other_name), state, score])
	var friends: Array = _friends.keys()
	friends.sort()
	var bag_items := _bag_items()
	for item_id in trade_goods:
		if int(trade_goods[item_id]) > 0:
			bag_items.append("%s x%d" % [_trade_item_name(str(item_id), en), int(trade_goods[item_id])])
	return {
		"persistent_id": persistent_id,
		"name": display_name,
		"player_name": player_name,
		"player_trust": player_trust,
		"player_helps": player_helps.duplicate(),
		"is_player_friend": is_player_friend,
		"daily_activity": _daily_activity,
		"day_index": _day_index,
		"age": age,
		"location": CITY_NAME,
		"destination": destination_name,
		"personality": str(personality_names.get(personality, personality)),
		"last_petted_animal": last_petted_animal if not last_petted_animal.is_empty() else ("None yet" if en else "Henüz yok"),
		"health": "%.0f / %.0f" % [health, MAX_HEALTH],
		"money": ("%d ₺" % money) if not en else ("$%d" % money),
		"hunger": "%.0f / 100" % hunger,
		"fatigue": "%.0f / 100" % _fatigue,
		"emotion": _goap.get_emotion_name(LanguageManager.lang),
		"goap_activity": _goap_activity if not _goap_activity.is_empty() else ("Sleep" if _sleeping else ""),
		"bag": ", ".join(bag_items) if not bag_items.is_empty() else ("Empty" if en else "Boş"),
		"mood": mood_name,
		"friends": ", ".join(friends) if not friends.is_empty() else ("None yet" if en else "Henüz yok"),
		"relationships": "\n".join(connections) if not connections.is_empty() else ("No relationships recorded yet." if en else "Henüz ilişki kaydı yok."),
		"conversations": "\n".join(_social_history) if not _social_history.is_empty() else ("No conversations yet." if en else "Henüz sohbet yok."),
	}

func _trade_item_definition(item_id: String) -> Dictionary:
	for item in TRADE_GOODS:
		if str(item["id"]) == item_id:
			return item
	return {}

func _trade_item_name(item_id: String, en: bool) -> String:
	var item := _trade_item_definition(item_id)
	if item.is_empty():
		return item_id
	return str(item.en if en else item.tr)

func _trade_price(item_id: String) -> int:
	return int(FOOD_PRICES.get(item_id, _trade_item_definition(item_id).get("price", 0)))

func _trade_stock(item_id: String) -> int:
	if bag.has(item_id):
		return int(bag[item_id])
	return int(trade_goods.get(item_id, 0))

func dialogue_trade_options(player: Node, action: String) -> Array:
	var en := LanguageManager.lang == "en"
	var options: Array = []
	if player == null or not is_instance_valid(player):
		return options
	for item in TRADE_GOODS:
		var item_id := str(item["id"])
		var price := _trade_price(item_id)
		var stock := _trade_stock(item_id)
		if action == "buy":
			var affordable_count := mini(stock, int(player.get("money") / price))
			while affordable_count > 0 and player.has_method("_can_carry_item") \
					and not bool(player.call("_can_carry_item", str(item["var"]), affordable_count)):
				affordable_count -= 1
			if affordable_count > 0:
				options.append({
					"id": item_id,
					"name": _trade_item_name(item_id, en),
					"count": affordable_count,
					"price": price,
				})
			continue
		var player_count := int(player.get(str(item["var"])))
		var seller_price := maxi(1, int(floor(float(price) * 0.6)))
		var affordable_count := int(money / seller_price)
		var stock_room := MAX_TRADE_STOCK - stock
		var amount := mini(player_count, mini(affordable_count, stock_room))
		if amount > 0:
			options.append({
				"id": item_id,
				"name": _trade_item_name(item_id, en),
				"count": amount,
				"price": seller_price,
			})
	return options

## AI sohbetindeki pazarlık için gerçek katalog: birim fiyatlar, stok ve
## oyuncunun elindeki miktar. dialogue_trade_options'tan farkı oyuncu bakiyesi
## veya çanta kapasitesi filtresi uygulamadan herkese açık liste döndürmesidir.
func dialogue_trade_catalog(player: Node) -> Array:
	var en := LanguageManager.lang == "en"
	var result: Array = []
	for item in TRADE_GOODS:
		var item_id := str(item["id"])
		var price := _trade_price(item_id)
		result.append({
			"id": item_id,
			"name": _trade_item_name(item_id, en),
			"buy_price": price,
			"sell_price": maxi(1, int(floor(float(price) * 0.6))),
			"stock": _trade_stock(item_id),
			"player_count": int(player.get(str(item["var"]))) \
				if player != null and is_instance_valid(player) else 0,
		})
	return result

## price_override > 0 ise AI sohbetindeki pazarlıkla anlaşılan birim fiyat
## kullanılır; sınırın dışına çıkan teklifler liste fiyatına kısıtlanır.
func dialogue_trade(player: Node, action: String, item_id: String, amount: int, price_override: int = -1) -> Dictionary:
	var definition := _trade_item_definition(item_id)
	if player == null or not is_instance_valid(player) or definition.is_empty() or amount < 1:
		return {"success": false, "message": "Geçersiz takas." if LanguageManager.lang == "tr" else "Invalid trade."}
	var player_var := str(definition["var"])
	var price := _trade_price(item_id)
	var currency := "₺"
	var item_name := _trade_item_name(item_id, LanguageManager.lang == "en")
	if action == "buy":
		var unit_price := price
		if price_override > 0:
			unit_price = clampi(price_override, 1, price * 2)
		var total := unit_price * amount
		if _trade_stock(item_id) < amount:
			return {"success": false, "message": "Bu kadar ürünüm yok." if LanguageManager.lang == "tr" else "I don't have that much in stock."}
		if int(player.get("money")) < total:
			return {"success": false, "message": "Bunun için yeterli paran yok." if LanguageManager.lang == "tr" else "You don't have enough money for that."}
		if not player.has_method("_can_carry_item") or not bool(player.call("_can_carry_item", player_var, amount)):
			return {"success": false, "message": "Çantanda yeterli yer yok." if LanguageManager.lang == "tr" else "You don't have enough room in your bag."}
		if not player.has_method("add_item") or int(player.call("add_item", player_var, amount)) != amount:
			return {"success": false, "message": "Eşya çantana eklenemedi." if LanguageManager.lang == "tr" else "The item could not be added to your bag."}
		_set_trade_stock(item_id, _trade_stock(item_id) - amount)
		money += total
		player.set("money", int(player.get("money")) - total)
		if player.has_method("_update_bag_ui"):
			player.call("_update_bag_ui")
		return {
			"success": true,
			"message": ("%d %s aldın, %d %s ödedin." % [amount, item_name, total, currency]) if LanguageManager.lang == "tr" \
				else ("You bought %d %s for %d %s." % [amount, item_name, total, currency]),
		}
	if action == "sell":
		var seller_price := maxi(1, int(floor(float(price) * 0.6)))
		if price_override > 0:
			seller_price = clampi(price_override, 1, price)
		var total := seller_price * amount
		if int(player.get(player_var)) < amount:
			return {"success": false, "message": "Çantanda bu kadar eşya yok." if LanguageManager.lang == "tr" else "You don't have that many to sell."}
		if money < total:
			return {"success": false, "message": "Bunu alacak kadar param yok." if LanguageManager.lang == "tr" else "I can't afford that much."}
		if _trade_stock(item_id) + amount > MAX_TRADE_STOCK:
			return {"success": false, "message": "Çantamda bu eşya için yer yok." if LanguageManager.lang == "tr" else "I don't have room for that item."}
		player.set(player_var, int(player.get(player_var)) - amount)
		if item_id == "meat":
			var spoil_queue: Variant = player.get("meat_spoil_queue")
			if spoil_queue is Array:
				for _i in amount:
					if not spoil_queue.is_empty():
						spoil_queue.pop_front()
		_set_trade_stock(item_id, _trade_stock(item_id) + amount)
		money -= total
		player.set("money", int(player.get("money")) + total)
		if player.has_method("_update_bag_ui"):
			player.call("_update_bag_ui")
		return {
			"success": true,
			"message": ("%d %s sattın, %d %s aldın." % [amount, item_name, total, currency]) if LanguageManager.lang == "tr" \
				else ("You sold %d %s and received %d %s." % [amount, item_name, total, currency]),
		}
	return {"success": false, "message": "Bu takas türü desteklenmiyor." if LanguageManager.lang == "tr" else "This trade type is not supported."}

## Oyuncunun sohbette hediye ettiği eşyayı teslim alır; oyuncu güveni artar.
## Güvenilen oyuncuya torbadaki fazla yiyecekten biriyle karşılık verilebilir.
func receive_gift(player: Node, item_id: String, amount: int) -> Dictionary:
	var en := LanguageManager.lang == "en"
	if player == null or not is_instance_valid(player) or amount < 1:
		return {"success": false, "message": "Geçersiz hediye." if not en else "Invalid gift."}
	var var_name := item_id + "_count"
	if player.get(var_name) == null:
		return {"success": false, "message": "Böyle bir eşya tanımıyorum." if not en else "I don't know that item."}
	if int(player.get(var_name)) < amount:
		return {"success": false, "message": "Çantanda o kadar eşya yok." if not en else "You don't carry that many."}
	player.set(var_name, int(player.get(var_name)) - amount)
	if player.has_method("_update_bag_ui"):
		player.call("_update_bag_ui")
	var item_name := LanguageManager.t("item." + item_id)
	if item_name == "item." + item_id:
		item_name = item_id
	var trust_gain := minf(6.0 + 4.0 * amount, 20.0)
	record_player_help(("hediye:%s x%d" % [item_id, amount]) if not en else ("gift:%s x%d" % [item_id, amount]), trust_gain)
	var returned := ""
	if trusts_player():
		for food in FOOD_HUNGER.keys():
			if int(bag.get(food, 0)) > 2:
				bag[food] = int(bag[food]) - 1
				player.set(food + "_count", int(player.get(food + "_count")) + 1)
				returned = food
				break
		if not returned.is_empty() and player.has_method("_update_bag_ui"):
			player.call("_update_bag_ui")
	var item_label := LanguageManager.t("item." + returned)
	if item_label == "item." + returned:
		item_label = returned
	var message := ("%s için teşekkürler evlat, çok hoşuma gitti!" % item_name) if not en \
		else ("Thank you for the %s, child, I really like it!" % item_name)
	if not returned.is_empty():
		message += (" Sana da bir %s vereyim." % item_label) if not en \
			else (" Take this %s as well." % item_label)
	return {"success": true, "message": message, "item_name": item_name, "trust_gain": trust_gain}

## LLM'in "yardıma ihtiyacım var" teklifini doğrular; kabul oyuncu onayına bağlı.
func llm_help_offer(raw: Dictionary) -> Dictionary:
	var en := LanguageManager.lang == "en"
	var fail := func(msg_tr: String, msg_en: String) -> Dictionary:
		return {"success": false, "message": msg_tr if not en else msg_en}
	if not needs_help():
		return fail.call("Şu an yardıma ihtiyacım yok.", "I don't need help right now.")
	var item := str(raw.get("item", ""))
	if not FOOD_HUNGER.has(item):
		return fail.call("Böyle bir şey yiyemem.", "I can't eat that.")
	var raw_amount := int(raw.get("amount", 1))
	if raw_amount < 1:
		return fail.call("Ne kadar gerektiği net değil.", "It's unclear how much I need.")
	var amount := mini(raw_amount, 3)
	var reason := str(raw.get("reason", "")).strip_edges().left(120)
	var item_name := LanguageManager.t("item." + item)
	if item_name == "item." + item:
		item_name = item
	if reason.is_empty():
		reason = ("Yaralıyım, biraz yiyeceğe ihtiyacım var." if not en else "I'm hurt and could use some food.")
	return {
		"success": true,
		"request": {"item": item, "amount": amount, "reason": reason},
		"summary": reason,
	}

## AI sohbetindeki yardım teklifinin kabulü: oyuncudan eşyayı alıp besler.
func llm_help_accept(request: Dictionary, player: Node) -> Dictionary:
	var en := LanguageManager.lang == "en"
	var fail := func(msg_tr: String, msg_en: String) -> Dictionary:
		return {"success": false, "message": msg_tr if not en else msg_en}
	if player == null or not is_instance_valid(player):
		return fail.call("Oyuncu bulunamadı.", "Player not found.")
	if not needs_help():
		return fail.call("Artık yardıma ihtiyacım kalmadı.", "I don't need help anymore.")
	var item := str(request.get("item", ""))
	if not FOOD_HUNGER.has(item):
		return fail.call("Böyle bir şey yiyemem.", "I can't eat that.")
	var amount := clampi(int(request.get("amount", 1)), 1, 3)
	var var_name := item + "_count"
	var item_name := LanguageManager.t("item." + item)
	if item_name == "item." + item:
		item_name = item
	if int(player.get(var_name)) < amount:
		return fail.call(
			"Çantanda bu kadar %s yok." % item_name,
			"You don't have that much %s." % item_name)
	for _i in amount:
		player.set(var_name, int(player.get(var_name)) - 1)
		receive_help(item)
	if player.has_method("_update_bag_ui"):
		player.call("_update_bag_ui")
	record_player_help(("yardım:%s x%d" % [item, amount]) if not en else ("help:%s x%d" % [item, amount]), 10.0)
	return {
		"success": true,
		"message": ("Çok teşekkürler, iyi geldi!" if not en else "Thank you so much, this really helps!"),
	}

func _set_trade_stock(item_id: String, amount: int) -> void:
	if bag.has(item_id):
		bag[item_id] = maxi(amount, 0)
	elif amount <= 0:
		trade_goods.erase(item_id)
	else:
		trade_goods[item_id] = amount

	## Şehirden çıkışta kaydedilen yaya bilgileri (dostlar dahil).
func get_save_state() -> Dictionary:
	return {
		"persistent_id": persistent_id,
		"name": display_name,
		"player_name": player_name,
		"player_trust": player_trust,
		"player_helps": player_helps.duplicate(),
		"is_player_friend": is_player_friend,
		"daily_activity": _daily_activity,
		"day_index": _day_index,
		"age": age,
		"is_female": is_female,
		"profession": profession,
		"destination": destination_name,
		"dest_corner": _dest_corner,
		"errand": _errand,
		"errand_corner": _errand_corner,
		"last_petted_animal": last_petted_animal,
		"health": health,
		"money": money,
		"bag": bag.duplicate(),
		"trade_goods": trade_goods.duplicate(),
		"hunger": hunger,
		"fatigue": _fatigue,
		"friends": _friends.keys(),
		"meetings": _meetings.duplicate(),
		"gossip": _gossip_notes.duplicate(true),
		"player_log": player_log.duplicate(true),
		"knowledge": knowledge.duplicate(true),
		"social_history": _social_history.duplicate(),
		"chat_transcript": _chat_transcript.duplicate(),
		"movement_history": _movement_history.duplicate(),
		"affinity": _affinity.duplicate(),
		"animal_fondness": animal_fondness,
		"event_memory": _goap.event_memory.duplicate(),
	}

func apply_save_state(state: Dictionary) -> void:
	persistent_id = str(state.get("persistent_id", persistent_id))
	display_name = str(state.get("name", display_name))
	player_name = str(state.get("player_name", player_name))
	player_trust = clampf(float(state.get("player_trust", player_trust)), -100.0, 100.0)
	is_player_friend = bool(state.get("is_player_friend", is_player_friend))
	player_helps.clear()
	for help_entry in state.get("player_helps", []):
		player_helps.append(str(help_entry))
	while player_helps.size() > 8:
		player_helps.pop_front()
	player_log.clear()
	for log_entry in state.get("player_log", []):
		if log_entry is Dictionary:
			player_log.append({"kind": str(log_entry.get("kind", "")), "text": str(log_entry.get("text", ""))})
	while player_log.size() > MAX_PLAYER_LOG:
		player_log.pop_front()
	knowledge.clear()
	var saved_knowledge: Dictionary = state.get("knowledge", {})
	for subject in saved_knowledge:
		if saved_knowledge[subject] is Dictionary:
			knowledge[str(subject)] = (saved_knowledge[subject] as Dictionary).duplicate(true)
	while knowledge.size() > MAX_KNOWLEDGE:
		knowledge.erase(knowledge.keys()[0])
	_day_index = maxi(int(state.get("day_index", _day_index)), 0)
	var saved_activity := _daily_activity
	_daily_activity = ""
	age = int(state.get("age", age))
	is_female = bool(state.get("is_female", is_female))
	profession = str(state.get("profession", profession))
	destination_name = str(state.get("destination", destination_name))
	_errand = str(state.get("errand", _errand))
	_errand_corner = int(state.get("errand_corner", _errand_corner))
	last_petted_animal = str(state.get("last_petted_animal", last_petted_animal))
	health = clampf(float(state.get("health", health)), 0.0, MAX_HEALTH)
	money = maxi(int(state.get("money", money)), 0)
	hunger = clampf(float(state.get("hunger", hunger)), 0.0, 100.0)
	_fatigue = clampf(float(state.get("fatigue", _fatigue)), 0.0, 100.0)
	var saved_bag: Dictionary = state.get("bag", {})
	for food in bag.keys():
		bag[food] = maxi(int(saved_bag.get(food, bag[food])), 0)
	trade_goods.clear()
	var saved_trade_goods: Dictionary = state.get("trade_goods", {})
	for item_id in saved_trade_goods:
		if not _trade_item_definition(str(item_id)).is_empty():
			trade_goods[str(item_id)] = clampi(int(saved_trade_goods[item_id]), 0, MAX_TRADE_STOCK)
	_dest_corner = posmod(int(state.get("dest_corner", _dest_corner)), _route.size())
	if not _errand.is_empty():
		_errand_corner = posmod(_errand_corner, _route.size())
		_dest_corner = _errand_corner
	_friends.clear()
	for friend in state.get("friends", []):
		_friends[str(friend)] = str(friend)
	_meetings.clear()
	var saved_meetings: Variant = state.get("meetings", {})
	if saved_meetings is Dictionary:
		for person_name in saved_meetings:
			_meetings[str(person_name)] = maxi(int(saved_meetings[person_name]), 0)
	_affinity = (state.get("affinity", {}) as Dictionary).duplicate()
	for friend_name in _friends:
		if not _affinity.has(friend_name):
			_affinity[friend_name] = float(FRIEND_MEETINGS * 5)
	animal_fondness = float(state.get("animal_fondness", animal_fondness))
	_gossip_notes.clear()
	for note in state.get("gossip", []):
		if note is Dictionary:
			_remember_gossip(note)
	_social_history.clear()
	for entry in state.get("social_history", []):
		_social_history.append(str(entry))
	while _social_history.size() > 8:
		_social_history.pop_front()
	_chat_transcript.clear()
	for entry in state.get("chat_transcript", []):
		_chat_transcript.append(str(entry))
	while _chat_transcript.size() > MAX_SAVED_SOCIAL_LINES:
		_chat_transcript.pop_front()
	_movement_history.clear()
	for entry in state.get("movement_history", []):
		_movement_history.append(str(entry))
	while _movement_history.size() > 10:
		_movement_history.pop_front()
	_goap.event_memory.clear()
	for entry in state.get("event_memory", []):
		_goap.remember_event(str(entry))
	if _errand.is_empty():
		if not saved_activity.is_empty():
			start_daily_routine(saved_activity)
	else:
		_daily_activity = saved_activity
		_errand_point = _errand_target_point(_errand)
		_errand_corner = posmod(_errand_corner, _route.size())
		_dest_corner = _errand_corner
	if _gossip_notes.is_empty():
		_remember_gossip({
			"id": _current_gossip_id(),
			"subject": display_name,
			"destination": destination_name,
		})
	_update_tag()
	_persist_social_memory()

func _try_start_chat_with_neighbor(delta: float) -> void:
	if not can_chat():
		return
	_chat_check_t -= delta
	if _chat_check_t > 0.0:
		return
	_chat_check_t = 0.7
	# Sohbet yalnızca araç çok yakın değilken başlar; kaldırımda geçen
	# normal trafik sohbeti engellemez (süren sohbet aracın yaklaşmasıyla kesilir).
	if _nearest_vehicle(CHAT_VEHICLE_DIST) != null:
		return
	# Akıl destekli komşu seçimi: yakınlık/arkadaşlık ağırlığı, kişilik ve
	# duygu durumuna göre kapı; uygun aday yoksa veya kapı geçilmezse sohbet başlamaz.
	var initiation: Variant = maybe_initiate_chat_with_neighbor(null, delta)
	if not (initiation is Dictionary):
		return
	var partner: Variant = (initiation as Dictionary).get("partner")
	if not (partner is Node3D) or not is_instance_valid(partner):
		return
	if not partner.has_method("can_chat") or not bool(partner.call("can_chat")):
		return
	if GameSettings.ai_available():
		_request_ai_chat(partner)
	else:
		var lines: Variant = (initiation as Dictionary).get("lines", [])
		if not (lines is Array) or (lines as Array).is_empty():
			return
		start_chat_with(partner, lines as Array, true)
		partner.call("start_chat_with", self, lines as Array, false)
	_record_meeting(partner)
	partner.call("_record_meeting", self)

func _nearest_vehicle(max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	var vehicles := _nearby_vehicles
	if vehicles.is_empty():
		vehicles = GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.2)
	for v in vehicles:
		if not is_instance_valid(v):
			continue
		var node := v as Node3D
		if node == null:
			continue
		var offset := node.global_position - global_position
		offset.y = 0.0
		var d := offset.length()
		if d < best_d:
			best_d = d
			best = node
	return best

## Akıl destekli sohbet başlatma: yakınlık (affinity), arkadaşlık, duygu ve
## kişilik gibi gerçek duruma göre uygun bir komşu seçer ve sohbet satırlarını
## hazırlar. Uygun aday yoksa ya da sohbet şansı tutmazsa null döner.
func maybe_initiate_chat_with_neighbor(_player: Node3D, _delta: float) -> Variant:
	var candidates: Array = []
	var weights: Array[float] = []
	var friend_boost := false
	for p in _nearby_walkers:
		if p == self or not is_instance_valid(p):
			continue
		if not p.has_method("can_chat") or not bool(p.call("can_chat")):
			continue
		var pname := str(p.get("display_name"))
		if pname.is_empty() or dislikes_person(pname):
			continue
		var d := global_position.distance_to(p.global_position)
		if d < 0.6 or d >= CHAT_RADIUS:
			continue
		# Karşı taraf hızlı yürüyorsa durup konuşmayı reddet.
		if p.has_method("current_velocity"):
			var pv: Variant = p.call("current_velocity")
			if pv is Vector3 and (pv as Vector3).length() > 2.6:
				continue
		# Yakınlık ağırlığı: dostlar ve tanıdıklar daha olası partners.
		var affinity := float(_affinity.get(pname, 0.0))
		var weight := clampf(1.0 + affinity / 60.0, 0.2, 2.2)
		if _friends.has(pname):
			weight *= 1.6
			friend_boost = true
		candidates.append(p)
		weights.append(weight)
	if candidates.is_empty():
		return null
	# Kişilik/duygu/olay sıklığı: neşeli daha çok, çekingen daha az lafa girer;
	# olay anında (tahliye, tehlike) sohbet kısılır.
	var gate := (0.62 if personality == "friendly" else (0.18 if personality == "reserved" \
		else (0.3 if personality == "hurried" else 0.45))) * _event_chat_scale * _emotion_chat_scale() \
		* CHAT_START_CHANCE_SCALE * (1.25 if friend_boost else 1.0) \
		* (1.6 if (_sitting or _waiting or _seat_target != null) else 1.0)
	if _rng.randf() > minf(gate, 0.95):
		return null
	var total := 0.0
	for w in weights:
		total += w
	var roll := _rng.randf() * total
	var partner: Node3D = null
	for i in candidates.size():
		roll -= weights[i]
		if roll <= 0.0:
			partner = candidates[i]
			break
	if partner == null:
		partner = candidates[candidates.size() - 1]
	var lines := _build_chat_session(partner)
	if lines.is_empty():
		return null
	return {"partner": partner, "lines": lines}

# Tehditten uzağa kaç; sohbetteyse sohbeti kes ve karşı tarafa haber ver.
func _start_hazard_flee(threat: Node3D, kind: String) -> void:
	_record_movement("fled_" + kind)
	_sleeping = false
	if kind == "predator":
		_goap.react_to_event("attacked")
	else:
		_goap.remember_event("fled_" + kind)
	var away := global_position - threat.global_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
	_flee_dir = away.normalized()
	_flee_timer = _rng.randf_range(2.0, 3.0)
	_waiting = false
	_help_asking = false
	_help_ask_timer = 0.0
	_vehicle_wait_timer = 0.0
	_hazard_flee_cooldown = 6.0
	if _chatting:
		var partner := _chat_partner
		_end_chat()
		if partner != null and is_instance_valid(partner) and partner.has_method("interrupt_chat"):
			partner.call("interrupt_chat")
	_speed = FLEE_SPEED

## Araç yayaya çarptığında çağrılır. Kaçma bekleme süresi dolmadıysa false döner.
func on_hit_by_vehicle(vehicle: Node3D) -> bool:
	if _hazard_flee_cooldown > 0.0:
		return false
	_start_hazard_flee(vehicle, "vehicle")
	return true

func _vehicle_too_close_ahead(forward: Vector3, waypoint_dist: float = INF) -> bool:
	var vehicles := _nearby_vehicles
	if vehicles.is_empty():
		vehicles = GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3)
	for v in vehicles:
		if not is_instance_valid(v):
			continue
		var node := v as Node3D
		if node == null:
			continue
		var offset: Vector3 = node.global_position - global_position
		offset.y = 0.0
		var dist := offset.length()
		# Korkmuş yaya araçlara normalden daha erken ve daha geniş mesafede yol verir.
		var yield_dist := VEHICLE_YIELD_DIST * (1.5 if _goap.emotion == NpcGOAP.Emotion.SCARED else 1.0)
		if dist > minf(yield_dist, waypoint_dist + 0.6):
			continue
		var lateral := absf(offset.dot(forward.cross(Vector3.UP)))
		var clearance := (1.9 if node.name == "Bus" else 1.5) + (0.4 if _goap.emotion == NpcGOAP.Emotion.SCARED else 0.0)
		if dist > 0.1 and lateral < clearance and offset.normalized().dot(forward) > 0.45:
			# Araç yayaya yol vermek için durduysa (hızı ~0) yaya artık beklemesin;
			# aksi halde yaya aracı, araç yayayı bekleyip kilitlenir.
			var veh_speed: Variant = node.get("_current_speed")
			if veh_speed != null and absf(float(veh_speed)) < 0.45 and dist > 1.3:
				continue
			return true
	return false

## Araçların öngörülü fren yapabilmesi için yayanın anlık hız vektörü.
func current_velocity() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * _speed

func push_from_player(direction: Vector3, push_speed: float) -> void:
	if _in_taxi or _route.size() < 2 or _player_push_cooldown > 0.0:
		return
	var push_dir := direction
	push_dir.y = 0.0
	if push_dir.length_squared() < 0.01:
		return
	push_dir = push_dir.normalized()
	var previous: Vector3 = _route[posmod(_target_index - 1, _route.size())]
	var target: Vector3 = _route[_target_index]
	var route_direction := (target - previous).normalized()
	var along_route := push_dir.dot(route_direction)
	push_dir = route_direction * (signf(along_route) if absf(along_route) >= 0.25 else 1.0)
	var next_pos := global_position + push_dir * clampf(0.35 + push_speed * 0.12, 0.4, 0.85)
	var constrained := WalkerAvoidance.constrain_to_segment(next_pos, previous, target, 1.0)
	if global_position.distance_squared_to(constrained) < 0.04:
		return
	# Işınlama yok: hedefe _process içinde sınırlı hızla yürünür.
	_push_target = constrained
	_has_pending_push = true
	_waiting = false
	_wait_timer = 0.0
	_help_asking = false
	_help_ask_timer = 0.0
	city_goal = "walk"
	_player_push_cooldown = 0.18

## Tek karede en fazla max_step kadar ilerleyerek hedefe yaklaşır.
## Rota/kaçış/itme düzeltmelerinin ani sıçramasını engeller.
func _step_toward_position(target: Vector3, max_step: float) -> Vector3:
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.0001 or max_step <= 0.0:
		return Vector3.ZERO
	var step := minf(max_step, dist)
	var moved := to / dist * step
	global_position += moved
	return moved

func _tick_pending_push(delta: float) -> void:
	if not _has_pending_push:
		return
	var max_step := minf(3.2 * maxf(delta, 0.001), 0.3)
	_step_toward_position(_push_target, max_step)
	if global_position.distance_squared_to(_push_target) < 0.0004:
		global_position = _push_target
		_has_pending_push = false

func _ready() -> void:
	add_to_group("water_ripple_objects")
	add_to_group("city_walkers")

func _current_time_of_day() -> float:
	var p := get_parent()
	if p != null:
		if "time_of_day" in p:
			return float(p.get("time_of_day"))
		if "city_time" in p:
			return float(p.get("city_time"))
	return -1.0

func _update_daily_routine() -> void:
	var tod := _current_time_of_day()
	if tod < 0.0 or _evacuating:
		# Tahliyede günlük rutin askıda: "work" gibi dallar errand'ı ezmesin.
		return
	if _last_tod >= 0.0 and tod + 0.5 < _last_tod:
		_day_index += 1
	_last_tod = tod
	var hour := tod * 24.0
	var weekday := posmod(_day_index - 1, 7)
	var is_weekend := weekday >= 5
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
	if next_activity == _daily_activity:
		return
	# Uykudan başka aktiviteye geçişte uyan; yeni günün ilk durağı için
	# eski ev köşesi yerine başka bir rot köşesi seçilir.
	if _sleeping and next_activity != "sleep":
		_sleeping = false
		_waiting = false
		_dest_corner = posmod(_dest_corner + _rng.randi_range(1, _route.size() - 1), _route.size())
	_daily_activity = next_activity
	# Süren etkinlik errands'ı (panayır/tahliye) günlük rutin ezmesin.
	var event_errand := _errand == "fair" or _errand == "evacuate" or _errand == "help" or _help_asking
	match _daily_activity:
		"work":
			if not event_errand and _errand != "work":
				_start_errand("work")
		"lunch":
			if not event_errand and _errand != "shop":
				_start_errand("shop")
		"home":
			# Akşam rutini: eve gider, varınca kısa dinlenir.
			if not event_errand and _errand != "home":
				_start_errand("home")
		"park":
			if not event_errand and _errand != "park":
				_start_errand("park")
		"sleep":
			# Gece: evine gider, varınca uyur.
			if not event_errand and _errand != "home":
				_start_errand("home")
	_record_movement("routine", destination_name)
	_update_tag()

func _process(delta: float) -> void:
	if _route.size() < 2 or not is_inside_tree():
		return
	_accum_delta += delta
	_distance_update_t -= delta
	var camera := get_viewport().get_camera_3d()
	var dist_sq := global_position.distance_squared_to(camera.global_position) if camera != null else 0.0
	var lod_level := 0
	if dist_sq > 6400.0:
		lod_level = 3 # 80m+: basit yaşam simülasyonu
	elif dist_sq > 1600.0:
		lod_level = 2 # 40-80m: seyrek güncelleme
	elif dist_sq > 225.0:
		lod_level = 1 # 15-40m: basitleştirilmiş hareket
	var city_actor_far := lod_level >= 2
	if lod_level > 0 and _distance_update_t > 0.0:
		return
	var step_delta := minf(_accum_delta, 0.14 if lod_level <= 1 else 0.3)
	_accum_delta = 0.0
	_lod_level = lod_level
	match lod_level:
		0: _distance_update_t = 0.0
		1: _distance_update_t = 0.04
		2: _distance_update_t = 0.15
		_: _distance_update_t = 0.4
	delta = step_delta
	_tick_pending_push(delta)

	_local_scan_timer -= delta
	if _local_scan_timer <= 0.0:
		_local_scan_timer = 0.1 if lod_level == 0 else (0.22 if lod_level == 1 else 0.5)
		_nearby_vehicles.clear()
		_nearby_walkers.clear()
		var scan_radius := 9.0 if lod_level == 0 else (18.0 if lod_level == 1 else 30.0)
		var scan_radius_sq := scan_radius * scan_radius
		for vehicle in GroupCache.nodes_in_group(get_tree(), "city_vehicles", 0.3):
			if is_instance_valid(vehicle) and global_position.distance_squared_to(vehicle.global_position) <= scan_radius_sq:
				_nearby_vehicles.append(vehicle)
		for walker in GroupCache.nodes_in_group(get_tree(), "city_walkers", 0.3):
			if is_instance_valid(walker) and walker != self and global_position.distance_squared_to(walker.global_position) <= scan_radius_sq:
				_nearby_walkers.append(walker)

	_chat_cooldown = maxf(_chat_cooldown - delta, 0.0)
	_pet_cooldown = maxf(_pet_cooldown - delta, 0.0)
	_player_push_cooldown = maxf(_player_push_cooldown - delta, 0.0)
	_hazard_flee_cooldown = maxf(_hazard_flee_cooldown - delta, 0.0)
	_update_daily_routine()
	if _daily_activity == "sleep" and _flee_timer <= 0.0 and not _evacuating:
		_update_sleep(delta)
		if _sleeping:
			return
		# Henüz eve varmadıysa normal hareket akışıyla yürümeye devam eder.
	_mood = move_toward(_mood, 0.0, delta * 0.02)
	if _bubble_timer > 0.0:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0 and _chat_label:
			_chat_label.visible = false
	_update_help_mark(delta)
	_update_anger(delta)

	# Araç, ateş veya vahşi yırtıcı yaklaşınca kaç; sohbet varsa keser.
	if _flee_timer > 0.0:
		_flee_timer = maxf(_flee_timer - delta, 0.0)
		_current_anim = _walk_anim
		NpcModels.sync(self, _walk_anim, FLEE_SPEED)
		var seg_prev: Vector3 = _route[posmod(_target_index - 1, _route.size())]
		var seg_target: Vector3 = _route[_target_index]
		var fled := global_position + _flee_dir * FLEE_SPEED * delta
		var flee_constrained := WalkerAvoidance.constrain_to_segment(fled, seg_prev, seg_target, 1.0)
		# Kaldırımdan uzaktaysa (ör. banktan kalkınca) tek karede geri ışınlanma;
		# kaçış hızıyla kademeli olarak rotaya yaklaş.
		var fled_move := _step_toward_position(flee_constrained, FLEE_SPEED * delta)
		var face_dir := fled_move if fled_move.length_squared() > 0.0001 else _flee_dir
		rotation.y = lerp_angle(rotation.y, atan2(face_dir.x, face_dir.z), _damp(8.0, delta))
		return
	_vehicle_scan_t -= delta
	if _vehicle_scan_t <= 0.0:
		_vehicle_scan_t = 0.2 if not city_actor_far else 0.55
		var threat: Dictionary = NpcAwareness.nearest_threat(get_tree(), global_position)
		if not threat.is_empty() and _hazard_flee_cooldown <= 0.0:
			_start_hazard_flee(threat["node"], threat["kind"])
			_hazard_flee_cooldown = 6.0
			return

	# Sohbet modu: partnerine dön, sırayla konuş, bitince yürümeye devam et.
	if _chatting:
		_current_anim = "Idle"
		NpcModels.sync(self, "Idle", 0.0)
		if _chat_partner and is_instance_valid(_chat_partner):
			var to_p := _chat_partner.global_position - global_position
			to_p.y = 0.0
			if to_p.length_squared() > 0.01:
				rotation.y = lerp_angle(rotation.y, atan2(to_p.x, to_p.z), _damp(5.0, delta))
		else:
			_end_chat()
			return
		_chat_timer -= delta
		if _chat_timer <= 0.0:
			_speak_chat_line()
		return

	_update_needs(delta)
	_goap_tick(delta)
	if _sitting:
		_sit_timer -= delta
		_fatigue = maxf(_fatigue - FATIGUE_REST_RATE * delta, 0.0)
		health = minf(health + 1.0 * delta, MAX_HEALTH)
		_current_anim = "Sit_Chair_Idle"
		NpcModels.sync(self, "Sit_Chair_Idle", 0.0)
		if health >= SIT_RECOVER_HEALTH or _sit_timer <= 0.0:
			_stand_up()
		elif lod_level == 0 and _daily_activity != "sleep":
			# Bankta/parkta oturan yaya da sohbet başlatabilir.
			_try_start_chat_with_neighbor(delta)
		return

	# KayKit/Quaternius rig animasyonu: beklerken Idle, yürürken Walking_*.
	# sync() speed_scale'i gerçek hıza göre ayarlayarak ayak kaymasını önler.
	var want := "Idle" if (_waiting or _speed < 0.3) else _locomotion_anim()
	_current_anim = want
	NpcModels.sync(self, want, _speed)

	# Yakındaki kedi/köpeği sevmek için dur; hayvan da bu süre boyunca bekler.
	if lod_level == 0 and not _waiting and _pet_cooldown <= 0.0 and animal_fondness >= 0.3:
		for pet in get_tree().get_nodes_in_group("city_pets"):
			if pet is Node3D and pet.has_method("receive_petting") and pet.has_method("_is_petable") \
					and pet._is_petable() and global_position.distance_to(pet.global_position) < 1.8:
				pet.receive_petting(3.0)
				if pet.has_method("set_companion"):
					pet.call("set_companion", self, 15.0)
				_on_petted_animal(pet)
				_pet_cooldown = _rng.randf_range(20.0, 35.0)
				_wait_timer = 3.0
				_waiting = true
				_speed = 0.0
				break

	# Yakındaki bir yayayla sohbet başlatmayı dene (uyku vaktinde uyuriler).
	# Bekleyen (iş molası, dinlenme, tahliye toplanması) yayalar da
	# yanlarındakiyle sohbet edebilir; oturanlar _sitting bloğunda dener.
	if lod_level == 0 and _seat_target == null and _daily_activity != "sleep":
		_try_start_chat_with_neighbor(delta)
		if _chatting:
			return

	# Diğer yayalara yaklaşınca yavaşlamak yerine yanlarından ak;
	# mesafe korunur ama akış kesilmez.
	var too_close := false
	var close_severity := 0.0
	var oncoming_yield := false
	if lod_level == 0 and not _waiting:
		var my_vel := current_velocity()
		for p in _nearby_walkers:
			if p == self or not is_instance_valid(p):
				continue
			var d := global_position.distance_to(p.global_position)
			if d < AVOID_RADIUS:
				too_close = true
				close_severity = maxf(close_severity, (AVOID_RADIUS - d) / AVOID_RADIUS)
				# Kafa kafaya gelen çiftte büyük id'li olan hafifçe yol verir;
				# ama kilitlenmemek için yine de yanal geçiş yapar.
				if d < AVOID_RADIUS * 0.75 and p.has_method("current_velocity"):
					var other_vel: Variant = p.call("current_velocity")
					if other_vel is Vector3 and my_vel.dot(other_vel) < -0.1 \
							and get_instance_id() > p.get_instance_id():
						oncoming_yield = true
				break
	if _waiting:
		_wait_timer -= delta
		if _wait_timer <= 0.0:
			_waiting = false
			_help_asking = false
			_help_ask_timer = 0.0
			city_goal = "walk"
			_roll_cruise_speed()
			# _speed'i sıfırdan hedefe atlamak yerine normal akıştaki
			# yumuşak ivmelenme ona kendisi versin.
		return

	# Bank oturağına yürüyüş: rota yerine doğrudan işaretçiye gider
	# (park içinde kaldırımdan kısa sapma kabul edilir).
	if _seat_target != null:
		if not is_instance_valid(_seat_target):
			_seat_target = null
			_start_sitting()
			return
		var to_seat := _seat_target.global_position - global_position
		to_seat.y = 0.0
		if to_seat.length() < 0.08:
			_sit_on_bench(_seat_target)
			_seat_target = null
			return
		var seat_dir := to_seat.normalized()
		_speed = lerp(_speed, _cruise_speed, _damp(2.0, delta))
		global_position += seat_dir * minf(_speed * delta, to_seat.length())
		rotation.y = lerp_angle(rotation.y, atan2(seat_dir.x, seat_dir.z), _damp(4.0, delta))
		NpcModels.sync(self, _locomotion_anim(), _speed)
		return

	var target := _route[_target_index]
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.09:
		var reached := _target_index
		_target_index = posmod(_target_index + 1, _route.size())
		if reached == _dest_corner:
			_arrive_at_destination()
			return
		_roll_cruise_speed()
		return

	var forward_dir := to_target.normalized()
	var waiting_for_signal := false
	# Tahliyede yayalar sinyal beklemeden hızla ilerler (araçlara karşı fren yine korunur).
	if not _evacuating and lod_level == 0:
		for sig in GroupCache.nodes_in_group(get_tree(), "city_traffic_signals", 0.3):
			if is_instance_valid(sig) and sig.has_method("is_crossing_walk_phase"):
				var to_sig: Vector3 = sig.global_position - global_position
				to_sig.y = 0.0
				if to_sig.length() < 6.5 and to_sig.dot(forward_dir) > 0.0:
					if not bool(sig.call("is_crossing_walk_phase")):
						waiting_for_signal = true
						# Yaya geçiş fazı için istek bildir (sinyal akışı hızlandırır).
						if sig.has_method("request_walk_phase"):
							sig.call("request_walk_phase")
						break
	_vehicle_grace_timer = maxf(0.0, _vehicle_grace_timer - delta)
	var vehicle_blocks := _vehicle_grace_timer <= 0.0 and _vehicle_too_close_ahead(forward_dir, to_target.length())
	if waiting_for_signal or vehicle_blocks:
		_vehicle_wait_timer += delta
		_speed = lerp(_speed, 0.0, _damp(5.0, delta))
		# Araç yüzünden uzun süre beklendiyse geri dönmek yerine kısa bir süre
		# araçları yok sayıp karşıya geçmeyi tamamlar (yaya geri dönmez).
		# Sinyal beklemesi ise yeşil faza kadar sürer.
		if not waiting_for_signal and _vehicle_wait_timer >= 2.2:
			_vehicle_grace_timer = 3.0
			_vehicle_wait_timer = 0.0
	elif too_close:
		_vehicle_wait_timer = 0.0
		# Yavaşlayarak bekleyip takılmak yerine hızın büyük bölümünü koru;
		# steer() yönü yanlara çevirdiği için yaya diğerinin etrafından
		# akar. Sadece yoğun çakışmada hafif yavaşlar.
		var slow_factor := 0.72 if oncoming_yield else clampf(0.86 - close_severity * 0.25, 0.55, 0.86)
		if close_severity > 0.85:
			slow_factor *= 0.7
		_speed = lerp(_speed, _cruise_speed * slow_factor, _damp(2.0, delta))
	else:
		_vehicle_wait_timer = 0.0
		_speed = lerp(_speed, _cruise_speed, _damp(2.0, delta))

	# Kaçınma yönü: yakın yayalardan uzağa sürüklenme + sağdan geçiş.
	var steer_radius := 2.6 if too_close else AVOID_RADIUS
	var direction := WalkerAvoidance.steer(self, forward_dir, steer_radius)
	# Çok yakın takılmalarda yönü rota ilerlemesine hafifçe geri çek ki
	# yaya hedeften çok kopmasın, ama takılıp kalmasın da.
	if too_close and direction.length_squared() > 0.001:
		direction = (direction + forward_dir * 0.35).normalized()
	# Beden çakışması tamamen çözgelemediyse (ör. dar kaldırımda baş başa
	# gelenler) sıra guste: ilerlemeyi engellememek için yanal yumuşak
	# kayma uygula. Bu kayma yönü sonraki karede steer tarafından düzeltilir.
	var move_total := minf(_speed * delta, to_target.length())
	var next_pos := _resolve_walker_overlap(global_position + direction * move_total)
	if global_position.distance_to(next_pos) < move_total * 0.5 and move_total > 0.001:
		# Kaldırımda yan pay kalmadı: kendi sağına yanal kay (geçiş kuralı),
		# ardından rota ilerlemesini koru.
		var side := direction.cross(Vector3.UP).normalized()
		var slid := _resolve_walker_overlap(global_position + direction * move_total + side * move_total * 0.9)
		if slid.distance_to(global_position) > global_position.distance_to(next_pos):
			next_pos = slid
	var previous: Vector3 = _route[posmod(_target_index - 1, _route.size())]
	var constrained := WalkerAvoidance.constrain_to_segment(next_pos, previous, target, 1.0)
	# Bank/kaçış sonrası rotaya dönüş veya beden çakışması çözümü tek karede
	# büyük sıçrama üretmesin; bu adımda en fazla makul yürüme mesafesi kat et.
	var max_step := maxf(move_total * 1.6, _speed * delta * 1.6)
	max_step = maxf(max_step, 0.02)
	_step_toward_position(constrained, minf(max_step, 0.6))
	if direction.length_squared() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), _damp(4.0, delta))

## Yaya-yaya beden çakışmasını önler: önerilen konum başka bir yayanın
## beden yarıçapına giriyorsa, diğerinden uzağa doğru kaydırır. Kaldırım
## kenarında yer kalmadığında tamamen geri kaymak yerine, en azından
## yan geçiş payı bırakır ve durgunluğu engeller.
func _resolve_walker_overlap(proposed: Vector3) -> Vector3:
	var body_radius := 0.85
	var pos := proposed
	_last_blocker_id = 0
	for _pass in 2:
		var moved := false
		for p in _nearby_walkers:
			if p == self or not is_instance_valid(p) or not (p is Node3D):
				continue
			var other_pos: Vector3 = (p as Node3D).global_position
			var away := pos - other_pos
			away.y = 0.0
			var d := away.length()
			if d >= body_radius:
				continue
			_last_blocker_id = p.get_instance_id()
			if d < 0.01:
				away = Vector3.RIGHT if get_instance_id() < p.get_instance_id() else Vector3.LEFT
				d = 0.01
			pos = other_pos + away / d * body_radius
			pos.y = proposed.y
			moved = true
		if not moved:
			break
	return pos
func dialogue_social_context() -> String:
	var en := LanguageManager.lang == "en"
	var entries: Array[String] = []
	if not _friends.is_empty():
		var friend_lines: Array[String] = []
		var best_friend := ""
		var best_friend_score := -INF
		for friend_key in _friends:
			var friend_score := float(_affinity.get(friend_key, 0.0))
			friend_lines.append("%s (%+d)" % [str(friend_key), int(round(friend_score))])
			if friend_score > best_friend_score:
				best_friend_score = friend_score
				best_friend = str(friend_key)
		friend_lines.sort()
		entries.append(("- Your friends and closeness scores: " if en else "- Arkadaşların ve yakınlık puanları: ") + ", ".join(friend_lines))
		if not best_friend.is_empty():
			entries.append(("- Your closest friend is %s." if en else "- En yakın arkadaşın %s.") % best_friend)
	var first_chat := maxi(_social_history.size() - MAX_SAVED_HISTORY, 0)
	for i in range(first_chat, _social_history.size()):
		entries.append("- " + _social_history[i])
	var first_gossip := maxi(_gossip_notes.size() - MAX_SAVED_GOSSIP, 0)
	for i in range(first_gossip, _gossip_notes.size()):
		var note: Dictionary = _gossip_notes[i]
		if en:
			entries.append("- You heard that %s is heading to the %s." % [str(note.get("subject", "Someone")), str(note.get("destination", "town"))])
		else:
			entries.append("- %s adlı kişinin %s yönüne gittiğini duydun." % [str(note.get("subject", "Birinin")), str(note.get("destination", "şehrin"))])
	for subject in knowledge:
		var known: Dictionary = knowledge[subject]
		if en:
			entries.append("- You know %s is heading to the %s (heard from %s)." % [str(subject), str(known.get("destination", "town")), str(known.get("heard_from", "rumor"))])
		else:
			entries.append("- %s adlı kişinin %s yönüne gittiğini biliyorsun (kaynak: %s)." % [str(subject), str(known.get("destination", "şehrin")), str(known.get("heard_from", "dedikodu"))])
	var first_log := maxi(player_log.size() - 6, 0)
	for i in range(first_log, player_log.size()):
		var log_entry: Dictionary = player_log[i]
		entries.append(("- You remember the player: " if en else "- Oyuncuyu şöyle hatırlıyorsun: ") + str(log_entry.get("text", "")))
	# Yakın geçmişteki önemli olaylar (araçtan kaçma, yardım alma, saldırı…)
	# da hafızaya dahil; NPC bunları doğal şekilde anabilir.
	var first_event := maxi(_goap.event_memory.size() - 4, 0)
	for i in range(first_event, _goap.event_memory.size()):
		entries.append("- " + _event_memory_text(str(_goap.event_memory[i])))
	var shared_facts := get_node_or_null("/root/AINPCDialogue")
	if GameSettings.ai_available() and shared_facts != null and shared_facts.has_method("get_city_facts"):
		var facts: Array = shared_facts.call("get_city_facts")
		for fact_index in range(maxi(facts.size() - 8, 0), facts.size()):
			var fact: Dictionary = facts[fact_index]
			entries.append(("- Verified neighborhood fact: " if en else "- Doğrulanmış mahalle bilgisi: ") + str(fact.get("text", "")))
	if entries.is_empty():
		return ""
	var heading := "Recent conversations and neighborhood news you remember:" if en else "Son sohbetlerden ve mahalleden hatırladığın bilgiler:"
	return "\n\n%s\n%s" % [heading, "\n".join(entries)]

## GOAP olay hafızasındaki İngilizce anahtarları sohbet bağlamı için
## yerelleştirilmiş kısa ifadeye çevirir.
func _event_memory_text(event_key: String) -> String:
	var en := LanguageManager.lang == "en"
	var labels := {
		"weapon_shown": "silah gösterildiğinden korktun" if not en else "you were scared by a shown weapon",
		"explosion": "bir patlamadan korktun" if not en else "you were scared by an explosion",
		"attacked": "saldırıya uğradın" if not en else "you were attacked",
		"insulted": "küçümsendin/kızdırıldın" if not en else "you were insulted",
		"stolen_from": "senden bir şey çalındı" if not en else "something was stolen from you",
		"helped": "birinden yardım aldın" if not en else "you received help",
		"gift": "hediye aldın" if not en else "you received a gift",
		"compliment": "ilgi gördün" if not en else "you were complimented",
		"bad_news": "kötü haber aldın" if not en else "you heard bad news",
		"lost_friend": "bir arkadaşını kaybettin" if not en else "you lost a friend",
		"fled_vehicle": "bir araçtan uzaklaştın" if not en else "you moved away from a vehicle",
		"fled_fire": "ateşten uzaklaştın" if not en else "you stepped away from a fire",
		"fled_predator": "vahşi bir yırtıcıdan kaçtın" if not en else "you ran from a wild predator",
	}
	if labels.has(event_key):
		return ("Yakın zamanda " if not en else "Recently ") + str(labels[event_key]) + "."
	return event_key

## Sohbet anında AI'ya ve oyuncuya kişinin o an gerçekten ne yaptığını bildirir;
## böylece cevaplar günün rutinine, errand'ına ve ruh haline bağlı kalır.
func dialogue_activity_context() -> String:
	var en := LanguageManager.lang == "en"
	var bits: Array[String] = []
	if _sleeping:
		bits.append("uyuyor" if not en else "sleeping")
	elif _sitting:
		bits.append("bir yerde oturup dinleniyor" if not en else "sitting and resting somewhere")
	elif _chatting:
		bits.append("bir komşusuyla sohbet ediyor" if not en else "chatting with a neighbor")
	elif _in_taxi:
		bits.append("taksiyle bir yere gidiyor" if not en else "riding a taxi somewhere")
	elif _evacuating:
		bits.append("güvenli bir yere doğru gidiyor" if not en else "heading to a safe place")
	elif _flee_timer > 0.0:
		bits.append("tehlikeden uzaklaşıyor" if not en else "moving away from danger")
	elif _waiting:
		bits.append("kaldırımda bekliyor" if not en else "waiting on the sidewalk")
	elif _speed > 0.3:
		bits.append("yürüyor" if not en else "walking")
	var routine := {
		"work": "işte" if not en else "at work",
		"lunch": "öğle yemeğinde" if not en else "at lunch",
		"home": "evde" if not en else "at home",
		"park": "parkta" if not en else "at the park",
		"sleep": "uykuda" if not en else "asleep",
	}
	if routine.has(_daily_activity) and _errand.is_empty():
		bits.append(str(routine[_daily_activity]))
	if not _errand.is_empty():
		var errand_names := {
			"shop": "alışverişe gidiyor" if not en else "going shopping",
			"park": "parka gidiyor" if not en else "going to the park",
			"home": "eve dönüyor" if not en else "heading home",
			"sleep": "uyumaya hazırlanıyor" if not en else "getting ready to sleep",
			"visit": "bir arkadaşını ziyaret ediyor" if not en else "visiting a friend",
			"work": "işine gidiyor" if not en else "going to work",
			"help": "yardım istiyor" if not en else "asking for help",
			"greet": "seni selamlamak için yaklaştı" if not en else "approached to greet you",
			"fair": "panayıra gidiyor" if not en else "going to the fair",
			"evacuate": "tahliye oluyor" if not en else "evacuating",
		}
		if errand_names.has(_errand):
			bits.append(str(errand_names[_errand]))
	elif not _daily_activity.is_empty():
		var daily_destinations := {
			"work": _errand_label("work"),
			"lunch": _errand_label("shop"),
			"home": _errand_label("home"),
			"park": _errand_label("park"),
			"sleep": _errand_label("home"),
		}
		if daily_destinations.has(_daily_activity):
			bits.append(("%s yönüne gidiyor" % str(daily_destinations[_daily_activity])) if not en \
				else ("heading to %s" % str(daily_destinations[_daily_activity])))
	if (_speed > 0.3 or not _errand.is_empty()) and not destination_name.is_empty():
		bits.append(("%s yönüne gidiyor" % destination_name) if not en else ("heading to %s" % destination_name))
	if bits.is_empty():
		return ""
	return "; ".join(bits) + "."
## Şehirden çıkışta kaydedilen yaya bilgileri (dostlar dahil).
