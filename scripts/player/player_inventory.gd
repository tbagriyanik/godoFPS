class_name PlayerInventory
extends RefCounted

const MD := preload("res://scripts/model_detail.gd")
const Models := preload("res://scripts/models.gd")
const GQ := preload("res://scripts/graphics_quality.gd")
const UIIcons := preload("res://scripts/ui_icons.gd")
const GroupCache := preload("res://scripts/group_cache.gd")

const ITEM_STACK_LIMIT := 20
# Esya agirliklari (kg). inventory.gd ITEMS weight_g / 1000 ile ayni olmali.
const BAG_WEIGHT_KG := {
	"meat_count": 1.0, "cooked_meat_count": 0.5, "dried_meat_count": 1.0, "wood_count": 3.0,
	"stone_count": 3.0, "arrow_count": 0.25, "bolt_count": 0.3, "fruit_count": 1.0,
	"apple_count": 0.4, "potato_count": 0.5, "corn_count": 0.4, "milk_count": 1.0,
	"meal_count": 0.7, "venom_count": 0.2, "tonic_count": 0.15, "spice_count": 0.05,
	"flashlight_count": 0.2,
}

var player

# Canta slotlarinin yonettigi esya degiskenleri (sira = ITEMS gosterim sirasi)
const BAG_ITEM_VARS := [
	"meat_count", "cooked_meat_count", "dried_meat_count", "wood_count",
	"stone_count", "arrow_count", "bolt_count", "fruit_count", "apple_count",
	"potato_count", "corn_count", "milk_count", "meal_count", "venom_count",
	"tonic_count", "spice_count", "flashlight_count",
]

# Arena ödül türü -> bag değişkeni
const ARENA_REWARD_VARS := {
	"arrow": "arrow_count", "bolt": "bolt_count", "meat": "meat_count",
	"cooked": "cooked_meat_count", "dried": "dried_meat_count", "fruit": "fruit_count",
}

func _init(g) -> void:
	player = g
func _bag_load() -> float:
	var total := 0.0
	for v in BAG_ITEM_VARS:
		var val = player.get(v)
		total += float(val if val != null else 0) * _item_weight(v)
	return total

# --- Slot sistemi: her esya tipi ceil(adet / yigin_limiti) kadar yuva kaplar ---
func _item_weight(var_name: String) -> float:
	return float(BAG_WEIGHT_KG.get(var_name, 1.0))

func _stacks_for(count: int) -> int:
	if count <= 0:
		return 0
	return int(ceil(float(count) / float(ITEM_STACK_LIMIT)))

func _slots_used() -> int:
	var used := 0
	for v in BAG_ITEM_VARS:
		var val = player.get(v)
		used += _stacks_for(int(val if val != null else 0))
	return used

# Agirlik + yuva kontrolu birlesik: amount kadar esya sigar mi?
func _can_carry_item(var_name: String, amount: int) -> bool:
	if amount <= 0:
		return true
	var weight := _item_weight(var_name) * float(amount)
	if not _can_carry(weight):
		return false
	var cur_val = player.get(var_name)
	var cur := int(cur_val if cur_val != null else 0)
	return _slots_used() - _stacks_for(cur) + _stacks_for(cur + amount) <= player.BAG_SLOTS

func _update_bag_ui() -> void:
	var bag_label = player.get_node_or_null("../HUD/BagLabel") as RichTextLabel
	if bag_label:
		var mode_str = player._weapon_name()
		UIIcons.set_rich_text(bag_label, player._tr("hud.bag") % [int(_bag_load()), player.bag_capacity, mode_str], 16)
	if player.bag_bar:
		player.bag_bar.max_value = maxf(float(player.bag_capacity), 1.0)
		player.bag_bar.value = minf(_bag_load(), player.bag_bar.max_value)
	var bag_val = player.get_node_or_null("../HUD/BagVal") as Label
	if bag_val:
		bag_val.text = "%d/%d" % [int(_bag_load()), player.bag_capacity]
	var health_val = player.get_node_or_null("../HUD/HealthVal") as Label
	if health_val:
		health_val.text = "%d" % int(player.health)
	var armor_val = player.get_node_or_null("../HUD/ArmorVal") as Label
	if armor_val:
		armor_val.text = "%d" % int(player.armor_durability)
	var stamina_val = player.get_node_or_null("../HUD/StaminaVal") as Label
	if stamina_val:
		stamina_val.text = "%d" % int(player.stamina)
	var hunger_val = player.get_node_or_null("../HUD/HungerVal") as Label
	if hunger_val:
		hunger_val.text = "%d" % int(player.hunger)
	var thirst_val = player.get_node_or_null("../HUD/ThirstVal") as Label
	if thirst_val:
		thirst_val.text = "%d" % int(player.thirst)
	_update_hotbar()

func _can_carry(weight: float) -> bool:
	return _bag_load() + weight <= float(player.bag_capacity) + 0.0001

func hotbar_slot_for(var_name: String) -> int:
	return int(player.hotbar_assign.get(var_name, 0))

func assign_hotbar(var_name: String, slot: int) -> void:
	# Aynı yuvayı kullanan eski atamayı ve bu eşyanın eski atamasını kaldır
	for k in player.hotbar_assign.keys():
		if int(player.hotbar_assign[k]) == slot or str(k) == var_name:
			player.hotbar_assign.erase(k)
	if slot >= 4 and slot <= 9:
		player.hotbar_assign[var_name] = slot
	_update_hotbar()

func _hotbar_var_for_slot(slot: int) -> String:
	for k in player.hotbar_assign.keys():
		if int(player.hotbar_assign[k]) == slot:
			return str(k)
	return ""

func _use_item_var(var_name: String) -> void:
	var kind: String = player.HOTBAR_EDIBLE.get(var_name, "")
	if kind == "":
		player._show_toast(player._tr("hotbar.unusable"))
		return
	if int(player.get(var_name)) <= 0:
		return
	eat_food(kind)
	_update_bag_ui()

func _use_hotbar_slot(slot: int) -> void:
	var slot_var = _hotbar_var_for_slot(slot)
	# Önce atanmış slotta varsa onu kullan
	if slot_var != "" and int(player.get(slot_var)) > 0:
		_use_item_var(slot_var)
		return
	# Atanmış ama bosa, veya atanmamışsa HOTBAR_FOOD_ORDER'den boşta olanı ara
	for food_var in player.HOTBAR_FOOD_ORDER:
		if int(player.get(food_var)) > 0:
			_use_item_var(food_var)
			return
	player._show_toast(player._tr("hotbar.none"))

func _quick_use_food() -> void:
	for s in range(4, 10):
		var slot_var = _hotbar_var_for_slot(s)
		if slot_var != "" and int(player.get(slot_var)) > 0:
			_use_item_var(slot_var)
			return
	for food_var in player.HOTBAR_FOOD_ORDER:
		if int(player.get(food_var)) > 0:
			_use_item_var(food_var)
			return
	player._show_toast(player._tr("hotbar.none"))

## Slot metinleri: son turda görülen değerler (toplama pop'u için).
var _slot_prev: Dictionary = {}

## "×N" metninde sayı artmış mı? (ilk turda ve boş slotlarda false)
func _slot_gained(prev: String, now: String) -> bool:
	if prev == "" or now == "":
		return false
	var a := prev.find("×")
	var b := now.find("×")
	if a == -1 or b == -1:
		return false
	return int(now.substr(b + 1)) > int(prev.substr(a + 1))

## Slotu kısa süre büyütüp yerine oturtur (toplama geri bildirimi).
func _pulse_slot(panel: Control) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(1.25, 1.25)
	var tw: Tween = panel.create_tween()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _update_hotbar() -> void:
	if player._hotbar_labels.is_empty():
		return
	for i in 9:
		var key = i + 1
		var lbl: Label = player._hotbar_labels[i]
		var icon: TextureRect = player._hotbar_icons[i]
		var panel: PanelContainer = player._hotbar_panels[i]
		var key_lbl: Label = player._hotbar_key_labels[i] if i < player._hotbar_key_labels.size() else null
		var icon_id := ""
		var count_text := ""
		var dim = false
		var gold = false
		var show_slot = true
		var tint := Color.WHITE
		if key <= 4:
			# Silah slotlari: kucuk etiket tusu gosterir, icerikte rakam tekrari yok
			var action: String = ["weapon_stone", "weapon_arrow", "weapon_crossbow", "weapon_melee"][key - 1]
			if key_lbl:
				key_lbl.text = InputBindings.label_for(action)
			match key:
				1:
					icon_id = "stone"
					gold = player.weapon_mode == 1
				2:
					icon_id = player.HOTBAR_ICONS["arrow_count"]
					var ammo: int = clampi(player.ammo_type, 0, 3)
					count_text = "×%d" % player.weapons.ammo_count(ammo)
					gold = player.weapon_mode == 2
					# Özel ok seçiliyse slot o türün rengine boyanır (ateş/zehir/patlayıcı).
					if ammo > 0:
						tint = player.weapons.ammo_color(ammo)
				3:
					if player.has_crossbow:
						icon_id = player.HOTBAR_ICONS["bolt_count"]
						count_text = "×%d" % player.bolt_count
						gold = player.weapon_mode == 3
					else:
						icon_id = "lock"
						dim = true
				4:
					if player.has_sword:
						icon_id = "sword"
						gold = player.weapon_mode == 4
					else:
						icon_id = "lock"
						dim = true
		else:
			# Hizli esya slotlari: yalnizca dolu (atanmis ve adedi olan) olanlar gorunur
			if key_lbl:
				key_lbl.text = str(key)
			var v = _hotbar_var_for_slot(key)
			if v != "" and int(player.get(v)) > 0:
				icon_id = player.HOTBAR_ICONS.get(v, "")
				count_text = "×%d" % int(player.get(v))
			elif v != "":
				# Atanmis ama bos: kararli gorunsun, karanik goster
				icon_id = player.HOTBAR_ICONS.get(v, "")
				count_text = "×0"
				dim = true
			else:
				show_slot = false
		icon.texture = UIIcons.icon_texture(icon_id) if icon_id != "" else null
		icon.visible = icon_id != ""
		lbl.text = count_text
		# Toplama geri bildirimi: slot değeri arttıysa slot kısa süre "pop" yapar.
		var prev_count: String = str(_slot_prev.get(i, ""))
		if count_text != prev_count:
			_slot_prev[i] = count_text
			if _slot_gained(prev_count, count_text):
				_pulse_slot(panel)
		if gold:
			lbl.modulate = Color(1.0, 0.85, 0.3)
			icon.modulate = Color(1.0, 0.85, 0.3)
		elif dim:
			lbl.modulate = Color(1.0, 1.0, 1.0, 0.35)
			icon.modulate = Color(1.0, 1.0, 1.0, 0.35)
		else:
			lbl.modulate = Color(1.0, 1.0, 1.0)
			icon.modulate = Color.WHITE
		# Özel ok türü seçiliyse slot ve etiket o türün rengini alır.
		if tint != Color.WHITE and not dim:
			var base := Color(1.0, 0.85, 0.3) if gold else Color.WHITE
			lbl.modulate = base.lerp(tint, 0.8)
			icon.modulate = base.lerp(tint, 0.8)
		if panel:
			panel.visible = show_slot
			var sb = panel.get_theme_stylebox("panel") as StyleBoxFlat
			if sb:
				sb.bg_color = Color(0.35, 0.28, 0.1, 0.6) if gold else Color(0.0, 0.0, 0.0, 0.45)
				# Secili silah yuvasi vurgu cercevesi alir; secim tek bakista gorunur.
				sb.set_border_width_all(2 if gold else 0)
				sb.border_color = Color(1.0, 0.85, 0.35, 0.9)

func _report_event(kind: String) -> void:
	var w = player.get_parent()
	if w and w.has_method("report_event"):
		w.report_event(kind)

func _bag_full() -> bool:
	return _bag_load() >= player.bag_capacity

func _collect_arena_reward(body: Node) -> void:
	var kind = str(body.get_meta("reward_kind", ""))
	var amount = int(body.get_meta("reward_amount", 1))
	var var_name := str(ARENA_REWARD_VARS.get(kind, ""))
	var weight := _item_weight(var_name) if var_name != "" else 0.0
	if var_name != "":
		if not _can_carry_item(var_name, amount):
			player._show_toast(player._tr("toast.bag_full"))
			return
	elif weight > 0.0 and not _can_carry(weight * float(amount)):
		player._show_toast(player._tr("toast.bag_full"))
		return
	match kind:
		"money":
			player.money += amount
			player._show_toast(player._tr("player.coin_toast") % amount)
		"heal":
			player._apply_heal(float(amount))
			player._show_toast(player._tr("loot.heal") % amount)
		"arrow":
			collect_arrow_reward(amount)
			player._show_toast(player._tr("loot.got") % [amount, player._tr("item.arrow")])
		"bolt":
			collect_bolt_reward(amount)
			player._show_toast(player._tr("loot.got") % [amount, player._tr("item.bolt")])
		"meat":
			collect_meat(amount)
			player._show_toast(player._tr("loot.got") % [amount, player._tr("item.meat")])
		"cooked":
			collect_cooked_meat(amount)
			player._show_toast(player._tr("loot.got") % [amount, player._tr("item.cooked")])
		"dried":
			collect_dried_meat(amount)
			player._show_toast(player._tr("loot.got") % [amount, player._tr("item.dried")])
		"fruit":
			collect_fruit(amount)
			player._show_toast(player._tr("loot.got") % [amount, player._tr("item.fruit")])
		"upgrade":
			var upgraded_key := _roll_weapon_upgrade()
			if upgraded_key == "":
				player._show_toast(player._tr("upgrade.maxed"))
			else:
				var lvl := int(player.weapon_upgrades.get(upgraded_key, 0))
				player._show_toast(player._tr("upgrade.got") % [player._tr("item." + upgraded_key), lvl])
		_:
			return
	body.queue_free()

## Rastgele bir silaha +1 yükseltme seviyesi verir; hepsi maksimumdaysa "" döner.
func _roll_weapon_upgrade() -> String:
	var keys := ["stone", "arrow", "crossbow"]
	var avail: Array = []
	for k in keys:
		if int(player.weapon_upgrades.get(k, 0)) < int(player.WEAPON_UPGRADE_MAX):
			avail.append(k)
	if avail.is_empty():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var key: String = avail[rng.randi() % avail.size()]
	player.weapon_upgrades[key] = int(player.weapon_upgrades.get(key, 0)) + 1
	SFX.play_2d(SFX.make_coin_sound())
	return key

func collect_fruit(amount: int = 1) -> bool:
	if amount > 0 and not _can_carry_item("fruit_count", amount):
		player._show_toast(player._tr("toast.bag_full"))
		return false
	player.fruit_count += amount
	if amount > 0:
		_report_event("fruit")
		SFX.play_2d(SFX.make_fruit_pickup_sound())
	_update_bag_ui()
	return true

func collect_apple(amount: int = 1) -> bool:
	if amount > 0 and not _can_carry_item("apple_count", amount):
		player._show_toast(player._tr("toast.bag_full"))
		return false
	player.apple_count = maxi(player.apple_count + amount, 0)
	if amount > 0:
		player._show_toast(player._tr("loot.got") % [amount, player._tr("item.apple")])
		SFX.play_2d(SFX.make_apple_pickup_sound())
	_update_bag_ui()
	return true

func eat_fruit() -> void:
	if player.fruit_count <= 0 or player.health <= 0.0:
		return
	collect_fruit(-1)
	player._apply_heal(10.0, Color(0.95, 0.7, 0.2))
	_add_hunger(player.FOOD_HUNGER["fruit"])
	_add_thirst(player.FOOD_THIRST["fruit"])
	if player._eat_audio:
		player._eat_audio.stream = SFX.make_eat_sound()
		player._eat_audio.play()

func eat_food(kind: String) -> void:
	match kind:
		"meat":
			if player.meat_count <= 0:
				return
			collect_meat(-1)
			player._apply_heal(10.0, Color(0.95, 0.6, 0.4))
			_add_hunger(player.FOOD_HUNGER["meat"])
			if player._eat_audio:
				player._eat_audio.stream = SFX.make_eat_sound()
				player._eat_audio.play()
		"cooked":
			if player.cooked_meat_count <= 0:
				return
			player.cooked_meat_count -= 1
			_update_bag_ui()
			player._apply_heal(40.0, Color(0.95, 0.5, 0.2))
			_add_hunger(player.FOOD_HUNGER["cooked"])
			if player._eat_audio:
				player._eat_audio.stream = SFX.make_eat_sound()
				player._eat_audio.play()
		"dried":
			if player.dried_meat_count <= 0:
				return
			player.dried_meat_count -= 1
			_update_bag_ui()
			player._apply_heal(25.0, Color(0.9, 0.65, 0.3))
			_add_hunger(player.FOOD_HUNGER["dried"])
			if player._eat_audio:
				player._eat_audio.stream = SFX.make_eat_sound()
				player._eat_audio.play()
		"fruit":
			eat_fruit()
		"apple":
			if player.apple_count <= 0 or player.health <= 0.0:
				return
			collect_apple(-1)
			player._apply_heal(10.0, Color(0.9, 0.25, 0.2))
			_add_hunger(player.FOOD_HUNGER["apple"])
			_add_thirst(player.FOOD_THIRST["apple"])
			if player._eat_audio:
				player._eat_audio.stream = SFX.make_eat_sound()
				player._eat_audio.play()
		"potato":
			if player.potato_count <= 0 or player.health <= 0.0:
				return
			player.potato_count -= 1
			_update_bag_ui()
			player._apply_heal(12.0, Color(0.85, 0.75, 0.35))
			_add_hunger(player.FOOD_HUNGER["potato"])
			if player._eat_audio:
				player._eat_audio.stream = SFX.make_eat_sound()
				player._eat_audio.play()
		"corn":
			if player.corn_count <= 0 or player.health <= 0.0:
				return
			player.corn_count -= 1
			_update_bag_ui()
			player._apply_heal(12.0, Color(0.95, 0.85, 0.25))
			_add_hunger(player.FOOD_HUNGER["corn"])
			if player._eat_audio:
				player._eat_audio.stream = SFX.make_eat_sound()
				player._eat_audio.play()
		"milk":
			if player.milk_count <= 0 or player.health <= 0.0:
				return
			player.milk_count -= 1
			_update_bag_ui()
			player._apply_heal(5.0, Color(0.95, 0.97, 1.0))
			_add_hunger(player.FOOD_HUNGER["milk"])
			_add_thirst(player.FOOD_THIRST["milk"])
			if player._eat_audio:
				player._eat_audio.stream = SFX.make_eat_sound()
				player._eat_audio.play()
		"meal":
			if player.meal_count <= 0 or player.health <= 0.0:
				return
			player.meal_count -= 1
			_update_bag_ui()
			player._apply_heal(35.0, Color(0.95, 0.7, 0.3))
			_add_hunger(player.FOOD_HUNGER["meal"])
			if player._eat_audio:
				player._eat_audio.stream = SFX.make_eat_sound()
				player._eat_audio.play()
		"tonic":
			if player.tonic_count <= 0 or player.health <= 0.0:
				return
			player.tonic_count -= 1
			_update_bag_ui()
			player._apply_heal(25.0, Color(0.4, 0.9, 0.6))
			if player.cure_poison():
				player._show_toast(player._tr("player.tonic_cure"))
			_add_hunger(player.FOOD_HUNGER["tonic"])
			_add_thirst(player.FOOD_THIRST["tonic"])
			if player._eat_audio:
				player._eat_audio.stream = SFX.make_eat_sound()
				player._eat_audio.play()
		"spice":
			if player.spice_count <= 0 or player.health <= 0.0:
				return
			player.spice_count -= 1
			_update_bag_ui()
			player._apply_heal(5.0, Color(0.95, 0.55, 0.2))
			_add_hunger(player.FOOD_HUNGER["spice"])
			_add_thirst(player.FOOD_THIRST["spice"])
			if player._eat_audio:
				player._eat_audio.stream = SFX.make_eat_sound()
				player._eat_audio.play()

func _add_hunger(v: float) -> void:
	player.hunger = minf(player.hunger + v, 100.0)
	if player.hunger_bar:
		player.hunger_bar.value = player.hunger

func _add_thirst(v: float) -> void:
	player.thirst = minf(player.thirst + v, 100.0)
	if player.thirst_bar:
		player.thirst_bar.value = player.thirst
	var thirst_val = player.get_node_or_null("../HUD/ThirstVal") as Label
	if thirst_val:
		thirst_val.text = "%d" % int(player.thirst)

func collect_meat(amount: int = 1) -> bool:
	if amount > 0 and not _can_carry_item("meat_count", amount):
		player._show_toast(player._tr("toast.bag_full"))
		return false
	player.meat_count += amount
	if amount > 0:
		var gh = _game_hours()
		for i in amount:
			player.meat_spoil_queue.append(gh + player.MEAT_SPOIL_HOURS)
		_report_event("meat")
		SFX.play_2d(SFX.make_meat_pickup_sound())
	_update_bag_ui()
	return true

func _game_hours() -> float:
	var w = player.get_parent()
	if w and "time_of_day" in w and "day_count" in w:
		return (float(w.day_count) - 1.0) * 24.0 + float(w.time_of_day) * 24.0
	return -1.0

func tick_meat_spoil(hours: float) -> void:
	if hours < 0.0:
		return
	# Tüketim/satış sonrası fazladan kalan kayıtları at (en eski önce gider)
	while player.meat_spoil_queue.size() > player.meat_count:
		player.meat_spoil_queue.pop_front()
	while player.meat_spoil_queue.size() < player.meat_count:
		player.meat_spoil_queue.append(hours + player.MEAT_SPOIL_HOURS)
	var spoiled = 0
	while not player.meat_spoil_queue.is_empty() and player.meat_spoil_queue[0] <= hours:
		player.meat_spoil_queue.pop_front()
		player.meat_count -= 1
		spoiled += 1
	if spoiled > 0:
		player._show_toast(player._tr("notice.meat_spoiled") % spoiled)
		_update_bag_ui()

func collect_wood(amount: int = 1) -> bool:
	if amount > 0 and not _can_carry_item("wood_count", amount):
		player._show_toast(player._tr("toast.bag_full"))
		return false
	player.wood_count += amount
	if amount > 0:
		_report_event("wood")
		SFX.play_2d(SFX.make_wood_pickup_sound())
	_update_bag_ui()
	return true

func collect_cooked_meat(amount: int = 1) -> void:
	if amount > 0 and not _can_carry_item("cooked_meat_count", amount):
		player._show_toast(player._tr("toast.bag_full"))
		return
	player.cooked_meat_count += amount
	if amount > 0:
		_report_event("cooked")
		SFX.play_2d(SFX.make_cooked_meat_pickup_sound())
	_update_bag_ui()

func collect_dried_meat(amount: int = 1) -> void:
	if amount > 0 and not _can_carry_item("dried_meat_count", amount):
		player._show_toast(player._tr("toast.bag_full"))
		return
	player.dried_meat_count += amount
	if amount > 0:
		SFX.play_2d(SFX.make_dried_meat_pickup_sound())
	_update_bag_ui()

func craft_arrows() -> void:
	if player.wood_count >= 1 and _can_carry_item("arrow_count", 3):
		player.wood_count -= 1
		var amount := 3
		# Kamp ateşi yanında üretilen oklar bonus verir: ateş mekaniğini ödüllendirir.
		# Doğrudan "fires" grubunu tarar: BaseBuilding modülü şu an devre dışı (bkz. world_gen.gd).
		var tree: SceneTree = player.get_tree()
		if tree:
			for n in GroupCache.nodes_in_group(tree, "fires", 0.3):
				if n is Node3D and player.global_position.distance_to(n.global_position) <= 12.0:
					amount = 5
					break
			if amount == 5:
				player._show_toast(player._tr("toast.arrow_bonus"), Color(1.0, 0.75, 0.35))
		player.arrow_count += amount
		_update_bag_ui()
		SFX.play_2d(SFX.make_craft_sound())
	elif player.wood_count >= 1:
		player._show_toast(player._tr("toast.bag_full"))

func collect_arrow_reward(amount: int = 1) -> bool:
	if amount > 0 and not _can_carry_item("arrow_count", amount):
		player._show_toast(player._tr("toast.bag_full"))
		return false
	player.arrow_count += amount
	if amount > 0:
		SFX.play_2d(SFX.make_arrow_pickup_sound())
	_update_bag_ui()
	return true

# --- Savaş zanaati: kılıç, zırh takımı ve özel oklar ---

## Yakın dövüş kılıcı üretir (odun kabza + bolt demiri).
func craft_sword() -> void:
	if player.has_sword:
		player._show_toast(player._tr("toast.sword_owned"))
		return
	if player.wood_count < 2 or player.bolt_count < 3:
		player._show_toast(player._tr("toast.not_enough"))
		return
	player.wood_count -= 2
	player.bolt_count -= 3
	player.has_sword = true
	SFX.play_2d(SFX.make_craft_sound())
	player._show_toast(player._tr("toast.sword_crafted"), Color(1.0, 0.9, 0.55))
	if player.hud:
		player.hud.flash_screen(Color(1.0, 0.9, 0.55), 0.2, 0.4)
	player._update_bag_ui()

## Zırh takımı üretir/kuşanır (1 = deri, 2 = demir).
func craft_armor_set(set_id: int) -> void:
	if set_id == 1:
		if player.meat_count < 2 or player.wood_count < 1:
			player._show_toast(player._tr("toast.not_enough"))
			return
		player.meat_count -= 2
		player.wood_count -= 1
		player.set_armor_set(1, 1)
	elif set_id == 2:
		if player.bolt_count < 5 or player.wood_count < 2:
			player._show_toast(player._tr("toast.not_enough"))
			return
		player.bolt_count -= 5
		player.wood_count -= 2
		player.set_armor_set(2, 2)
	else:
		return
	player.armor_durability = player.ARMOR_MAX_DURABILITY
	SFX.play_2d(SFX.make_craft_sound())
	player._show_toast(player._tr("toast.armor_crafted") % player.survival.armor_set_name(),
		Color(0.75, 0.85, 1.0))
	player._update_bag_ui()

## Özel ok üretir: kind 1 ateş, 2 zehir, 3 patlayıcı.
func craft_special_arrows(kind: int, amount: int) -> void:
	var var_name := str(WeaponSystem.AMMO_VARS[clampi(kind, 0, 3)])
	if not _can_carry_item(var_name, amount):
		player._show_toast(player._tr("toast.bag_full"))
		return
	var ok := true
	match kind:
		1:
			if player.wood_count >= 1 and player.bolt_count >= 1:
				player.wood_count -= 1
				player.bolt_count -= 1
			else:
				ok = false
		2:
			if player.wood_count >= 1 and player.venom_count >= 1:
				player.wood_count -= 1
				player.venom_count -= 1
			else:
				ok = false
		3:
			if player.wood_count >= 2 and player.venom_count >= 1 and player.bolt_count >= 2:
				player.wood_count -= 2
				player.venom_count -= 1
				player.bolt_count -= 2
			else:
				ok = false
		_:
			ok = false
	if not ok:
		player._show_toast(player._tr("toast.not_enough"))
		return
	player.set(var_name, int(player.get(var_name)) + amount)
	# Üretilen türü hemen seç: oyuncu yeni oyuncağını kullanabilsin.
	player.ammo_type = kind
	player.weapon_mode = 2 if player.weapon_mode != 2 else player.weapon_mode
	SFX.play_2d(SFX.make_craft_sound())
	var ammo_msg: String = player._tr("ammo.selected") % [player.weapons.ammo_name(kind), int(player.get(var_name))]
	player._show_toast(ammo_msg, player.weapons.ammo_color(kind))
	player._update_bag_ui()

func collect_bolt_reward(amount: int = 1) -> bool:
	if amount > 0 and not _can_carry_item("bolt_count", amount):
		player._show_toast(player._tr("toast.bag_full"))
		return false
	player.bolt_count += amount
	if amount > 0:
		SFX.play_2d(SFX.make_arrow_pickup_sound())
	_update_bag_ui()
	return true

# Dünyadan geri alınan eşya (dropped_item): sığdığı kadar çantaya ekler,
# eklenen adedi döner. Görev sayacı (_report_event) burada çağrılmaz;
# eşya zaten ilk toplandığında sayılmıştır.
func add_item(var_name: String, amount: int) -> int:
	var added := 0
	while added < amount and _can_carry_item(var_name, 1):
		player.set(var_name, int(player.get(var_name)) + 1)
		added += 1
	if added <= 0:
		player._show_toast(player._tr("toast.bag_full"))
		return 0
	if var_name == "meat_count":
		var gh := _game_hours()
		for i in added:
			player.meat_spoil_queue.append(gh + player.MEAT_SPOIL_HOURS)
		SFX.play_2d(SFX.make_meat_pickup_sound())
	elif var_name == "cooked_meat_count":
		SFX.play_2d(SFX.make_cooked_meat_pickup_sound())
	elif var_name == "dried_meat_count":
		SFX.play_2d(SFX.make_dried_meat_pickup_sound())
	elif var_name == "fruit_count":
		SFX.play_2d(SFX.make_fruit_pickup_sound())
	elif var_name == "apple_count":
		SFX.play_2d(SFX.make_apple_pickup_sound())
	elif var_name == "wood_count":
		SFX.play_2d(SFX.make_wood_pickup_sound())
	elif var_name == "arrow_count" or var_name == "bolt_count":
		SFX.play_2d(SFX.make_arrow_pickup_sound())
	elif var_name == "potato_count":
		SFX.play_2d(SFX.make_potato_pickup_sound())
	elif var_name == "corn_count":
		SFX.play_2d(SFX.make_corn_pickup_sound())
	elif var_name == "venom_count":
		SFX.play_2d(SFX.make_poison_pickup_sound())
	else:
		SFX.play_2d(SFX.make_pickup_sound())
	_update_bag_ui()
	return added

func craft_dried_meat() -> void:
	if player.meat_count >= 2 and _can_carry_item("dried_meat_count", 1):
		player.meat_count -= 2
		player.dried_meat_count += 1
		_update_bag_ui()
		SFX.play_2d(SFX.make_craft_sound())
	elif player.meat_count >= 2:
		player._show_toast(player._tr("toast.bag_full"))

func cook_potato_meal() -> void:
	# Patates + mısır = sıcak yemek
	if player.potato_count >= 1 and player.corn_count >= 1 and _can_carry_item("meal_count", 1):
		player.potato_count -= 1
		player.corn_count -= 1
		player.meal_count += 1
		_update_bag_ui()
		SFX.play_2d(SFX.make_craft_sound())
	elif player.potato_count >= 1 and player.corn_count >= 1:
		player._show_toast(player._tr("toast.bag_full"))

func cook_corn_meal() -> void:
	# Sadece mısırdan yemek
	if player.corn_count >= 2 and _can_carry_item("meal_count", 1):
		player.corn_count -= 2
		player.meal_count += 1
		_update_bag_ui()
		SFX.play_2d(SFX.make_craft_sound())
	elif player.corn_count >= 2:
		player._show_toast(player._tr("toast.bag_full"))

func craft_tonic() -> void:
	# 2 meyve -> 1 şifa iksiri
	if player.fruit_count >= 2 and _can_carry_item("tonic_count", 1):
		player.fruit_count -= 2
		player.tonic_count += 1
		_update_bag_ui()
		SFX.play_2d(SFX.make_craft_sound())
	elif player.fruit_count >= 2:
		player._show_toast(player._tr("toast.bag_full"))

func craft_spice() -> void:
	# 1 mısır + 1 meyve -> 1 ada baharatı
	if player.corn_count >= 1 and player.fruit_count >= 1 and _can_carry_item("spice_count", 1):
		player.corn_count -= 1
		player.fruit_count -= 1
		player.spice_count += 1
		_update_bag_ui()
		SFX.play_2d(SFX.make_craft_sound())
	elif player.corn_count >= 1 and player.fruit_count >= 1:
		player._show_toast(player._tr("toast.bag_full"))

func craft_flashlight() -> void:
	# 2 odun + 2 bolt -> 1 cep feneri (dayanıklı araç, L ile aç/kapat)
	if player.flashlight_count >= 1:
		player._show_toast(player._tr("craft.have_one"))
		return
	if player.wood_count >= 2 and player.bolt_count >= 2 and _can_carry_item("flashlight_count", 1):
		player.wood_count -= 2
		player.bolt_count -= 2
		player.flashlight_count += 1
		_update_bag_ui()
		SFX.play_2d(SFX.make_craft_sound())
	elif player.wood_count >= 2 and player.bolt_count >= 2:
		player._show_toast(player._tr("toast.bag_full"))

func heal_with_meat() -> void:
	if player.meat_count <= 0:
		return
	collect_meat(-1)
	player._apply_heal(25.0)
	SFX.play_2d(SFX.make_eat_sound())
