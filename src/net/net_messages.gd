class_name NetMessages
extends RefCounted
## Sunucu ile istemci arasında gidip gelen iletilerin içeriği. Baytlara NetCodec çevirir.

## IN_USE: bu kimlikle bağlı ve konuşan başka bir istemci var. SLOW: karakter yaratımı çok uzadı.
## PASSWORD: sunucunun parolası eksik ya da yanlış.
enum Reject { VERSION, FULL, IN_USE, SLOW, PASSWORD }
## Ad ve parolayla ya da kodla giriş neden olmadı. WAIT: çok yanlış deneme. REVOKED: kod yenilenmiş, bu eskisi.
enum LoginProblem { WRONG, WAIT, REVOKED, BUSY }
## Oyundaki oyuncunun hesabıyla ilgili isteği. CONFIRM: yeni kod saklandı, eskileri silinebilir.
enum Secure { PASSWORD, RENEW, CONFIRM }
## NEW_KEY: saklanması gereken yeni anahtar; RENEWED: eskileri artık geçersiz.
enum Secured { PASSWORD_SET, BAD_PASSWORD, BUSY, NEW_KEY, RENEWED }

## İstemcinin tek adımlık girdisi ve o adımda rakipleri hangi sunucu adımında gördüğü.
class Command:
	var number := 0
	var seen_tick := 0.0
	var input := CombatInput.new()


class InputBatch:
	## İstemcinin aldığı son olay; sunucu yalnızca sonrakileri yineler.
	var last_event := 0
	var commands: Array[Command] = []


class Welcome:
	var id := 0
	var tick := 0
	var last_event := 0
	var map := RegionLayouts.Map.TRAINING
	## Tek bölgeli haritanın RiskZones.KEYS sırası.
	var zone := 0
	## Günün saati, Climate.day.
	var day := 0.0
	## Takvim ve hava: istemci gerisini kendisi hesaplar (Climate).
	var days := 0
	var weather_seed := 0
	var held_weather := Climate.FREE
	## Kopunca aynı karaktere dönmek için.
	var token: PackedByteArray


class NumberedEvent:
	var number := 0
	var tick := 0
	var event: CombatEvent


class Crowd:
	## Sunucuda: others ve held'in yazılmış hâli (Broadcast).
	var count := 0
	var states: PackedByteArray = []
	var held_count := 0
	var held: PackedByteArray = []


class Snapshot:
	var tick := 0
	## Bu istemciden işlenen son girdinin numarası.
	var last_command := 0
	var own: FighterState
	var others: Array[FighterState] = []
	## Görüşte olan ama durumu bu pakette yazılmayanlar (Broadcast): son bilinen durumları sürer.
	var held: PackedInt32Array = []
	## Doluysa others ve held yerine bu yazılır.
	var crowd: Crowd
	var events: Array[NumberedEvent] = []
	var objects: Array[WorldObject] = []
	## Yakındaki açık kaynak damarları: RegionLayout.sites sırası -> damar.
	var veins: Dictionary[int, ResourceNodes.Vein] = {}
	## Görünen kamplar; sandığın içi gitmez.
	var tents: Array[Campsites.Tent] = []
	var engines: Array[SiegeEngine] = []
	var rigs: Array[Rigs.Rig] = []
	## engines sırasıyla: alıcının mı.
	var owned_engines: Array[bool] = []
	var shots: Array[Projectile] = []
	var fields: Array[Field] = []


## İstemcinin isteği. item_id ve cell, bag_index'te gördüğü eşya ve karesidir; eşyayla ilgisiz işte 0'dır.
class Action:
	var op := GameWorld.Op.WEAR
	var bag_index := 0
	var item_id := 0
	var cell := 0
	var amount := 0
	var target := 0
	## Oyuncunun yazdığı kısa metin (ilan, şikâyet); çoğu istekte boştur.
	var text := ""


## Yalnızca sahibine, değiştikçe ve güvenilir paketle gider.
class Belongings:
	var bound := 0
	var money := 0
	var fund := 0
	var worn: Array[Item] = []
	var bag: Array[Item] = []


class ChartView:
	## [kare, değer] çiftleri art arda.
	var changes: PackedInt32Array = []
	var xp := 0
	var stages: PackedByteArray = []
	## places sırası -> ilk keşif: 0 yok, 1 başkası, 2 kendisi; ve günü.
	var firsts: PackedByteArray = []
	var first_days: PackedInt32Array = []


class Listing:
	var id := 0
	var item: Item
	var price := 0
	var is_mine := false


## Açık iş yeri. kind'e göre tüccar, terminal ya da kamp ("camp") alanları doludur.
class Stall:
	const CLOSED := 65535
	## Açık olan bir iş yeri değil, kamptır.
	const CAMP := 65534
	## Açık olan, önünde durulan yapı parçasıdır.
	const STRUCTURE := 65533
	## Açık olan, tuttuğu işçidir.
	const WORKER := 65532
	## Açık olan, konuşulan yerleşim sakinidir.
	const PERSON := 65531
	## Açık olan, bineğinin heybesi ya da arabasının kasasıdır.
	const BAGS := 65530
	const WAGON := 65529
	var station := CLOSED
	var kind := ""
	var budget := 0
	## Dostluk indirimi, yüzde.
	var discount := 0
	var stock: Dictionary[String, int] = {}
	var listings: Array[Listing] = []
	var parcels: Array[Item] = []
	var parcel_seconds: PackedInt32Array = []
	## Bekledikleri terminalin RegionLayout.stations sırası.
	var parcel_stations: PackedInt32Array = []
	## Kuşanma yuvası başına sigorta ücreti.
	var insurance_fees: PackedInt32Array = []
	## Kamp, kişisel depo ve bankanın içi.
	var chest: Array[Item] = []
	## "gate": alanına girilebilecek oyuncular; "door": içerideki konuklar.
	var people: PackedInt32Array = []
	var is_owner := false
	var is_abandoned := false
	var fuel_seconds := 0
	var left_seconds := 0
	## Yazı ağırlıklı iş yerleri: Society.view.
	var view: Dictionary = {}


## Süren takas; partner 0 ise takas yoktur.
class TradeView:
	var partner := 0
	var revision := 0
	var my_money := 0
	## Çantadaki sıralar.
	var my_items: PackedInt32Array = []
	var is_locked := false
	var is_confirmed := false
	var their_money := 0
	var their_items: Array[Item] = []
	var is_their_locked := false
	var is_their_confirmed := false
