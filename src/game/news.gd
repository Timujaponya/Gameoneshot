class_name News
extends RefCounted
## Sunucunun kısa haberlerinin metni (WorldPlayer.Note).

const Note := WorldPlayer.Note
const TEXTS: Dictionary[int, String] = {
	Note.LAIR_STATE: "Zindanın özü %{amount} güçte. Tükendikçe yaratığı ve ganimeti azalır",
	Note.DUNGEON_ENTERED: "Kapalı zindan. {amount} dakika sonra dağılır; içeride ölürsen eşyan kapının önüne düşer",
	Note.DUNGEON_WEAK: "Öz yorgun: enerjisi %{amount}. Yanında ya da kişisel deponda dinlensin",
	Note.DUNGEON_BUSY: "Bu zindanı başkaları açmış",
	Note.DUNGEON_SPENT: "Bütünlüğü bitti: {item} dağıldı",
	Note.DUNGEON_CLOSED: "Zindan dağıldı, kapının önüne döndün",
	Note.NO_ROOM: "Çantanda yer yok",
	Note.TOO_HEAVY: "Daha fazlasını taşıyamazsın",
	Note.TOO_POOR: "Paran yetmiyor: {amount} gerekiyor",
	Note.NOT_TRADABLE: "Bu eşya satılamaz ve sigortalanamaz",
	Note.SOLD: "Sattın: {item}, {amount} para",
	Note.BOUGHT: "Aldın: {item}, {amount} para",
	Note.MERCHANT_BROKE: "Tüccarın kasası buna yetmiyor",
	Note.MERCHANT_FULL: "Tüccar bundan daha fazla almıyor",
	Note.CRAFTED: "Ürettin: {item}",
	Note.NO_MATERIAL: "Malzeme eksik",
	Note.MAX_QUALITY: "Kalitesi daha fazla artmaz",
	Note.UPGRADED: "Kalitesi arttı: {item}",
	Note.UPGRADE_LOST: "Kritik geliştirme başarısız: {item} yok oldu",
	Note.REPAIRED: "Onarıldı: {item}",
	Note.CANNOT_REPAIR: "Bu onarım işe yaramaz: {item}",
	Note.LISTED: "İlana kondu: {item}, {amount} para",
	Note.TOO_MANY_LISTINGS: "Daha fazla ilan açamazsın",
	Note.LISTING_GONE: "İlan artık yok",
	Note.SALE: "Pazarda satış yaptın: {amount} para",
	Note.ORDERED: "Satın aldın: {item}, {amount} para. Terminale teslim edilecek",
	Note.RETURNED: "İlandan döndü: {item}. Terminalde",
	Note.INSURED: "Sigortalandı: {item}, {amount} para",
	Note.INSURANCE_PAID: "Sigorta korudu: {item}, {amount} para kesildi",
	Note.INSURANCE_SHORT: "Sigorta ücreti karşılanamadı: {item} düştü ({amount} gerekiyordu)",
	Note.INSURANCE_LOW: "Uyarı: bir sonraki ölümün sigortası {amount} para, bakiyen yetmiyor",
	Note.TRADE_ASKED: "{who} takas istiyor. T: kabul et",
	Note.TRADE_DONE: "Takas tamam",
	Note.TRADE_CANCELLED: "Takas bozuldu",
	Note.TRADE_NO_ROOM: "Takas olmadı: bir tarafın yeri veya gücü yetmiyor",
	Note.POTION_WAIT: "Şu an içemezsin",
	Note.STARTER_GIVEN: "Eksik parçaların verildi",
	Note.STARTER_HAS_ALL: "Takımın eksik değil",
	Note.CAMP_PITCHED: "Kamp kuruldu. Ateşi ve dumanı uzaktan görünür",
	Note.CAMP_BAD_GROUND: "Buraya kamp kurulmaz: düz, açık ve yerleşimden uzak bir yer bul",
	Note.CAMP_LIMIT: "Bu bölgede daha fazla kamp kurulamaz",
	Note.CAMP_ALARM: "Biri kampındaki sandığın kilidini zorluyor!",
	Note.CAMP_FORCED: "Kilit kırıldı, sandık açık",
	Note.CAMP_NOT_EMPTY: "Önce sandığı boşalt",
	Note.CHEST_FULL: "Sandıkta yer yok",
	Note.CHEST_LOCKED: "Bu depo yalnızca sahibine açılır",
	Note.NO_FUEL: "Ateş için kereste gerekiyor",
	Note.FIRE_FULL: "Ateş şimdilik daha fazla odun almaz",
	Note.PLACE_REACHED: "Keşfettin: {place}, {amount} XP",
	Note.PLACE_RESEARCHED: "Araştırdın: {place}, {amount} XP. M: harita",
	Note.SECRET_FOUND: "{place} sırrını verdi, {amount} XP",
	Note.FIRST_FOUND: "Dünyada ilk kez araştırıldı: {place}",
	Note.DOMAIN_INVITED: "{who} seni Inner Domain'ine davet etti",
	Note.DOMAIN_INVITE_SENT: "Davet ettin: {who}. Yanındayken girersen o da girer",
	Note.DOMAIN_INVITE_ENDED: "Davet bitti: {who}",
	Note.DOMAIN_ENTERED: "Inner Domain. Burada kimse sana zarar veremez",
	Note.DOMAIN_LEFT: "Girdiğin yere döndün",
	Note.DOMAIN_NONE_FREE: "Bu alana şu an girilemiyor",
	Note.DOMAIN_KEEP: "Burada yere eşya bırakılmaz, depoya koy",
	Note.LEVEL_UP: "Genel seviye {amount}",
	Note.SKILL_UP: "{skill} {amount}",
	Note.COMPANION_UP: "Yoldaşın gelişti: seviye {amount}",
	Note.MASTERY_OPEN: "Mastery açıldı. K: yolun",
	Note.PATH_SET: "Yolun: {path}",
	Note.MASTERY_SET: "Mastery: {mastery}",
	Note.LOADOUT_SAVED: "Dizilim {amount} kaydedildi",
	Note.LOADOUT_MISSING: "Dizilimdeki bir silah yanında yok",
	Note.MILESTONE: "{skill} dönüm noktası: {amount} {item}",
	Note.MASTERY_CLOSED: "Bu mastery henüz sana açık değil",
	Note.PREPARING: "Hazırlanıyorsun, yerinde dur",
	Note.PREPARE_STOPPED: "Hazırlık yarıda kaldı",
	Note.NEEDS_CAP: "Aşım puanı yalnızca doğal sınırına varmış beceriye verilir",
	Note.NO_POINTS: "Dağıtacak puanın yok",
	Note.NO_OFFERING: "Ritüel için {amount} {item} ve yeterli para gerekiyor",
	Note.NEEDS_STONE: "Bu ritüel ruh bağı taşında ya da Inner Domain'de yapılır",
	Note.POINTS_FREED: "Puanların boşa çıktı",
	Note.EARNED_AWAY: "Sen yokken {amount} para kazandın",
	Note.JOB_POSTED: "İlanın asıldı, {amount} para emanette",
	Note.JOB_LIMIT: "Daha fazla iş alamaz ya da ilan veremezsin",
	Note.JOB_GONE: "Bu ilan artık yok",
	Note.JOB_TAKEN: "İşi üstlendin",
	Note.JOB_DROPPED: "Biri ilanındaki işi bıraktı; ilan yeniden açık",
	Note.JOB_PAID: "İş tamam: {amount} para",
	Note.JOB_CLAIMED: "İlanındaki işin bittiği söyleniyor. Panoda onayla",
	Note.JOB_REFUSED: "İlan sahibi işi bitmiş saymadı",
	Note.JOB_LAPSED: "İlan kapandı, emanetteki {amount} para döndü",
	Note.BOUNTY_PLACED: "Başına {amount} para koydun",
	Note.BOUNTY_ON_YOU: "Başında {amount} para ödül var",
	Note.BOUNTY_EARNED: "Avın karşılığı: {amount} para",
	Note.PROTECTED: "Koruma ilanın asıldı, havuz {amount} para",
	Note.NOT_ENOUGH_PROTECTION: "Koruma ödülü başındaki toplam bounty'den ({amount}) yüksek olmalı",
	Note.HIRED: "{who} için paralı askersin",
	Note.DEFENCE_PAID: "Koruma payı: {amount} para",
	Note.PROTECTION_ENDED: "Koruma sözleşmen bitti, kalan {amount} para döndü",
	Note.EVIDENCE_KEPT: "Kanıt {amount} kaydedildi",
	Note.COMPLAINT_WAITING: "Şikâyetin ön incelemeden geçti, moderatör bekliyor",
	Note.COMPLAINT_UPHELD: "Şikâyet onaylandı ve profile işlendi",
	Note.COMPLAINT_REJECTED: "Şikâyet reddedildi",
	Note.ACCUSED: "Hakkında şikâyet var. Panoda açıklamanı ekleyebilirsin",
	Note.WANTED: "Muhafızlar seni arıyor. U ile teslim olabilirsin",
	Note.NOT_WANTED: "Burada aranmıyorsun",
	Note.SURRENDERED: "Teslim oldun. Kıpırdama, muhafız geliyor",
	Note.ARRESTED: "Hüküm: {amount} para ya da nezaret. Karakolda seç",
	Note.ACQUITTED: "Delil yetmedi, serbestsin",
	Note.RELEASED: "Serbest bırakıldın",
	Note.EXILED: "Sürgün edildin; bu yerleşim sana hizmet vermez",
	Note.COMPENSATED: "Tazminat aldın: {amount} para",
	Note.WARNED: "Muhafız uyardı: teslim olana vurma",
	Note.REPORT_TAKEN: "Muhafız anlattığını yazdı",
	Note.REPORT_KNOWN: "Bunu zaten anlatmıştın",
	Note.LIE_CAUGHT: "Kutsal muhafız yalanını anladı",
	Note.SERVICE_REFUSED: "Aranana, sürgüne ve borçluya burada hizmet yok",
	Note.GUILD_FOUNDED: "Loncan kuruldu. İnşa için O'ya bas",
	Note.NAME_TAKEN: "Bu ad alınmış",
	Note.GUILD_INVITED: "{who} seni loncasına çağırdı. Lonca kâtibinde katılabilirsin",
	Note.GUILD_INVITE_SENT: "{who} çağrıldı",
	Note.GUILD_JOINED: "{who} loncaya katıldı",
	Note.GUILD_LEFT: "Loncadan ayrıldın",
	Note.GUILD_PAID: "Lonca kasasından {amount} para geldi",
	Note.NO_RIGHT: "Tüzük buna izin vermiyor",
	Note.NO_SUCH_GUILD: "Kâtibin defterinde böyle bir lonca yok",
	Note.WAR_NOT_NOW: "Kâtip bu önergeyi şu an kabul etmiyor",
	Note.WAR_ASKED: "Bir lonca sizinle savaşının tanınmasını istiyor. Kâtipte yanıtlayın",
	Note.WAR_RECOGNISED: "Loncanın savaşı tanındı. {amount} dakika sonra başlıyor, ayrıntısı kâtipte",
	Note.WAR_BEGUN: "Loncanın tanınan savaşı başladı",
	Note.WAR_OVER: "Loncanın bir savaşı artık tanınmıyor",
	Note.PEACE_OFFERED: "Düşman lonca barış istiyor. Kâtipte kabul edebilirsiniz",
	Note.WAR_JOINED: "Savaşa bir müttefik katıldı",
	Note.WAR_ACT: "Burada bu, tanınan bir savaşın parçası; suç sayılmaz",
	Note.PACT_OFFERED: "Bir lonca size ittifak öneriyor. Ayrıntısı kâtipte",
	Note.PACT_SIGNED: "Yeni bir ittifakınız var",
	Note.PACT_BROKEN: "Bir müttefikiniz ittifakı bozdu",
	Note.CONTRACT_SENT: "Sözleşme teklifin yazıldı",
	Note.CONTRACT_OFFERED: "{who} sana sözleşme öneriyor. Lonca kâtibinde",
	Note.CONTRACT_SIGNED: "Sözleşme imzalandı",
	Note.CONTRACT_GONE: "Bu sözleşme artık geçerli değil",
	Note.CONTRACT_TOO_LONG: "Koruma dakikası sözleşmenin süresine sığmıyor",
	Note.CONTRACT_WRONG_SIDE: "Bu savaşa asker olarak giremezsin",
	Note.CONTRACT_CLAIMED: "{who} işi bitirdiğini söylüyor. Kâtipte öde ya da geri çevir",
	Note.CONTRACT_COUNTED: "Savaş hizmetin sayıldı: {amount}",
	Note.CONTRACT_DUE: "Sözleşmedeki iş yapıldı, {amount} para borçlusun. Kâtipte öde",
	Note.CONTRACT_PAID: "Sözleşmeden {amount} para aldın",
	Note.CONTRACT_REFUND: "Sözleşmeden {amount} para geri döndü",
	Note.CONTRACT_REFUSED: "{who} sözleşmeyi ödemedi. Yargıca gidebilirsin",
	Note.CONTRACT_BROKEN: "{who} sözleşmeyi yarıda bıraktı",
	Note.CONTRACT_OVER: "Bir sözleşmen kapandı",
	Note.CONTRACT_SUED: "{who} seni yargıca verdi. Kâtipte savunmanı ver",
	Note.CONTRACT_JUDGED: "Yargıç sözleşmeni karara bağladı. Ayrıntısı kâtipte",
	Note.ORDER_ONLY_NEW: "Kâtip bunu almıyor: siparişteki tür ve kalitede, hiç yıpranmamış eşya gerek",
	Note.ORDER_DELIVERED: "Siparişe teslim ettin: {amount} {item}",
	Note.ORDER_ARRIVED: "Siparişinden geldi: {amount} {item}. Terminalde",
	Note.MOTTO_SET: "İmza sözün onaylı; bundan sonraki imzalı işlerine yazılır",
	Note.MOTTO_WAITING: "İmza sözün moderatör onayı bekliyor",
	Note.MOTTO_REFUSED: "İmza sözün onaylanmadı",
	Note.DEBT_SET: "Yargıç {amount} para ödemene karar verdi. Muhafız masasında öde",
	Note.DEBT_PAID: "Mahkeme borcu ödendi: {amount} para",
	Note.MOTION_OPEN: "Loncada oy bekleyen bir önerge var",
	Note.MOTION_PASSED: "Lonca önergesi kabul edildi",
	Note.MOTION_FAILED: "Lonca önergesi reddedildi",
	Note.NEEDS_GUILD: "Yapı loncaların işidir. Lonca kâtibinde bir lonca kur ya da katıl",
	Note.BUILD_BAD_GROUND: "Buraya yapılmaz",
	Note.BUILD_NO_SUPPORT: "Yer dolu ya da tutacak bir destek yok",
	Note.BUILD_LIMIT: "Yapı sınırına ulaşıldı",
	Note.LOCK_BROKEN: "Kilidi kırdın",
	Note.UNDER_ATTACK: "Loncanın yapısı saldırı altında",
	Note.BUILDING_ON_FIRE: "Loncanın yapısı yanıyor. Yanında durup G ile söndür",
	Note.BANNER_CLAIMED: "Sancağın yanında kal; yapıyı ele geçiriyorsun",
	Note.BANNER_CONTESTED: "Sancağınıza el konuyor",
	Note.BANNER_LOST: "Bir yapınız ele geçirildi",
	Note.BANNER_TAKEN: "Yapı artık loncanızın",
	Note.ENGINE_BAD_GROUND: "Kuşatma aracı burada kurulamaz: düz, açık ve yerleşimden uzak bir yer gerek",
	Note.ENGINE_LIMIT: "Daha çok kuşatma aracın olamaz",
	Note.ENGINE_PART: "Parça kuruldu. Kalan parçaları da ekle",
	Note.ENGINE_READY: "Araç hazır. E ile başına geç",
	Note.ENGINE_SEIZED: "Araç artık senin",
	Note.ENGINE_SABOTAGED: "Mekanizmayı bozdun",
	Note.ENGINE_TAMPERED: "Kuşatma aracına el uzatıldı",
	Note.ENGINE_TOO_WORN: "Bozuk araç sökülmez, önce onar",
	Note.NO_SIEGE_AMMO: "Mühimmat yok: {item}",
	Note.ENGINE_ON_FIRE: "Kuşatma aracın yanıyor",
	Note.WARD_SET: "Mühür işlendi: araç korunuyor",
	Note.WARD_BROKEN: "Büyülü korumayı kırdın. Şimdi araca el uzatabilirsin",
	Note.WARD_NOWHERE: "Mühür, dövüş dışında ve yanındaki kendi hazır aracına işlenir",
	Note.CREW_HIRED: "Mürettebat {amount} dakika seninle",
	Note.CREW_LIMIT: "Daha çok mürettebat tutamazsın",
	Note.NO_CREW: "Yakında boşta mürettebatın yok. Lonca kâtibinde tutulur",
	Note.CREW_TAKES_OVER: "Mürettebat son ayarınla sürdürüyor. E ile devralırsın",
	Note.CREW_OUT_OF_AMMO: "Mürettebat: \"Mühimmat bitti.\"",
	Note.CREW_DIED: "Mürettebatından biri öldü",
	Note.CREW_LEFT: "Mürettebatın sözleşmesi doldu, ayrıldı",
	Note.WORKER_HIRED: "İşçi tutuldu. Başına geçip E ile iş, malzeme ve ücret ver",
	Note.WORKER_LIMIT: "Daha çok işçi tutamazsın",
	Note.WORKER_NO_PLACE: "Burada işçiye yer kalmadı",
	Note.WORKER_STOPPED: "{worker}",
	Note.WORKER_REFUND: "İşçiden artan {amount} para sana döndü",
	Note.WORKER_DIED: "Bir işçin öldürüldü. Sandığındakiler ortada kaldı",
	Note.WORKER_LEFT: "Bir işçin ayrıldı. Sandığında kalanlar terminalde bekler; atölyen elden gittiyse orada saçıldı",
	Note.SOWN: "{amount} yatağa ektin: {item}",
	Note.REAPED: "Hasat: {amount} {item}",
	Note.GARDEN_FULL: "Boş yatak yok",
	Note.MAP_DRAWN: "Haritayı çizdin. Satabilir, verebilir ya da kopyalayabilirsin",
	Note.MAP_COPIED: "Haritayı kopyaladın",
	Note.NO_PARCHMENT: "Boş parşömen gerekiyor",
	Note.NOTHING_TO_DRAW: "Orayı tanımıyorsun, çizecek bir şey yok",
	Note.JOURNAL_FULL: "Defterin doldu, önce bir şey sil",
	Note.TRACK_READ: "{track}",
	Note.DANGER_NEAR: "{danger}",
	Note.NEEDS_TRAIL_KIT: "İzini gizlemek için iz takımı gerekiyor",
	Note.GAIT_SET: "{gait}",
	Note.RIG_READY: "Kuruldu: {item}. Herkes kullanabilir ve sökebilir",
	Note.RIG_BAD_GROUND: "Buraya kurulmaz. Halat tırmanılır bir kayaya, köprü iki yakası denk bir boşluğa kurulur",
	Note.RIG_LIMIT: "Daha fazla halat ya da köprü kuramazsın, birini sök",
	Note.PARTY_ASKED: "{who} seni grubuna çağırıyor. 9: kabul et",
	Note.PARTY_ASK_SENT: "Gruba çağırdın: {who}",
	Note.PARTY_JOINED: "Gruba katıldı: {who}",
	Note.PARTY_LEFT: "Gruptan ayrıldı: {who}",
	Note.PARTY_FULL: "Grup dolu",
	Note.PARTY_OTHER: "Önce eski gruptan ayrılmak gerek",
	Note.PARTY_BUSY: "Dövüşürken grup değişmez",
	Note.GUIDE_HIRED: "Rehber yola çıkıyor: {place}. Varınca {amount} para daha ödeyeceksin",
	Note.GUIDE_ARRIVED: "Rehber: \"{place} işte orada, {way}.\" {paid} para ödedin",
	Note.GUIDE_UNSURE: "Rehber: \"{place} buralarda olmalıydı.\" Kalanını istemeden döndü",
	Note.GUIDE_WAITS: "Rehber seni bekliyor",
	Note.GUIDE_LEFT: "Rehber geri dönüyor",
	Note.GUIDE_FLED: "Rehber canını kurtarmak için kaçtı",
	Note.GUIDE_DIED: "Rehberin öldü",
	Note.GUIDE_AWAY: "Rehber şu an burada değil",
	Note.GUIDE_NO_WAY: "Rehber oraya yol bilmiyor",
	Note.GUIDE_NEWS: "Rehber {amount} yuvanın bu sabahki hâlini anlattı. M: defter",
	Note.JOB_GUIDED: "Rehberinle vardın, ödülü ödendi",
	Note.FOREIGN_MAP: "Bu harita başka bir dünyanın; okunmuyor",
}


const SPECIES: Dictionary[String, String] = {"player": "insan", "guide": "insan", "crewman": "insan", "laborer": "insan", "guard": "insan", "holy_guard": "insan", "dummy": "insan",
	"warden": "ağır zırhlı bir dev", "ember_warden": "ağır zırhlı bir dev", "crypt_keeper": "kemik zırhlı bir dev", "ghoul": "gulyabani", "starved_ghoul": "cılız gulyabani",
	"frost_ghoul": "buz gulyabanisi", "ash_ghoul": "kül gulyabanisi", "raised_ghoul": "gulyabani", "hound": "tazı", "demon": "iblis"}
const GAITS: Array[String] = ["Olağan yürüyorsun", "İzini siliyorsun: yavaş yürürsün, koşamazsın", "Ters iz bırakıyorsun: yavaş yürürsün, koşamazsın"]
## İşçinin durma nedeni (Workers.State).
const WORKER_WORDS: Dictionary[int, String] = {Workers.State.NO_STOCK: "İşçin: \"Malzeme bitti.\"",
	Workers.State.NO_WAGE: "İşçin: \"Ücretim bitti.\"", Workers.State.NO_ROOM: "İşçin: \"Sandıkta yer kalmadı.\""}
const AGES: Array[String] = ["çok taze", "yakın zamandan", "epey eski", "silinmek üzere"]
const OMENS: Array[String] = ["Kuşlar birden sustu", "Havada çürük kokusu var", "Yerde kemirilmiş kemikler var"]


## Okunan izin anlattığı (Tracks.read bitleri). Kimin izi olduğu hiç söylenmez.
static func track_text(code: int) -> String:
	var mark := (code >> 13 & 7) as Tracks.Mark
	var species: String = SPECIES.get(FighterDef.KINDS[mini(code >> 16, FighterDef.KINDS.size() - 1)], "bilmediğin bir şey")
	var parts: PackedStringArray = []
	match mark:
		Tracks.Mark.ASHES:
			parts.append("Sönmüş bir kampın külü")
		Tracks.Mark.STRUGGLE:
			parts.append("Burada dövüşülmüş")
		Tracks.Mark.BLOOD:
			parts.append("Kan: " + species)
		_:
			parts.append("İz: %s, %s yönüne" % [species, Navigation.NORTH[code >> 8 & 7]])
	if code & Tracks.Known.AGE:
		parts.append(AGES[code >> 11 & 3])
	var traits := code >> 5 & 7
	for entry: Array in [[Tracks.Trait.RUNNING, "koşuyordu"], [Tracks.Trait.HEAVY, "ağır yüklüydü"], [Tracks.Trait.HURT, "yaralıydı"]]:
		if traits & int(entry[0]):
			parts.append(entry[1])
	if code & Tracks.Known.REVERSED:
		parts.append("topuklar yanlış yerde: ters basılmış")
	elif code & Tracks.Known.SWEPT:
		parts.append("silinmeye çalışılmış")
	return ", ".join(parts)


static func danger_text(code: int) -> String:
	var text := OMENS[mini(code >> 13, OMENS.size() - 1)]
	if code & Danger.Known.KIND:
		text += ". Yakında bir %s yuvası olmalı" % SPECIES.get(FighterDef.KINDS[mini(code >> 5 & 255, FighterDef.KINDS.size() - 1)], "yaratık")
	else:
		text += ". Yakında bir şey var"
	return text + (", %s yönünde" % Navigation.NORTH[code >> 2 & 7] if code & Danger.Known.DIRECTION else "")


static func text_of(message: WorldPlayer.Message, layout: RegionLayout) -> String:
	var def := ItemCatalog.shared(Balance).by_id(message.item)
	var book := AbilityBook.shared(Balance)
	var path := book.path_of(message.amount)
	var mastery := book.mastery_of(message.amount)
	var skills := SkillBook.shared(Balance).all
	return TEXTS[message.note].format({"path": path.name if path else "", "mastery": mastery.name if mastery else "yok",
			"track": track_text(message.amount) if message.note == Note.TRACK_READ else "",
			"danger": danger_text(message.amount) if message.note == Note.DANGER_NEAR else "",
			"worker": WORKER_WORDS.get(message.amount, ""),
			"gait": GAITS[mini(message.amount, GAITS.size() - 1)],
			"skill": skills[message.place].name if message.place < skills.size() else "",
			"item": def.name if def else "", "amount": message.amount, "paid": message.amount & 0xffffff, "way": Navigation.NORTH[message.amount >> 24 & 7], "who": People.name_of(message.amount),
			"place": layout.places[message.place].name if message.place < layout.places.size() else ""})
