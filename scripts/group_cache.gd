class_name GroupCache
extends RefCounted

## get_nodes_in_group() sonuçlarını kısa süreli önbelleğe alır.
##
## Her karede (ya da fizik karesinde) grup taraması yapmak hem ağaç
## içinde arama maliyeti hem de yeni dizi ayırımı demektir. Bu sınıf
## grup listesini ttl saniyede bir yeniler; aradaki karelerde aynı
## dizi döner.
##
## Önemli: dönen dizi PAYLAŞILIR — çağıran taraf üzerinde değişiklik
## yapmamalı (push_back, remove_at vb. yasak). Listedeki düğüm
## referansları canlıdır: global_position gibi değerler her karede
## güncel okunur, sadece "hangi düğümler grupta" bilgisi ttl kadar
## bayat olabilir.
##
## Kullanım:
##   for n in GroupCache.nodes_in_group(get_tree(), "animals", 0.3):
##       ...

static var _cache: Dictionary = {}

## Verilen sahne ağacı ve grup için önbelleğe alınmış düğüm listesini döndürür.
## ttl: önbelleğin saniye cinsinden yaşam süresi (varsayılan 0.25).
static func nodes_in_group(tree: SceneTree, group_name: String, ttl: float = 0.25) -> Array:
	if tree == null:
		return []
	var now := Time.get_ticks_msec() / 1000.0
	var key := "%d:%s" % [tree.get_instance_id(), group_name]
	var entry: Variant = _cache.get(key)
	if entry == null or now - float(entry["t"]) >= ttl:
		entry = {"t": now, "nodes": tree.get_nodes_in_group(group_name)}
		_cache[key] = entry
	# Kuyruk suresince (ttl) serbest birakilan dugumler onbellekte kalabilir;
	# "onceki nesne" uzerinde 'is'/metod cagrisı hata verir. Her dondurmede
	# gecersiz referanslari yerinde temizle (dizi kucultulur, yeni dizi
	# ayrilmaz).
	var nodes: Array = entry["nodes"]
	var w := 0
	for i in nodes.size():
		var n: Variant = nodes[i]
		if is_instance_valid(n):
			if w != i:
				nodes[w] = n
			w += 1
	if w != nodes.size():
		nodes.resize(w)
	return nodes

## Önbelleği temizler (sahne değişimlerinde istenirse çağrılabilir).
static func clear() -> void:
	_cache.clear()
