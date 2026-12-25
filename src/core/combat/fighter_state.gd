class_name FighterState
extends RefCounted
## Bir savaşçının değişen bütün durumu. Kural nesnesi veya düğüm tutmaz;
## to_array/apply_array ağ yayını, geri sarma ve uzlaşma içindir.

const SADDLE := 0.75

enum Mark { WANTED = 1, SURRENDERED = 2, HELD = 4, BOUND = 8 }
enum Action { FREE, ATTACK, DODGE, BLOCK, PARRY, STAGGER, DOWN, CAST, DRAW, LOOSE, SWAP, GRAB, HOLD, HELD, THROW, RELOAD, CLIMB }

const FIELDS: Array[StringName] = [
	&"id", &"position", &"velocity", &"yaw", &"health", &"stamina", &"poise_taken",
	&"action", &"action_tick", &"action_length", &"attack_index", &"hit_ids",
	&"dodge_direction", &"dodge_chain", &"dodge_chain_ticks", &"exhausted", &"sprinting", &"grounded",
	&"pushed_ticks", &"regen_delay", &"combat_ticks", &"poise_decay_delay", &"stagger_grace",
	&"held_buttons", &"buffered_button", &"buffered_ticks",
	&"kind", &"gear", &"blood_ticks", &"wounds", &"fatigue_ticks", &"channel_tick", &"channel_length",
	&"load", &"drinking", &"line", &"chill", &"heat",
	&"party", &"master", &"essence", &"essence_delay", &"focusing", &"cast_id", &"cast_hold", &"cast_held",
	&"cooldowns", &"effects", &"control_step", &"control_ticks", &"path", &"mastery", &"edges", &"ammo", &"ammo_left",
	&"mark", &"crew", &"grip", &"struggle", &"grip_wait", &"brawl", &"loaded", &"spare_loaded", &"gait", &"footing", &"mount", &"tow", &"haul",
]

var id := 0
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw := 0.0
var health := 0.0
var stamina := 0.0
## Biriken poise hasarı; savaşçının poise değerine ulaşınca sendeler (9.7).
var poise_taken := 0.0
var action := Action.FREE
## Eylemin kaçıncı adımında olduğu; başladığı adımda 0.
var action_tick := 0
var action_length := 0
var attack_index := -1
## Bu saldırının daha önce vurduğu savaşçılar: bir saldırı aynı hedefe bir kez isabet eder.
var hit_ids: PackedInt32Array = []
var dodge_direction := Vector2.ZERO
var dodge_chain := 0
var dodge_chain_ticks := 0
var exhausted := false
var sprinting := false
var grounded := true
## Darbeyle geri kayarken yürüme girdisi işlemez.
var pushed_ticks := 0
var regen_delay := 0
var combat_ticks := 0
var poise_decay_delay := 0
var stagger_grace := 0
var held_buttons := 0
var buffered_button := 0
var buffered_ticks := 0
## FighterDef.KINDS içindeki yeri ve kuşandığı eşyaların Item.code değerleri: görünüm ve FighterDef bunlardan çıkar.
var kind := 0
var gear: PackedInt32Array = [0, 0, 0, 0, 0, 0]
## Yerdeyken kalan kan; 0 ise ölüdür (B9 Düşme ve yara).
var blood_ticks := 0
## BodyZones.Zone sırasıyla bölgesel yaralar, 0..1.
var wounds: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
## Kalan öz yorgunluğu (11.2).
var fatigue_ticks := 0
## Basılı tutularak yapılan işin (yardım, bitirme) ilerlemesi; iş yoksa channel_length 0'dır.
var channel_tick := 0
var channel_length := 0
## Taşınan ağırlığın taşıma kapasitesine oranı (9.17).
var load := 0.0
## İçilen iksirin yavaşlatma derecesi: 0 içmiyor, 1 küçük, 2 büyük (9.18).
var drinking := 0
## Oltası: Fishing.Line (toplu, suda, balık vuruyor).
var line := 0
## Üşüme, 0..1 (B17 Sıcaklık): stamina ve can yenilenmesini düşürür.
var chill := 0.0
## Bunalma, 0..1: sıcağın aynı etkisi.
var heat := 0.0
## Zeminin yürüyüşe bıraktığı pay; çamur ve taze kar düşürür (B17).
var footing := 1.0
## Bindiği binek: Mounts.KEYS sırası + 1; 0 yaya (B17 Binekler).
var mount := 0
## 0 partisiz, eksi sayılar birbirine hiç vurmayan yaratık türleri. Aynı partidekilere hasar dost ateşi çarpanıyla işler (B4).
var party := 0
## Çağrının ya da taretin sahibi; yoksa 0.
var master := 0
## Büyünün harcadığı öz enerjisi (B4).
var essence := 0.0
var essence_delay := 0
## Odaklanıyor: çabuk toparlanır ama savunmasızdır (9.22).
var focusing := false
## Kullanılan AbilityDef.id; eylem CAST değilse 0.
var cast_id := 0
## Darbeyle uzayan kanalizede eylemin duracağı adım; cast_held şimdiye dek uzayan toplam.
var cast_hold := 0
var cast_held := 0
## AbilityBook.Slot sırasıyla kalan bekleme; sonuncusu kuşanılmayan silahın yeteneği.
var cooldowns: PackedInt32Array = [0, 0, 0, 0, 0, 0]
## Effects.Status sırasıyla kalan süre.
var effects := Effects.none()
## Sert kontrolde azalan verim (9.1, 9.2).
var control_step := 0
var control_ticks := 0
## AbilityBook.paths ve masteries sırası; 0 yok.
var path := 0
var mastery := 0
## Gelişimin savaşa etkisi, Edges.Kind sırasıyla.
var edges := Edges.none()
## Yaydaki okun eşya numarası (0 ücretsiz kaba ok) ve çantadaki sayısı.
var ammo := 0
var ammo_left := 0
## Muhafızların gözündeki yeri (B14), Mark bitleri.
var mark := 0
## Başında durduğu kuşatma aracı (SiegeEngine.id); 0 yok. Yürüyemez ve vuramaz (9.60).
var crew := 0
## Boğuştuğu savaşçı; HOLD ve HELD dışında 0 (9.41).
var grip := 0
## Tutulanın kurtulma çabası; 1'de kurtulur (9.42).
var struggle := 0.0
## Tutarken yeniden vurmaya kalan süre.
var grip_wait := 0
## Yakın dövüş becerisinin işleyen seviyesi (9.40).
var brawl := 0
## Eldeki ve yedekteki arbaletin tamamlanan kurma aşaması; kesilse de durur (9.35, 9.36).
var loaded := 0
var spare_loaded := 0
## İzini nasıl bıraktığı, Tracks.Gait (10.8): silerek ya da ters basarak yavaş yürür, koşamaz.
var gait := 0
## Sürüklediği bağlı esir (FighterState.id) ve ceset (WorldObject.id); 0 yok (B9).
var tow := 0
var haul := 0


func to_array() -> Array:
	var values: Array = []
	for field in FIELDS:
		values.append(_own(get(field)))
	return values


func apply_array(values: Array) -> void:
	for i in FIELDS.size():
		set(FIELDS[i], _own(values[i]))


## Dışarıdan görülen hâlinin kopyası: başkasına da yalnızca bunlar gider (NetCodec.OTHERS). Sunucu her adımda herkesi
## böyle kaydeder (CombatHistory); bütün alanları kopyalamak kalabalıkta adımın onda birini yiyordu.
func shadow() -> FighterState:
	var other := FighterState.new()
	cast_shadow(other)
	return other


## shadow'un verilen nesneye yazılanı; daha önce de böyle doldurulmuş olabilir.
func cast_shadow(other: FighterState) -> void:
	other.id = id
	other.position = position
	other.velocity = velocity
	other.yaw = yaw
	other.health = health
	other.action = action
	other.action_tick = action_tick
	other.action_length = action_length
	other.attack_index = attack_index
	other.dodge_direction = dodge_direction
	other.sprinting = sprinting
	other.grounded = grounded
	other.kind = kind
	# Kuşam yerinde değişmez, hep yenisiyle değiştirilir.
	other.gear = gear
	other.blood_ticks = blood_ticks
	other.drinking = drinking
	other.line = line
	other.party = party
	other.master = master
	other.focusing = focusing
	other.cast_id = cast_id
	other.effects = effects.duplicate()
	other.mark = mark
	other.crew = crew
	other.mount = mount


## Adla okumak burada on kat yavaştır. Yeni alan buraya da yazılır.
func copy() -> FighterState:
	var other := FighterState.new()
	other.id = id
	other.position = position
	other.velocity = velocity
	other.yaw = yaw
	other.health = health
	other.stamina = stamina
	other.poise_taken = poise_taken
	other.action = action
	other.action_tick = action_tick
	other.action_length = action_length
	other.attack_index = attack_index
	other.hit_ids = hit_ids.duplicate()
	other.dodge_direction = dodge_direction
	other.dodge_chain = dodge_chain
	other.dodge_chain_ticks = dodge_chain_ticks
	other.exhausted = exhausted
	other.sprinting = sprinting
	other.grounded = grounded
	other.pushed_ticks = pushed_ticks
	other.regen_delay = regen_delay
	other.combat_ticks = combat_ticks
	other.poise_decay_delay = poise_decay_delay
	other.stagger_grace = stagger_grace
	other.held_buttons = held_buttons
	other.buffered_button = buffered_button
	other.buffered_ticks = buffered_ticks
	other.kind = kind
	other.gear = gear.duplicate()
	other.blood_ticks = blood_ticks
	other.wounds = wounds.duplicate()
	other.fatigue_ticks = fatigue_ticks
	other.channel_tick = channel_tick
	other.channel_length = channel_length
	other.load = load
	other.drinking = drinking
	other.line = line
	other.chill = chill
	other.heat = heat
	other.party = party
	other.master = master
	other.essence = essence
	other.essence_delay = essence_delay
	other.focusing = focusing
	other.cast_id = cast_id
	other.cast_hold = cast_hold
	other.cast_held = cast_held
	other.cooldowns = cooldowns.duplicate()
	other.effects = effects.duplicate()
	other.control_step = control_step
	other.control_ticks = control_ticks
	other.path = path
	other.mastery = mastery
	other.edges = edges.duplicate()
	other.ammo = ammo
	other.ammo_left = ammo_left
	other.mark = mark
	other.crew = crew
	other.grip = grip
	other.struggle = struggle
	other.grip_wait = grip_wait
	other.brawl = brawl
	other.loaded = loaded
	other.spare_loaded = spare_loaded
	other.gait = gait
	other.footing = footing
	other.mount = mount
	other.tow = tow
	other.haul = haul
	return other


func start(new_action: Action, length: int) -> void:
	action = new_action
	action_tick = 0
	action_length = length
	attack_index = -1
	hit_ids.clear()
	cast_id = 0
	cast_hold = 0
	cast_held = 0
	grip = 0
	struggle = 0.0
	grip_wait = 0


func in_combat() -> bool:
	return combat_ticks > 0


func is_down() -> bool:
	return action == Action.DOWN


## Kanı bitmiş ya da kanamayan bir varlık düşmüş.
func is_dead() -> bool:
	return is_down() and blood_ticks <= 0


func worst_wound() -> float:
	return Array(wounds).max()


func forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, yaw)


## Binicinin yerden yüksekliği: vuruş bölgeleri göründüğü yerdedir (B2 Fiziksel isabet).
func perch() -> Vector3:
	return Vector3.UP * SADDLE if mount != 0 else Vector3.ZERO


func to_world(local: Vector3) -> Vector3:
	return position + local.rotated(Vector3.UP, yaw)


## Noktanın karakterin baktığı yönle yaptığı yatay açı, [0, PI].
func angle_to_point(point: Vector3) -> float:
	var offset := point - position
	offset.y = 0.0
	return 0.0 if offset.is_zero_approx() else forward().angle_to(offset)


## Diziler başvuruyla taşınır; durumun kopyası kendi dizisini tutmalıdır.
static func _own(value: Variant) -> Variant:
	return value.duplicate() if value is PackedInt32Array or value is PackedFloat32Array else value
