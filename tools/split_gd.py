#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""GDScript dosyasini fonksiyon bazli modullere bolen donusturucu.

Kullanim: python tools/split_gd.py <config.py>
Config python dosyasi EXEC ile calistirilir; icinde CONFIG dict olmali.
"""
import re, sys, io

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

# ---------------------------------------------------------------- maskeler

def mask_line(line: str) -> str:
    """Satirdaki string ve yorumlari boslukla maskeler (newline korunur)."""
    out = []
    i, n = 0, len(line)
    while i < n:
        c = line[i]
        if c == '#':
            out.append(' ' * (n - i)); break
        if c == '"':
            # """ multiline? satir bazli maskeleme; uc-tirnak icinde her sey maskeli
            if line.startswith('"""', i):
                # kapanisi ayni satirda ara
                j = line.find('"""', i + 3)
                if j == -1:
                    out.append(' ' * (n - i)); break
                out.append(' ' * (j + 3 - i)); i = j + 3; continue
            j = i + 1
            while j < n:
                if line[j] == '\\': j += 2; continue
                if line[j] == '"': break
                j += 1
            out.append(' ' * (min(j + 1, n) - i)); i = min(j + 1, n); continue
        out.append(c); i += 1
    return ''.join(out)

def mask_src(lines):
    # Cok satirli """ stringleri dosya capinda maskele
    masked = []
    in_triple = False
    for line in lines:
        m = mask_line(line)
        # mask_line tek satirlik triple'i de maskeler; dosya capinda durum takibi:
        # Satirda cift sayida """ varsa toggle et
        cnt = line.count('"""')
        if in_triple:
            if cnt % 2 == 1:
                in_triple = False
                masked.append(' ' * len(line))
            else:
                masked.append(' ' * len(line))
            continue
        if cnt % 2 == 1:
            in_triple = True
            masked.append(m)
            continue
        masked.append(m)
    return masked

# ---------------------------------------------------------------- parser

DECL_RE = re.compile(r'^(?:(static)\s+)?(func|var|const|signal|enum|class)\b')
DECOR_RE = re.compile(r'^@')
HEADER_RE = re.compile(r'^(extends|class_name|@tool|@icon|@abstract|@experimental|#|$)')

def is_glue(masked_line: str) -> bool:
    return masked_line.strip() == ''

def parse_members(lines):
    """Dosyayi member listesine ayirir. Her member: dict(name,kind,static,start,end,lead_start,lines)."""
    masked = mask_src(lines)
    n = len(lines)
    # decl start satirlari
    decl_starts = []
    for i, m in enumerate(masked):
        if m == m.lstrip():  # col-0
            if DECL_RE.match(m):
                decl_starts.append(i)
            elif DECOR_RE.match(m):
                # decorator: ayni satirda decl varsa decl; yoksa glue say (sonraki member'a baglanir)
                rest = m.lstrip('@').strip()
                if DECL_RE.match(rest) or re.match(r'^\w+\s+\w', rest):
                    # @export var x / @export_tool vs: icerikte var/func varsa decl
                    if re.search(r'\b(var|func|const|signal)\b', rest):
                        decl_starts.append(i)
    decl_starts = sorted(set(decl_starts))
    # header: ilk decl oncesi
    first_decl = decl_starts[0] if decl_starts else n
    members = []
    for idx, s in enumerate(decl_starts):
        e = decl_starts[idx + 1] if idx + 1 < len(decl_starts) else n
        # sondaki glue'u kirp (masked bos satirlar)
        body_end = e
        while body_end > s and is_glue(masked[body_end - 1]):
            body_end -= 1
        # baslangic: onceki member'in bitisinden sonraki glue blogunu lead olarak al
        prev_end = members[-1]['end'] if members else first_decl
        lead = s
        while lead > prev_end and is_glue(masked[lead - 1]):
            lead -= 1
        # name/kind cikar
        text = masked[s]
        dm = DECL_RE.match(text)
        if not dm:
            # decorator satiri -> gercek decl sonraki satirda olabilir; bul
            j = s
            while j < e and not DECL_RE.match(masked[j]):
                j += 1
            dm = DECL_RE.match(masked[j]) if j < e else None
            s_decl = j
        else:
            s_decl = s
        kind = name = None
        static = False
        dm = DECL_RE.match(text)
        if dm:
            static = bool(dm.group(1))
            kind = dm.group(2)
            rest = text[dm.end():]
            nm = re.match(r'\s*([A-Za-z_]\w*)', rest)
            if nm: name = nm.group(1)
            elif kind == 'enum': name = f'enum@{s+1}'
            elif kind == 'class':
                cm = re.search(r'class\s+([A-Za-z_]\w*)', text)
                name = cm.group(1) if cm else f'class@{s+1}'
        else:
            # @export var x gibi decorator'lu decl
            dm2 = re.search(r'\b(var|const|signal|func|enum|class)\s+([A-Za-z_]\w*)', text)
            if dm2:
                kind, name = dm2.group(1), dm2.group(2)
        members.append(dict(kind=kind, name=name, static=static,
                            decl_line=s, decl_text=lines[s],
                            start=lead, end=body_end,
                            body_start=s_decl))
    return members, masked, first_decl

def member_names(members):
    out = {}
    for m in members:
        if m['name'] and m['kind']:
            out[m['name']] = m['kind']
    return out

# ---------------------------------------------------------------- fonk util

KEYWORDS = set('''and as assert await breakpoint class class_name const continue
elif else enum extends for func if in is match not or pass preload return self
signal static super trait var void when while true false null PI TAU INF NAN'''.split())

GLOBALS = set('''print prints printerr print_rich print_debug push_error push_warning
assert breakpointer is_instance_valid typeof type_exists str String int float bool
StringName NodePath Range Color Color8 Rect2 Rect2i Transform2D Transform3D Basis
Quaternion Plane AABB Projection RID Callable Signal Dictionary Array
PackedByteArray PackedInt32Array PackedInt64Array PackedFloat32Array
PackedFloat64Array PackedStringArray PackedVector2Array PackedVector3Array
PackedColorArray Image ImageTexture ImageFont Texture2D Texture3D Curve Curve2D
Curve3D Gradient Noise FastNoiseLite RandomNumberGenerator Input InputEvent
InputEventKey InputEventMouse InputEventMouseButton InputEventMouseMotion
InputEventAction InputEventJoypadButton InputEventJoypadMotion InputEventScreen
Key Keycode MouseButton JoyButton JoyAxis OS Engine EngineDebugger ProjectSettings
DisplayServer RenderingServer PhysicsServer2D PhysicsServer3D PhysicsServer
PhysicsDirectBodyState2D PhysicsDirectBodyState3D PhysicsDirectSpaceState2D
PhysicsDirectSpaceState3D PhysicsPointQueryParameters2D PhysicsPointQueryParameters3D
PhysicsRayQueryParameters2D PhysicsRayQueryParameters3D PhysicsShapeQueryParameters2D
PhysicsShapeQueryParameters3D Time ResourceLoader ResourceSaver Resource ClassDB
JSON JSONParseResult ConfigFile FileAccess DirAccess HTTPRequest TCPServer
TCPServer? TCPSocket UDPServer UDPSocket StreamPeerTCP StreamPeerUDP PacketPeerUDP
ENetConnection ENetPacketPeer PacketPeerDTLS PacketPeerStream PacketPeerExtension
AudioServer AudioStream AudioStreamPlayer AudioStreamPlayer2D AudioStreamPlayer3D
AudioStreamWAV AudioStreamMP3 AudioStreamOggVorbis AudioStreamPolyphonic
AudioEffect AudioEffectReverb AudioListener2D AudioListener3D
SceneTree MainLoop Window Viewport SubViewport WorldEnvironment
ReflectionProbe CameraAttributesPractical CameraAttributesPhysical Compositor
BackBufferCopy VisibleOnScreenEnabler2D VisibleOnScreenEnabler3D VisibleOnScreenNotifier2D
VisibleOnScreenNotifier3D Decal FogVolume GPUParticles2D GPUParticles3D
CPUParticles2D CPUParticles3D CollisionShape2D CollisionShape3D CollisionPolygon2D
CollisionPolygon3D ConcavePolygonShape2D ConcavePolygonShape3D ConvexPolygonShape2D
ConvexPolygonShape3D BoxShape3D SphereShape3D CapsuleShape3D CylinderShape3D
CylinderShape2D BoxShape2D CircleShape2D RectangleShape2D SegmentShape2D
SeparationRayShape2D SeparationRayShape3D WorldBoundaryShape2D WorldBoundaryShape3D
HeightMapShape3D GridMap MultiMesh MultiMeshInstance2D MultiMeshInstance3D
Sprite2D Sprite3D AnimatedSprite2D AnimatedSprite3D TextureRect NinePatchRect
NinePatchRect TextureProgressBar TextureButton NinePatchButton NinePatchTexture
Label Label3D RichTextLabel LineEdit TextEdit Button BaseButton CheckBox
CheckButton OptionButton MenuButton ColorPickerButton MenuBar PopupMenu PopupPanel
AcceptDialog ConfirmationDialog FileDialog Popup ColorPicker PopupMenu?
Panel PanelContainer ScrollContainer TabContainer HBoxContainer VBoxContainer
GridContainer MarginContainer CenterContainer AspectRatioContainer
SplitContainer HSplitContainer VSplitContainer HFlowContainer VFlowContainer
ProgressBar HSlider VSlider HScrollBar VScrollBar ScrollBar Range Timer
AnimationPlayer AnimationTree AnimationNode Animation Skeleton2D Skeleton3D
BoneAttachment3D BoneAttachment2D Marker2D Marker3D Path2D Path3D
PathFollow2D PathFollow3D NavigationAgent2D NavigationAgent3D NavigationRegion2D
NavigationRegion3D NavigationMesh NavigationLink2D NavigationLink3D Parallax2D
ParallaxLayer Camera2D Camera3D SpringArm3D RayCast2D RayCast3D ShapeCast2D
ShapeCast3D CSGBox3D CSGSphere3D CSGCylinder3D CSGPolygon3D CSGTorus3D
CSGPrimitive3D GLTFDocument GLTFSkin GLTFState GLTFTexture GLTFNode
EditorInterface EditorPlugin EditorInspector EditorSettings EditorUndoRedoManager
EditorFileSystem EditorFileSystemDirectory EditorResourcePreview
EditorResourcePreviewGenerator EditorSceneFormatImporter EditorScenePostImport
EditorScenePostImportPlugin EditorExportPlatform EditorExportPlugin EditorHelp
Script ScriptExtension PlaceholderTexture2D PlaceholderTexture3D PlaceholderMesh
PrimitiveMesh ArrayMesh BoxMesh SphereMesh CapsuleMesh CylinderMesh PrismMesh
TorusMesh TubeTrailMesh ImmediateMesh QuadMesh PlaneMesh RibbonTrailMesh
StandardMaterial3D StandardMaterial2D ShaderMaterial Shader ShaderInclude
ShaderGlobals CodeEdit CodeHighlighter SyntaxHighlighter TextDocument
TextLine TextServer Font FontFile FontVariation SystemFont Theme ThemeDB
StyleBox StyleBoxFlat StyleBoxTexture StyleBoxLine TranslationServer
Translation TranslationDomain Locale OS? WorkerThreadPool Mutex Semaphore
ResourceFormatLoader ResourceFormatSaver EditorSettings?
Vector2i Vector3i Vector4i Vector2 Vector3 Vector4 Quaternion?
 deg_to_rad rad_to_deg wrapf wrapi floori ceili roundi absf absi signf signi
minf min mini maxf maxi clampf clampi clamp remap lerpf lerp move_toward
smoothstep step_decimals stepify pow sqrt sin cos tan asin acos atan atan2
sinh cosh tanh asinh acosh atanh exp log log10 is_nan is_inf is_equal_approx
is_zero_approx is_finite fmod fposmod randf randf_range randi randi_range
randfn seed shuffle bytes_to_var var_to_bytes var_to_str str_to_var
typeof type_exists instance_from_id instance_to_id funcref weakref
convert ord char len range print_stack? hash str_to_var?
hash sha256 md5 var_to_bytes_with_objects bytes_to_var_with_objects
load preload instantiate instantiate_placeholder pack unpack push_error
push_warning error_string OK FAILED ERR_*? HORIZONTAL VERTICAL FILL EXPAND?
MOUSE_BUTTON_LEFT etc? (enumlar global degil ama MouseButton.* kullaniliyor)
true false null
'''.split())

# Node/Object uzerindeki metodlar: helper RefCounted oldugundan bare cagrilar gen'e gider
NODE_METHODS = set('''get set call callv call_deferred has_method get_method_list
get_property_list get_indexed set_indexed get_indexed_node_path set_indexed_node_path
connect disconnect is_connected emit_signal has_signal get_signal_list
add_user_signal notification is_class set_script get_script set_meta get_meta
has_meta remove_meta get_meta_list to_string free tr tr_n set_message_translation
get_message_translation set_block_signals is_blocking_signals
add_child add_children remove_child move_child get_child get_children
get_child_count find_child find_children has_node get_node get_node_or_null
get_path get_path_to is_ancestor_of is_greater_than owner add_to_group
remove_from_group is_in_group get_groups set_process set_physics_process
set_process_input set_process_unhandled_input set_process_unhandled_key_input
set_process_shortcut_input is_processing is_physics_processing can_process
create_tween get_tree get_multiplayer get_window get_viewport get_last_exclusive_window
propagate_notification request_ready is_node_ready is_inside_tree
is_part_of_edited_scene print_tree print_orphan_nodes queue_free queue_sort
look_at to_global to_local rotate rotate_object_local translate
translate_object_local rotate_y rotate_x rotate_z basis_x basis_y basis_z
basis determinant get_world_3d show hide is_visible_in_tree queue_redraw
update_configuration_warnings set_notify_transform? move_and_slide move_and_collide
is_on_floor is_on_ceiling is_on_wall get_floor_normal get_real_velocity
get_velocity get_slide_collision_count get_slide_collision apply_floor_snap
floor_snap? test_move test_move_only get_floor_angle get_wall_normal
get_slide_collision? get_platform_angular_velocity get_platform_velocity
set_collision_mask_value? collision_layer? '''.split())

NODE_PROPS = set('''position global_position rotation global_rotation scale
global_scale transform global_transform visible top_level name unique_name_in_owner
owner process_mode process_priority process_physics_priority physics_interpolation_mode
automatic_translation_modifiers? velocity floor_snap_length floor_max_angle
floor_constant_speed floor_stop_on_slope floor_block_on_wall safe_margin
platform_on_leave motion_mode up_direction slide_on_ceiling max_slides
wall_min_slide_angle platform_floor_layers platform_wall_layers
visibility_range_begin visibility_range_end visibility_range_fade_mode
cast_shadow transparency gi_mode layers sorting_offset material_override
material_overlay? extra_cull_margin? '''.split())

ENGINE_ALL = NODE_METHODS | NODE_PROPS

IDENT_RE = re.compile(r'[A-Za-z_]\w*')

def collect_locals(body_masked: str, params: list) -> set:
    loc = set(params)
    for m in re.finditer(r'\bvar\s+([A-Za-z_]\w*)', body_masked):
        loc.add(m.group(1))
    for m in re.finditer(r'\bfor\s+([A-Za-z_]\w*)\s*(?:in|:)', body_masked):
        loc.add(m.group(1))
    # lambda parametreleri: func(a, b) ->
    for m in re.finditer(r'\bfunc\s*\(([^)]*)\)', body_masked):
        for p in split_params(m.group(1)):
            nm = param_name(p)
            if nm: loc.add(nm)
    # for x, y in? gdscript tek degisken; match icinde var? atla
    return loc

def split_params(s: str):
    parts, depth, cur = [], 0, ''
    for ch in s:
        if ch in '([{': depth += 1
        elif ch in ')]}': depth -= 1
        if ch == ',' and depth == 0:
            parts.append(cur); cur = ''
        else:
            cur += ch
    if cur.strip(): parts.append(cur)
    return parts

def param_name(p: str):
    m = re.match(r'\s*([A-Za-z_]\w*)', p.strip())
    return m.group(1) if m else None

def func_signature(masked_lines, start, end):
    """func decl satir(lar)indan (params_text, param_names, ret, is_void) cikar."""
    # decl birkac satir surebilir
    text = ''
    i = start
    while i < end:
        text += masked_lines[i] + '\n'
        # parantez dengesi ve ':' ile bitis kontrolu
        if text.count('(') <= text.count(')') and re.search(r'\)\s*(?:->\s*[^{:]+)?:\s*$', text):
            break
        i += 1
    m = re.search(r'\((.*)\)\s*(?:->\s*([^:]+))?\s*:\s*$', text, re.S)
    if not m:
        return '', [], '', False
    params_raw = m.group(1)
    ret = (m.group(2) or '').strip()
    parts = split_params(params_raw)
    names = [param_name(p) for p in parts]
    names = [x for x in names if x]
    return params_raw, names, ret, (ret == 'void' or ret == '')

# ---------------------------------------------------------------- rewrite

def rewrite_body(body_lines, masked_body, locals_, gen_members, gen_kinds,
                 module_funcs, host, module_extra):
    """masked_body uzerinde identifier rewrite; orijinal satirlara uygula."""
    repl = []  # (start,end,newtext) masked_body uzerinde offset
    for m in IDENT_RE.finditer(masked_body):
        tok = m.group(0)
        s, e = m.span()
        # oncesi '.' ise atla (member erisimi)
        j = s - 1
        while j >= 0 and masked_body[j] in ' \t':
            j -= 1
        if j >= 0 and masked_body[j] == '.':
            continue
        # sonrasi '(' mi? (cagri) vs deger
        k = e
        while k < len(masked_body) and masked_body[k] in ' \t\n':
            k += 1
        is_call = k < len(masked_body) and masked_body[k] == '('
        if tok in KEYWORDS or tok in locals_ or tok in module_funcs or tok in module_extra:
            continue
        if tok == 'self':
            repl.append((s, e, host)); continue
        if tok in gen_members:
            kind = gen_kinds.get(tok, 'var')
            if kind == 'func' and not is_call:
                repl.append((s, e, f'Callable({host}, "{tok}")'))
            else:
                repl.append((s, e, f'{host}.{tok}'))
            continue
        if tok in ENGINE_ALL:
            repl.append((s, e, f'{host}.{tok}'))
            continue
        # global/builtin -> oldugu gibi
    # uygula ( sondan basa )
    out = masked_body
    # Dikkat: masked_body uzerindeki repl'leri ORIJINAL metne degil,
    # orijinale karsilik masked üzerinden pozisyonlari kullanacagiz.
    return repl

def apply_repl_to_original(orig: str, masked: str, repl):
    """orig icinde masked ile ayni pozisyonlarda repl uygula."""
    # repl masked uzerindeki offset'ler; orig ayni uzunlukta (maskeler korur)
    res = orig
    for s, e, t in sorted(repl, key=lambda r: -r[0]):
        res = res[:s] + t + res[e:]
    return res

# ---------------------------------------------------------------- ana akis

def run(cfg):
    src_path = cfg['src']
    host = cfg['host']
    out_dir = cfg['out_dir']
    modules = cfg['modules']  # {modkey: {'file','class','tool','funcs':[...]}}
    module_order = cfg.get('module_order', list(modules.keys()))

    lines = open(src_path, encoding='utf-8').read().split('\n')
    members, masked, first_decl = parse_members(lines)
    gnames = member_names(members)
    gkinds = {m['name']: m['kind'] for m in members if m['name']}
    func_members = {m['name']: m for m in members if m['kind'] == 'func'}

    # func -> module eslesmesi
    f2mod = {}
    for mk, mc in modules.items():
        for f in mc['funcs']:
            f2mod[f] = mk

    # her func icin tam imza metni (orijinal, cok satirli olabilir)
    sig_raw = {}
    for m in members:
        if m['kind'] != 'func':
            continue
        # masked uzerinden imza sonunu bul
        acc = ''
        j = m['decl_line']
        sig_end = m['decl_line']
        while j < m['end']:
            acc += masked[j] + '\n'
            sig_end = j
            depth = acc.count('(') - acc.count(')')
            if depth <= 0 and re.search(r'\)\s*(?:->\s*[^:{]+)?\s*:\s*$', acc):
                break
            j += 1
        sig_raw[m['name']] = '\n'.join(lines[m['decl_line']:sig_end + 1]).rstrip()

    missing = [f for f in f2mod if f not in func_members]
    if missing:
        print('UYARI: modullere atanan ama bulunamayan func:', missing)

    # ------------------------------------------------ moduller
    import os
    os.makedirs(out_dir, exist_ok=True)
    for mk in module_order:
        mc = modules[mk]
        mod_funcs = set(mc['funcs'])
        module_extra = set(mc.get('extra_members', [])) | {host, 'MD', 'Models', 'GQ'}
        chunks = []
        for fname in mc['funcs']:
            m = func_members.get(fname)
            if not m: continue
            # govde: decl'den body_end'e (lead haric)
            body_masked = '\n'.join(masked[m['decl_line']:m['end']])
            # signature/paramlar
            params_raw, pnames, ret, is_void = func_signature(
                masked, m['decl_line'], m['end'])
            locals_ = collect_locals(body_masked, pnames)
            orig_body = '\n'.join(lines[m['decl_line']:m['end']])
            repl = rewrite_body(None, body_masked, locals_, gnames, gkinds,
                                mod_funcs, host, module_extra)
            new_body = apply_repl_to_original(orig_body, body_masked, repl)
            # static -> normal
            if m['static']:
                new_body = re.sub(r'^static func', 'func', new_body, count=1)
            chunks.append(new_body)
        header = []
        if mc.get('tool'):
            header.append('@tool')
        header.append(f"class_name {mc['class']}")
        header.append('extends RefCounted')
        header.append('')
        if mc.get('preloads', True):
            header += [
                'const MD := preload("res://scripts/model_detail.gd")',
                'const Models := preload("res://scripts/models.gd")',
                'const GQ := preload("res://scripts/graphics_quality.gd")',
                '']
        header += [f'var {host}', '', f'func _init(g) -> void:', f'\t{host} = g', '']
        content = '\n'.join(header) + '\n\n'.join(c.rstrip('\n') for c in chunks) + '\n'
        path = os.path.join(out_dir, mc['file'])
        open(path, 'w', encoding='utf-8', newline='\n').write(content)
        print(f'{path}: {len(chunks)} fonksiyon')

    # ------------------------------------------------ kaynak
    moved = set(f2mod.keys())
    # cikarilacak member'lar (func'lar)
    remove_spans = []
    for fname in moved:
        m = func_members[fname]
        remove_spans.append((m['start'], m['end']))
    remove_spans.sort()
    # cakisma kontrolu
    for i in range(1, len(remove_spans)):
        if remove_spans[i][0] < remove_spans[i-1][1]:
            print('HATA: span cakismasi', remove_spans[i-1], remove_spans[i])
    out_lines = []
    pos = 0
    for s, e in remove_spans:
        out_lines.extend(lines[pos:s])
        pos = e
    out_lines.extend(lines[pos:])
    text = '\n'.join(out_lines)

    # modül degiskenleri + init (host _ready basi) + wrapper'lar
    mod_vars = []
    init_lines = []
    for mk in module_order:
        mc = modules[mk]
        varname = mc['var']
        mod_vars.append(f'var {varname}: {mc["class"]}')
        init_lines.append(f'\t{varname} = {mc["class"]}.new(self)')

    # _ready basi bul
    ready_idx = None
    for i, l in enumerate(out_lines):
        if re.match(r'^func _ready\s*\(', l):
            ready_idx = i
            break
    if ready_idx is not None:
        out_lines[ready_idx:ready_idx] = mod_vars + ['']
        func_line = ready_idx + len(mod_vars) + 1
        out_lines[func_line + 1:func_line + 1] = init_lines

    # wrapper'lar: tasinan her func icin
    wrappers = ['', '# --- Modullere tasinan fonksiyonlar icin delege (dis API korunur) ---']
    for fname in sorted(moved):
        m = func_members[fname]
        params_raw, pnames, ret, is_void = func_signature(masked, m['decl_line'], m['end'])
        mk = f2mod[fname]
        varname = modules[mk]['var']
        sig = sig_raw.get(fname) or m['decl_text']
        sig = re.sub(r'^static\s+', '', sig)
        callargs = ', '.join(pnames)
        wrappers.append(sig)
        wrappers.append(f'\treturn {varname}.{fname}({callargs})')
    out_lines.extend(wrappers)

    open(src_path, 'w', encoding='utf-8', newline='\n').write('\n'.join(out_lines))
    print(f'{src_path}: {len(moved)} fonksiyon tasindi, {len(wrappers)//3} wrapper eklendi')

if __name__ == '__main__':
    cfg_path = sys.argv[1]
    ns = {}
    exec(open(cfg_path, encoding='utf-8').read(), ns)
    run(ns['CONFIG'])
