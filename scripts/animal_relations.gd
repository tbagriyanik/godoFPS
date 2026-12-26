extends RefCounted

## Hayvanlar arası düşman/dost ilişkileri.
## Anahtar: avcı türü, değer: av olarak gördüğü türler.
## Listede olmayan tür çiftleri dost/nötr kabul edilir (birbirlerine saldırmazlar).
const PREDATOR_PREY: Dictionary = {
	"wolf": ["rabbit", "squirrel", "hedgehog", "sheep"],
	"wild_dog": ["rabbit", "squirrel", "hedgehog", "sheep"],
	"dog": ["rabbit", "squirrel"],
	"cat": ["bird", "squirrel", "hedgehog"],
	"spider": ["rabbit", "squirrel", "hedgehog", "bird"],
	"bear": ["rabbit", "squirrel", "hedgehog", "sheep"],
}

## Avcı bu türe saldırır mı?
static func is_predator_of(predator_type: String, prey_type: String) -> bool:
	if predator_type == "" or prey_type == "" or predator_type == prey_type:
		return false
	var prey_list: Array = PREDATOR_PREY.get(predator_type, []) as Array
	return prey_type in prey_list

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
