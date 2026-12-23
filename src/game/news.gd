class_name News
extends RefCounted
## Sunucunun kısa haberlerinin metni (WorldPlayer.Note).

const Note := WorldPlayer.Note
const TEXTS: Dictionary[int, String] = {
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
	Note.TRADE_ASKED: "Oyuncu {amount} takas istiyor. T: kabul et",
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
	Note.NO_FUEL: "Ateş için kereste gerekiyor",
	Note.FIRE_FULL: "Ateş şimdilik daha fazla odun almaz",
	Note.PLACE_REACHED: "Keşfettin: {place}, {amount} XP",
	Note.PLACE_RESEARCHED: "Araştırdın: {place}, {amount} XP. M: harita",
	Note.SECRET_FOUND: "{place} sırrını verdi, {amount} XP",
	Note.FIRST_FOUND: "Dünyada ilk kez araştırıldı: {place}",
}


static func text_of(message: WorldPlayer.Message, layout: RegionLayout) -> String:
	var def := ItemCatalog.shared(Balance).by_id(message.item)
	return TEXTS[message.note].format({"item": def.name if def else "", "amount": message.amount,
			"place": layout.places[message.place].name if message.place < layout.places.size() else ""})
