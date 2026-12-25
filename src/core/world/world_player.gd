class_name WorldPlayer
extends RefCounted
## Bir oyuncunun dünyadaki kaydı: envanter, para, ruh bağı. Oyuncu çıkınca da dünyada durur (B1 Dünya modeli).

## Yaptığı işin sonucunu oyuncuya bildiren kısa haberler; metni istemci yazar.
enum Note {
	NO_ROOM, TOO_HEAVY, TOO_POOR, NOT_TRADABLE,
	SOLD, BOUGHT, MERCHANT_BROKE, MERCHANT_FULL,
	CRAFTED, NO_MATERIAL, MAX_QUALITY, UPGRADED, UPGRADE_LOST, REPAIRED, CANNOT_REPAIR,
	LISTED, TOO_MANY_LISTINGS, LISTING_GONE, SALE, ORDERED, RETURNED,
	INSURED, INSURANCE_PAID, INSURANCE_SHORT, INSURANCE_LOW,
	TRADE_ASKED, TRADE_DONE, TRADE_CANCELLED, TRADE_NO_ROOM,
	POTION_WAIT, STARTER_GIVEN, STARTER_HAS_ALL,
	CAMP_PITCHED, CAMP_BAD_GROUND, CAMP_LIMIT, CAMP_ALARM, CAMP_FORCED, CAMP_NOT_EMPTY, CHEST_FULL, CHEST_LOCKED, NO_FUEL, FIRE_FULL,
	PLACE_REACHED, PLACE_RESEARCHED, SECRET_FOUND, FIRST_FOUND,
	DOMAIN_INVITED, DOMAIN_INVITE_SENT, DOMAIN_INVITE_ENDED, DOMAIN_ENTERED, DOMAIN_LEFT, DOMAIN_NONE_FREE, DOMAIN_KEEP,
	LEVEL_UP, SKILL_UP, COMPANION_UP, MASTERY_OPEN, PATH_SET, MASTERY_SET, MASTERY_CLOSED, PREPARING, PREPARE_STOPPED,
	NEEDS_CAP, NO_POINTS, NO_OFFERING, NEEDS_STONE, POINTS_FREED,
	EARNED_AWAY, JOB_POSTED, JOB_LIMIT, JOB_GONE, JOB_TAKEN, JOB_DROPPED, JOB_PAID, JOB_CLAIMED, JOB_REFUSED, JOB_LAPSED, JOB_GUIDED,
	BOUNTY_PLACED, BOUNTY_ON_YOU, BOUNTY_EARNED, PROTECTED, NOT_ENOUGH_PROTECTION, HIRED, DEFENCE_PAID, PROTECTION_ENDED,
	EVIDENCE_KEPT, COMPLAINT_WAITING, COMPLAINT_UPHELD, COMPLAINT_REJECTED, ACCUSED,
	WANTED, NOT_WANTED, SURRENDERED, ARRESTED, ACQUITTED, RELEASED, EXILED, COMPENSATED, WARNED,
	REPORT_TAKEN, REPORT_KNOWN, LIE_CAUGHT, SERVICE_REFUSED,
	GUILD_FOUNDED, NAME_TAKEN, GUILD_INVITED, GUILD_INVITE_SENT, GUILD_JOINED, GUILD_LEFT, GUILD_PAID, NO_RIGHT,
	MOTION_OPEN, MOTION_PASSED, MOTION_FAILED,
	NO_SUCH_GUILD, WAR_NOT_NOW, WAR_ASKED, WAR_RECOGNISED, WAR_BEGUN, WAR_OVER, PEACE_OFFERED, WAR_JOINED, WAR_ACT,
	PACT_OFFERED, PACT_SIGNED, PACT_BROKEN,
	CONTRACT_SENT, CONTRACT_OFFERED, CONTRACT_SIGNED, CONTRACT_GONE, CONTRACT_TOO_LONG, CONTRACT_WRONG_SIDE, CONTRACT_CLAIMED,
	CONTRACT_COUNTED, CONTRACT_DUE, CONTRACT_PAID, CONTRACT_REFUND, CONTRACT_REFUSED, CONTRACT_BROKEN, CONTRACT_OVER,
	CONTRACT_SUED, CONTRACT_JUDGED, DEBT_SET, DEBT_PAID,
	ORDER_ONLY_NEW, ORDER_DELIVERED, ORDER_ARRIVED, MOTTO_SET, MOTTO_WAITING, MOTTO_REFUSED,
	NEEDS_GUILD, BUILD_BAD_GROUND, BUILD_NO_SUPPORT, BUILD_LIMIT, LOCK_BROKEN, UNDER_ATTACK, BUILDING_ON_FIRE,
	BANNER_CLAIMED, BANNER_CONTESTED, BANNER_LOST, BANNER_TAKEN,
	ENGINE_BAD_GROUND, ENGINE_LIMIT, ENGINE_PART, ENGINE_READY, ENGINE_SEIZED, ENGINE_SABOTAGED, ENGINE_TAMPERED,
	ENGINE_TOO_WORN, NO_SIEGE_AMMO, ENGINE_ON_FIRE, WARD_SET, WARD_BROKEN, WARD_NOWHERE,
	## CREW_HIRED'da sözleşmenin dakikası; CREW_OUT_OF_AMMO'da SiegeEngine.Kind.
	CREW_HIRED, CREW_LIMIT, NO_CREW, CREW_TAKES_OVER, CREW_OUT_OF_AMMO, CREW_DIED, CREW_LEFT,
	## WORKER_STOPPED'da Workers.State.
	WORKER_HIRED, WORKER_LIMIT, WORKER_NO_PLACE, WORKER_STOPPED, WORKER_REFUND, WORKER_DIED, WORKER_LEFT,
	SOWN, REAPED, GARDEN_FULL,
	LOADOUT_SAVED, LOADOUT_MISSING, MILESTONE,
	MAP_DRAWN, MAP_COPIED, NO_PARCHMENT, NOTHING_TO_DRAW, JOURNAL_FULL, FOREIGN_MAP,
	## amount: Tracks.read ve Danger._warn bitleri.
	TRACK_READ, DANGER_NEAR, NEEDS_TRAIL_KIT, GAIT_SET, RIG_READY, RIG_BAD_GROUND, RIG_LIMIT,
	PARTY_ASKED, PARTY_ASK_SENT, PARTY_JOINED, PARTY_LEFT, PARTY_FULL, PARTY_OTHER, PARTY_BUSY,
	## GUIDE_HIRED'da kalan borç; GUIDE_ARRIVED'da ödenen | yerin yönü << 24.
	GUIDE_HIRED, GUIDE_ARRIVED, GUIDE_UNSURE, GUIDE_WAITS, GUIDE_LEFT, GUIDE_FLED, GUIDE_DIED, GUIDE_AWAY, GUIDE_NO_WAY, GUIDE_NEWS,
	## LAIR_STATE'te özün yüzdesi; DUNGEON_ENTERED'da kalan dakika (Dungeons).
	LAIR_STATE, DUNGEON_ENTERED, DUNGEON_WEAK, DUNGEON_BUSY, DUNGEON_SPENT, DUNGEON_CLOSED,
	## amount: kişi; FOLK_WARNS'ta kişi | dakika << 16; FOLK_PAID'de para.
	FOLK_BEGS, FOLK_WARNS, FOLK_ENOUGH, FOLK_THANKS, FOLK_PAID, FOLK_AIDED,
	## EVENT_WON ve EVENT_LOST'ta WorldEvents.Kind, EVENT_GIVEN'da yüzde, WORK_STANDS'te RegionLayout.works sırası.
	EVENT_DRAKE, EVENT_RAID, EVENT_RAID_COMES, EVENT_SHORTAGE, EVENT_TOWER, EVENT_WON, EVENT_LOST, EVENT_REWARD, EVENT_PLEDGED, EVENT_GIVEN,
	WORK_STANDS,
	## amount: Mounts.KEYS sırası; ESCORT_HIRED'da dakika.
	MOUNT_BOUGHT, MOUNT_LIMIT, MOUNT_NONE, MOUNT_NOT_NOW, MOUNT_COMES, MOUNT_HURT, MOUNT_HEALED, CARGO_HEAVY,
	WAGON_STABLED, WAGON_NOT_EMPTY, WAGON_NO_WAY, WAGON_ROLLS, WAGON_TAKEN, WAGON_ARRIVED, WAGON_BLOCKED,
	ESCORT_HIRED, ESCORT_LIMIT, ESCORT_DIED, ESCORT_LEFT,
	## amount: rün ya da öz numarası (Imbuement).
	RUNE_CARVED, IMBUE_REFUSED, LEGEND_FOUND, LEGEND_BOUND, LEGEND_MATERIAL_LOST, LEGEND_HURT, LEGEND_GONE, LEGEND_GREW, LEGEND_NOT_SOLD,
	MASTER_REFUSES, MASTER_BUSY, MASTER_TOOK, MASTER_READY,
	## amount: RECIPE_LEVEL'da gereken seviye, WORK_DELIVERED'da ödül, RECIPE_STUDIED'da kalan örnek (Workshops).
	WORK_DELIVERED, WORKSHOP_TRUSTED, RECIPE_LEVEL, RECIPE_UNKNOWN, RECIPE_PLAN, RECIPE_TRUST, RECIPE_LEARNED, RECIPE_STUDIED, RECIPE_KNOWN,
	NEEDS_ROD, FISH_LOST, HIDDEN_FOUND,
	## amount: büyü numarası (Spell), SPELL_LEVEL'da gereken seviye.
	SPELL_SET, SPELL_LEVEL,
	## Ölünce cesette kalan her eşya için bir tane; amount: adet.
	LOST_ITEM,
	CAPTIVE_TAKEN, CAPTIVE_YOU, CAPTIVE_FREED, CAPTIVE_DELIVERED, CAPTIVE_UNWANTED,
	BODY_WHOSE, BODY_AGE, BODY_BLED, BODY_FINISHED, BODY_GAVE_UP, BODY_HEAD, BODY_TORSO, BODY_ARMS, BODY_LEGS, BODY_UNKNOWN,
	SOLDIER_HIRED, SOLDIER_LIMIT, SOLDIER_HOLDS, SOLDIER_FOLLOWS, SOLDIER_NOT_HERE, SOLDIER_DIED, SOLDIER_UNPAID,
	LEASE_TAKEN, LEASE_LIMIT, LEASE_NOT_EMPTY, LEASE_ENDED, LEASE_ALARM, LEASE_BROKEN, LEASE_FORCE_STOPPED, LEASE_UNPAID, LEASE_EVICTED,
	## amount: HomePlan basamağı; Story.steps sırası; bölüm.
	DOMAIN_GROWN, STORY_STEP, STORY_CHAPTER,
	## Hikâyenin mekânı (Dungeons.descend); HALL_ENTERED'da kalan dakika.
	HALL_ENTERED, HALL_SHUT, HALL_BUSY,
}

## İmza sözünün hâli (B12): moderatörü olan sunucuda onay bekler.
enum Motto { NONE, WAITING, ALLOWED, REFUSED }

class Message:
	var note: Note
	var item := 0
	var amount := 0
	## Keşif haberlerinde RegionLayout.places, SKILL_UP'ta SkillBook.all sırası.
	var place := 0


class Parcel:
	## Terminalde bekleyen teslimat (4.1-1).
	var item: Item
	## Bekletildiği yerleşim; yalnızca oranın terminalinden alınır.
	var town := ""
	var ready_tick := 0


## Kalıcı kimlik; boşsa oyuncu kaydedilmez.
var account := ""
## Global profilinin adı (B8); boşsa istatistiği dünyalar arasında birleşmez.
var profile := ""
## Dünyadaki herkesin birbirini tanıdığı kalıcı numara; bağlıyken savaşçı numarası da budur.
var number := 0
## Adı ve görünüşü (B8 Karakter yaratımı); v0.8 ve öncesinin karakterinde, sahibi dönüp seçene dek null.
var sheet: CharacterSheet
var inventory: Inventory
## Ölünce doğacağı RegionLayout.bind_points sırası (11.1).
var bound := 0
var money := 0
## Sigorta fonu: ölümde önce buradan kesilir (B9).
var fund := 0
var parcels: Array[Parcel] = []
var chart: Chart
## Haritaya elle koydukları ve dünyanın gördüğü son hâli (10.5, 10.6). Keşif gibi karaktere bağlıdır, ölümle silinmez.
var ink := MapInk.new()
var growth: Growth
var lore := Lore.new()
## Yaptığı ilk adımlar (FirstSteps.Step bitleri).
var steps := 0
## Kişisel hikâyesi (B18).
var tale := Story.Tale.new()
## Gördüğü en büyük Inner Domain basamağı (HomePlan).
var home_tier := 0
## Inner Domain'deki kişisel depo (B7) ve yerleşim adı -> oradaki deposu (B17 banka).
var vault: Inventory
var depots: Dictionary[String, Inventory] = {}
## Inner Domain'deki ekim yatağı (B7).
var plots: Array[Garden.Plot] = []
## Meslek -> yapılan üretim sayısı (B12 ustalık).
var practice: Dictionary[String, int] = {}
## Üstadın imzasının yanına yazılan söz; sonradan değişse de eski eşyadaki kalır.
var motto := ""
var motto_state := Motto.NONE
## İksir kategorisi -> bekleme bitişi ve tolerans (9.20).
var potion_ready: Dictionary[String, int] = {}
var tolerance: Dictionary[String, float] = {}
var effects: Array[Potions.Effect] = []
## Çevrimdışıyken gelen para (pazar, görev, bounty); dönünce bildirilir.
var income_away := 0
## Dünyadan ayrılırkenki savaşçı durumu; hiç oynamadıysa ya da ölüyken ayrıldıysa null.
var left_as: FighterState
var is_dead_away := false

# Aşağısı yalnızca bağlıyken anlamlıdır.
var respawn_ticks := 0
var held_buttons := 0
var job := Interaction.new()
var drink: Potions.Drink
## Baktığı iş yerinin RegionLayout.stations sırası; yoksa -1.
var open_station := -1
## Baktığı kampın numarası; yoksa 0.
var open_tent := 0
## Başında durulan işçi (Workers); yoksa 0.
var open_worker := 0
## Baktığı yapı parçası (sandık, sancak, atölye); yoksa null.
var open_piece: Piece
## İçinde olduğu oda (arena.rooms: Inner Domain ya da kapalı zindan); dışarıdaysa -1. outside: girdiği yer.
var room := -1
var outside := Vector3.ZERO
var outside_yaw := 0.0
## Alanına davet ettiği oyuncular.
var guests: Dictionary[int, bool] = {}
## İstemciye yeniden gönderilmesi gerekenler.
var is_changed := true
var is_stall_changed := false
var is_trade_changed := false
var is_chart_changed := false
var is_growth_changed := true
var is_ink_changed := true
## Profil ekranı istendi ya da değişti.
var is_profile_changed := false
var is_story_changed := true
## Bir Inner Domain'e girdi; odanın basamağı bildirilir.
var is_home_changed := false
## Unvanı ya da pelerini değişti; herkese yeniden tanıtılır.
var is_sheet_changed := false
## Test dünyasının paneli açtı; kayda girmez.
var has_every_cosmetic := false
## Son seçtiği izler; ekrandakiyle aynıdır, etkileşim buna bakar.
var prints: Array[Tracks.Print] = []
## İzlediği iz ve XP'sini aldığı izler (10.7).
var followed_trail := 0
var read_trails: Dictionary[int, bool] = {}
## Belirtisini sezdiği yuvalar (10.9).
var sensed_nests: Dictionary[int, bool] = {}
## Grubundakiler hakkında bildiği (10.17).
var companions: Dictionary[int, Parties.Companion] = {}
## Okumak istediği harita; içeriği gönderilince null.
var reading: MapSheet
## Açık arazide hazırlanan dizilim (9.16): (sınıf, mastery); yoksa x -1.
var preparing := Vector2i(-1, 0)
var messages: Array[Message] = []


func tell(note: Note, item: ItemDef = null, amount: int = 0) -> void:
	var message := Message.new()
	message.note = note
	message.item = item.id if item else 0
	message.amount = amount
	messages.append(message)


func tell_place(note: Note, place: int, xp: int) -> void:
	tell(note, null, xp)
	messages[-1].place = place


func pay(price: int) -> bool:
	if price > money:
		return false
	money -= price
	is_changed = true
	return true
