# player.gd bolme konfigurasyonu

def M(cls, var, file, tool, funcs):
    return {'class': cls, 'var': var, 'file': file, 'tool': tool,
            'preloads': True, 'funcs': funcs}

CONFIG = {
    'src': 'scripts/player.gd',
    'host': 'player',
    'out_dir': 'scripts/player',
    'module_order': ['weapon_system', 'item_inventory', 'player_interaction'],
    'modules': {
        'weapon_system': M('WeaponSystem', 'weapons', 'weapon_system.gd', False, [
            '_weapon_name', '_sync_weapon_view', '_apply_recoil',
            '_show_hit_marker', '_show_muzzle_flash', '_show_damage_number',
            '_set_weapon_mode', '_npc_aim_score', '_pick_aimed_npc',
            '_shoot', '_pickup_stuck_arrows', '_stick_arrow_to_body',
            'virtual_fire_down', 'virtual_fire_up', '_virtual_secondary',
        ]),
        'item_inventory': M('PlayerInventory', 'inventory', 'player_inventory.gd', False, [
            '_bag_load', '_update_bag_ui', '_can_carry',
            'hotbar_slot_for', 'assign_hotbar', '_hotbar_var_for_slot',
            '_use_item_var', '_use_hotbar_slot', '_quick_use_food',
            '_update_hotbar', '_report_event', '_bag_full',
            '_collect_arena_reward',
            'collect_fruit', 'collect_apple', 'eat_fruit', 'eat_food',
            '_add_hunger', 'collect_meat', '_game_hours', 'tick_meat_spoil',
            'collect_wood', 'collect_cooked_meat', 'collect_dried_meat',
            'craft_arrows', 'collect_arrow_reward', 'craft_dried_meat',
            'cook_potato_meal', 'cook_corn_meal', 'heal_with_meat',
        ]),
        'player_interaction': M('PlayerInteraction', 'interaction', 'player_interaction.gd', False, [
            '_interact_hint_text', '_find_prompt_target', '_try_interact',
            '_near_drinkable_water', 'drink',
            '_try_grab_drone', '_try_grab', '_release_grab', '_holding_ball',
            '_get_aim_target', '_throw_ball', '_update_grab',
        ]),
    },
}
