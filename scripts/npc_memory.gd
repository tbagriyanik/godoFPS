## NPC Bellek Sistemi: Sağlık, envanter, konuşma geçmişi ve kişisel tercihler.
## Tüm NPC'ler bu modülü miras alarak hatıralarını ve durumlarını saklar.
## world_state üzerinden otomatık olarak kaydedilir ve geri yüklenir.

extends RefCounted

## Bellek tipi enum'ları
enum MemoryType {
	HEALTH,
	INVENTORY,
	CONVERSATION,
	LIKES,    # Kimin/neyi sevdiği
	DISLIKES, # Kimin/neyi beğenmediği
	REPUTATION, # Oyuncu/karakterle ilişkisi
	PERSONALITY # Kişilik özellikleri
}

## Bellek giriş yapısı
class MemoryEntry:
	var memory_type: MemoryType
	var key: String      # Benzersiz anahtar (ör. "player_health", "cat_likes")
	var value: Variant   # Saklanacak değer
	var timestamp: float = 0.0 # Zaman damgası (opsiyonel)
	var importance: float = 1.0 # Önem derecesi (0.0 - 1.0)


var memories: Dictionary = {} # key -> MemoryEntry
var npc_name: String = ""

## Oyuncuya verilen sağlık darbeleri (toplam ve son)
var total_damage_taken: float = 0.0
var last_damage_time: float = 0.0
var last_damage_source: String = ""

## Konuşma geçmişi (son N diyalog satırı)
var conversation_history: Array = [] # [{"speaker": String, "line": String, "timestamp": float}]

## Kişisel tercihler (kedi/köpek gibi hayvanlar)
var likes: Dictionary = {}   # key -> importance (0.0 - 1.0)
var dislikes: Dictionary = {} # key -> importance (0.0 - 1.0)

## Sağlık durumu
var current_health: float = 100.0
var max_health: float = 100.0
var is_alive: bool = true

## Envanter (basit, gerektiğinde genişletilebilir)
var inventory: Dictionary = {} # item_id -> count

func _init(npc_name: String = "") -> void:
	self.npc_name = npc_name
	likes = {}
	dislikes = {}
	inventory = {}
	conversation_history = []
	
	# Başlangıç sağlığı sıfırlanmaz, world_state'den yüklenir
	
	debug_print("NPC Memory initialized for: " + npc_name)

## --- Sağlık Yönetimi ---

func take_damage(amount: float, source: String = "unknown") -> void:
	current_health = maxf(0.0, current_health - amount)
	total_damage_taken += amount
	last_damage_time = Time.get_ticks_msec() / 1000.0
	last_damage_source = source
	
	# Sağlık 0'a düşerse öl
	if current_health <= 0.0 and is_alive:
		die()
	
	# Belleği güncelle
	remember(MemoryType.HEALTH, "current_health", current_health)
	remember(MemoryType.HEALTH, "max_health", max_health)
	remember(MemoryType.CONVERSATION, "last_damage_source", source)

func heal(amount: float) -> void:
	current_health = minf(max_health, current_health + amount)
	remember(MemoryType.HEALTH, "current_health", current_health)

func get_health_percent() -> float:
	return current_health / max_health

func is_dead() -> bool:
	return not is_alive

func die() -> void:
	is_alive = false
	debug_print(npc_name + " has died.")

## --- Envanter Yönetimi ---

func add_to_inventory(item_id: String, count: int = 1) -> int:
	if not inventory.has(item_id):
		inventory[item_id] = 0
	inventory[item_id] = inventory[item_id] + count
	remember(MemoryType.INVENTORY, item_id, inventory[item_id])
	return inventory[item_id]

func remove_from_inventory(item_id: String, count: int = 1) -> int:
	if inventory.has(item_id):
		inventory[item_id] = maxf(0, inventory[item_id] - count)
		if inventory[item_id] <= 0:
			inventory.erase(item_id)
		var _count: int = inventory[item_id] if inventory.has(item_id) else 0
		remember(MemoryType.INVENTORY, item_id, _count)
	return inventory[item_id] if inventory.has(item_id) else 0

func get_inventory_count(item_id: String) -> int:
	if inventory.has(item_id):
		return inventory[item_id]
	return 0

func has_inventory_item(item_id: String, count: int = 1) -> bool:
	return get_inventory_count(item_id) >= count

## --- Konuşma Geçmişi ---

func remember_conversation(speaker: String, line: String) -> void:
	var entry: Dictionary = {
		"speaker": speaker,
		"line": line,
		"timestamp": Time.get_ticks_msec() / 1000.0
	}
	conversation_history.append(entry)
	# Geçmişi 20 satıra sınırlı tut
	if conversation_history.size() > 20:
		conversation_history.remove_at(0)

func get_recent_conversations(count: int = 5) -> Array:
	var recent := []
	for i in range(conversation_history.size() - 1, -1, -1):
		if count <= 0: break
		recent.append(conversation_history[i])
		count -= 1
	return recent

func clear_conversation_history() -> void:
	conversation_history.clear()

## --- Tercihler ve Beğeniler ---

func set_like(key: String, importance: float = 1.0) -> void:
	likes[key] = clampf(importance, 0.0, 1.0)
	remember(MemoryType.LIKES, key, likes[key])

func set_dislike(key: String, importance: float = 1.0) -> void:
	dislikes[key] = clampf(importance, 0.0, 1.0)
	remember(MemoryType.DISLIKES, key, dislikes[key])

func get_like_importance(key: String) -> float:
	if likes.has(key):
		return likes[key]
	return 0.0

func get_dislike_importance(key: String) -> float:
	if dislikes.has(key):
		return dislikes[key]
	return 0.0

func has_strong_like(key: String) -> bool:
	return get_like_importance(key) >= 0.7

func has_strong_dislike(key: String) -> bool:
	return get_dislike_importance(key) >= 0.7

## --- Bellek Kaydetme/Yükleme ---

## World state'e kaydetmek için kullanılan fonksiyonlar
func get_memory_state() -> Dictionary:
	var state: Dictionary = {
		"current_health": current_health,
		"max_health": max_health,
		"is_alive": is_alive,
		"total_damage_taken": total_damage_taken,
		"last_damage_source": last_damage_source,
		"inventory": inventory,
		"likes": likes,
		"dislikes": dislikes,
		"conversation_history": conversation_history,
	}
	return state

func load_memory_state(state: Dictionary) -> void:
	if state.has("current_health"):
		current_health = float(state["current_health"])
		max_health = float(state["max_health"] if state.has("max_health") else 100.0)
		is_alive = bool(state["is_alive"] if state.has("is_alive") else true)
	
	if state.has("total_damage_taken"):
		total_damage_taken = float(state["total_damage_taken"])
	
	if state.has("last_damage_source"):
		last_damage_source = str(state["last_damage_source"])
	
	if state.has("inventory"):
		inventory = state["inventory"]
		# Inventory'daki her öğeyi belleğe kaydet
		for item_id in inventory.keys():
			remember(MemoryType.INVENTORY, item_id, inventory[item_id])
	
	if state.has("likes"):
		likes = state["likes"]
		for key in likes.keys():
			remember(MemoryType.LIKES, key, likes[key])
	
	if state.has("dislikes"):
		dislikes = state["dislikes"]
		for key in dislikes.keys():
			remember(MemoryType.DISLIKES, key, dislikes[key])
	
	if state.has("conversation_history"):
		conversation_history = state["conversation_history"]
	
	debug_print(npc_name + " memory loaded. Health: " + str(current_health) + "/", str(max_health))

## --- Yardımcı Fonksiyonlar ---

func remember(type: MemoryType, key: String, value: Variant) -> void:
	var entry_key: String = npc_name + ":" + type.name + ":" + key
	memories[entry_key] = MemoryEntry.new()
	memories[entry_key].memory_type = type
	memories[entry_key].key = key
	memories[entry_key].value = value
	memories[entry_key].timestamp = Time.get_ticks_msec() / 1000.0

func recall(key: String, type: MemoryType = MemoryType.ALL) -> Variant:
	# Tüm bellekleri tara
	if type == MemoryType.ALL:
		for entry_key in memories.keys():
			var entry = memories[entry_key]
			if entry.key == key:
				return entry.value
		return null
	
	# Belirli tipte ara
	var entry_key: String = npc_name + ":" + type.name + ":" + key
	if memories.has(entry_key):
		return memories[entry_key].value
	return null

func forget(key: String) -> void:
	var entry_key: String = npc_name + ":"
	# Tüm entry'ları tara ve sil
	var keys_to_remove: Array = []
	for entry_key in memories.keys():
		if memories[entry_key].key == key:
			keys_to_remove.append(entry_key)
	for k in keys_to_remove:
		memories.erase(k)

## --- Debug / Okuma ---

func debug_print(msg: String) -> void:
	if Engine.is_editor_hint():
		print("[NPC Memory] " + npc_name + ": " + msg)
