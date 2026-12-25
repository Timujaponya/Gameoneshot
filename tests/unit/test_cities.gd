extends TestCase
## Büyük haritanın birinci açılışı (docs/WORLD.md D.4): yerleşimler, iş yerleri, sakinler, kapılar ve düşman yerleri.

const NAMES: Array[String] = ["Akçapınar", "Külkapı", "Tozluhan", "Donuk Karakol", "Değirmenli", "Dörtyol Hanı", "Yalnız Taş", "Söğüt Taşı", "Kuru Dere",
		"Unutulmuş Mezarlık", "Kesik Orman", "Donmuş Kamp", "Kör Dehliz", "Unutulmuş Mahzen", "Buzul Mahzeni", "Eski Maden", "Kor Avlusu", "Bekçi'nin Yıkıntısı"]
const EYE := Vector3(0, 0.05, 0)

static var _shared: RegionLayout

var layout: RegionLayout


func before_each() -> void:
	if _shared == null:
		_shared = AtlasLayout.build()
	layout = _shared


func kinds_in(town: String) -> Array:
	return layout.stations.filter(func(one: RegionLayout.Station) -> bool: return one.town == town).map(func(one: RegionLayout.Station) -> String: return one.kind)


func test_the_first_opening_has_its_thirty_places() -> void:
	check_eq(layout.places.size(), 30, "yer sayısı")
	for name in NAMES:
		check(layout.places.any(func(one: RegionLayout.Place) -> bool: return one.name == name), "%s yok" % name)


## Eski dünyanın her adı, açılmış ya da sonraki açılışlarda duruyor.
func test_no_name_of_the_old_world_is_lost() -> void:
	var whole := AtlasLayout.build(AtlasLayout.LAST_STAGE)
	for place in RegionLayouts.build(RegionLayouts.Map.WORLD).places:
		check(whole.places.any(func(one: RegionLayout.Place) -> bool: return one.name == place.name), "%s kayboldu" % place.name)


func test_towns_offer_what_the_old_ones_did() -> void:
	var old := RegionLayouts.build(RegionLayouts.Map.WORLD)
	for town: String in ["Akçapınar", "Külkapı", "Tozluhan", "Donuk Karakol"]:
		var now := kinds_in(town)
		for station in old.stations:
			if station.town == town:
				check(now.has(station.kind), "%s: %s yok" % [town, station.kind])
	check_eq(layout.stations.filter(func(one: RegionLayout.Station) -> bool: return one.kind == "lease").size(), 4, "kiralık bina")


## Her iş yerinin önünde durulabilir; içeridekine içeriden, dışarıdakine dışarıdan.
func test_every_station_can_be_stood_at() -> void:
	for i in layout.stations.size():
		var one := layout.stations[i]
		if one.room >= 0:
			continue
		var found := false
		for turn in 16:
			for away: float in [0.9, 1.3, 1.7, 2.1]:
				var at := one.position + Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 16.0) * away
				at.y = layout.arena.ground_height(at + Vector3.UP * 0.8)
				found = found or (layout.arena.push_out(at + EYE, BodyZones.RADIUS, BodyZones.HEIGHT).distance_to(at + EYE) < 0.02
						and at.distance_to(one.position) <= 2.4 and layout.is_same_side(at, i))
		check(found, "%s: %s önünde yer yok" % [one.town, one.name])


func test_residents_guards_and_binds_stand_on_free_ground() -> void:
	check(layout.residents.size() >= 20 and layout.posts.size() >= 12, "sakin ya da muhafız eksik")
	var spots: Array[Vector3] = []
	for post in layout.posts:
		spots.append(post.position)
	for bind in layout.bind_points:
		for spawn in bind.spawns:
			spots.append(spawn.origin)
	for at in spots:
		check(layout.arena.push_out(at + EYE, BodyZones.RADIUS, BodyZones.HEIGHT).distance_to(at + EYE) < 0.35, "dolu yer: %s" % at)


## Akıncılar surdan geçmez: kapı dışından meydana giden yol açıktır.
func test_the_way_from_the_gate_to_the_square_is_open() -> void:
	for town: String in ["Akçapınar", "Külkapı", "Tozluhan"]:
		var way := layout.way_into(town)
		check(way.size() >= 2, "%s yolu yok" % town)
		for i in way.size() - 1:
			var steps := ceili(way[i].distance_to(way[i + 1]))
			for k in steps + 1:
				var at := way[i].lerp(way[i + 1], float(k) / steps)
				at.y = layout.arena.base_height(at.x, at.z) + 0.1
				check(layout.arena.push_out(at, 0.5, BodyZones.HEIGHT).distance_to(at) < 0.8, "%s yolu %s'de kapalı" % [town, at])


## Meydan süsleri katıdır; kapıdan gelen yolu, sakinin işine ve meydana yürüyüşünü, uyanılan yeri kapatmaz, aralarından geçilir.
func test_square_props_leave_room_to_walk_and_fight() -> void:
	var props: Dictionary[String, Array] = {}
	for box in layout.arena.boxes:
		if box.look in ["monument", "planter", "seat", "lamp", "flag", "trough", "cargo", "cart"]:
			for place in layout.places:
				if place.radius > 20.0 and place.position.distance_to(box.center) < place.radius:
					props.get_or_add(place.name, []).append(box)
	for town: String in ["Akçapınar", "Külkapı", "Tozluhan", "Değirmenli", "Dörtyol Hanı", "Donuk Karakol"]:
		# Külkapı'nın küçük meydanı üç araba yolunun kavşağıdır.
		check(props.get(town, []).size() >= (3 if town == "Külkapı" else 4), "%s meydanı boş" % town)
		var lines: Array[PackedVector3Array] = [layout.way_into(town)]
		for one in layout.residents:
			if one.town == town:
				lines.append(PackedVector3Array([one.home, one.work, one.square]))
		for box: CombatArena.Box in props.get(town, []):
			for bind in layout.bind_points:
				check(bind.position.distance_to(box.center) > 5.0, "%s: %s ruh taşının dibinde" % [town, box.look])
			for line in lines:
				for i in line.size() - 1:
					var steps := maxi(1, ceili(line[i].distance_to(line[i + 1]) * 2.0))
					for k in steps + 1:
						var at := box.to_local(line[i].lerp(line[i + 1], float(k) / steps)).abs()
						check(at.x > box.size.x * 0.5 + 0.5 or at.z > box.size.z * 0.5 + 0.5, "%s: %s yolun üstünde" % [town, box.look])
			for other: CombatArena.Box in props[town]:
				check(other == box or not layout.arena._is_crossed(box.center, box.size + Vector3(1.8, 0, 1.8), box.yaw, other), "%s: %s ile %s bitişik" % [town, box.look, other.look])


func test_a_station_behind_a_wall_is_out_of_reach() -> void:
	for i in layout.stations.size():
		var one := layout.stations[i]
		if one.kind != "lease":
			continue
		var shell: Variant = layout.arena.enclosure_at(one.position + Vector3.UP * 0.3)
		check(shell != null, "%s kapalı yerde değil" % one.name)
		for turn in 32:
			var at := one.position + Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 32.0) * 5.5
			if layout.arena.enclosure_at(at + Vector3.UP * 0.3) == null:
				check(layout.station_near(at, 6.0, [one.kind] as Array[String]) != i, "%s duvarın dışından açılıyor" % one.name)


func test_foes_stand_apart_from_the_towns() -> void:
	check(layout.camps.size() >= 15 and layout.lairs.size() >= 4, "düşman yeri eksik")
	for camp in layout.camps:
		if camp.lair >= 0 and layout.lairs[camp.lair].is_closed():
			continue
		for town: String in ["Akçapınar", "Külkapı", "Tozluhan", "Değirmenli"]:
			var place: RegionLayout.Place = layout.places[layout.places.find_custom(func(one: RegionLayout.Place) -> bool: return one.name == town)]
			check(camp.spots[0].distance_to(place.position) > place.radius, "%s içinde yuva" % town)


func test_the_same_towns_are_built_every_time() -> void:
	var again := AtlasLayout.build()
	check_eq([again.arena.boxes.size(), again.stations.size(), again.camps.size()], [layout.arena.boxes.size(), layout.stations.size(), layout.camps.size()], "kutular")
	for i in range(0, again.arena.boxes.size(), 97):
		check(again.arena.boxes[i].center == layout.arena.boxes[i].center, "kutu %d kaydı" % i)


## Atlasın bütün açılışlarında yazılı yaratıklar yuvada yaşayabilmeli: doğuş penceresi, ganimeti ve savaşçısı vardır (B18).
func test_every_creature_of_the_atlas_can_live_in_a_nest() -> void:
	var balance := tree.root.get_node("Balance")
	var seen := {}
	for camp in AtlasLayout.build(AtlasLayout.LAST_STAGE).camps:
		seen[camp.creature] = true
	check(seen.size() > 5, "yuva okunamadı")
	for creature: String in seen:
		check(balance.has_value("creatures.%s.respawn_s" % creature) and balance.has_value("creatures.%s.needs_absence" % creature), "%s doğamaz" % creature)
		var pool: String = balance.text("creatures.%s.pool" % creature) if balance.has_value("creatures.%s.pool" % creature) else ""
		check(balance.has_value("loot_pools." + pool), "%s ganimetsiz" % creature)
		check(FighterDef.KINDS.has(creature), "%s savaşçı değil" % creature)
