extends RefCounted

## Hayvanlar arası düşman/dost ilişkileri.
## Anahtar: avcı türü, değer: av olarak gördüğü türler.
## Listede olmayan tür çiftleri dost/nötr kabul edilir (birbirlerine saldırmazlar).
const PREDATOR_PREY: Dictionary = {
	"wolf": ["rabbit", "squirrel", "hedgehog", "sheep", "duck", "wild_dog"],
	"wild_dog": ["rabbit", "squirrel", "hedgehog", "sheep", "duck", "wolf"],
	"bear": ["rabbit", "squirrel", "hedgehog", "sheep", "duck", "crab"],
	"snake": ["rabbit", "squirrel", "bird", "duck"],
	"cat": ["bird", "squirrel", "hedgehog", "seagull"],
	"spider": ["rabbit", "squirrel", "hedgehog", "bird"],
	"seagull": ["crab", "duck"],
}

## Sadece kovalamaca ilişkileri (öldürmez, zarar vermez; hedef kaçar).
## Anahtar: kovalayan tür, değer: kovaladığı türler.
const CHASE_ONLY: Dictionary = {
	"dog": ["cat", "rabbit", "squirrel", "bird", "seagull", "duck"],
	"wild_dog": ["cat", "dog"],
	"wolf": ["cat", "dog"],
	"cat": ["crab", "duck"],
}

## Avcı bu türe saldırır mı?
static func is_predator_of(predator_type: String, prey_type: String) -> bool:
	if predator_type == "" or prey_type == "" or predator_type == prey_type:
		return false
	var prey_list: Array = PREDATOR_PREY.get(predator_type, []) as Array
	return prey_type in prey_list

## Sadece kovalar mı (öldürmeden)?
static func is_chase_only(chaser_type: String, target_type: String) -> bool:
	if chaser_type == "" or target_type == "" or chaser_type == target_type:
		return false
	var list: Array = CHASE_ONLY.get(chaser_type, []) as Array
	return target_type in list

## Avlamak veya sadece kovalamak için peşine düşer mi?
static func should_chase(chaser_type: String, target_type: String) -> bool:
	return is_predator_of(chaser_type, target_type) or is_chase_only(chaser_type, target_type)

## Bu türün av listesi var mı?
static func has_prey(predator_type: String) -> bool:
	var prey_list: Array = PREDATOR_PREY.get(predator_type, []) as Array
	return not prey_list.is_empty()

## İki tür birbirinin düşmanı mı (en az biri diğerinin avcısı)?
static func are_enemies(type_a: String, type_b: String) -> bool:
	return is_predator_of(type_a, type_b) or is_predator_of(type_b, type_a)

## İki tür dost/nötr mü (birbirlerine saldırmazlar)?
static func are_friendly(type_a: String, type_b: String) -> bool:
	return not are_enemies(type_a, type_b)
