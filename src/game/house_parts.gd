class_name HouseParts
extends RefCounted
## Hazır duvar, dam ve taş parçalarını (assets/models/prop_city_*.glb) verilen boya sığdırıp MeshKit'e basar. Şehrin kapalı
## evleri (TownKit) ve girilebilen yapılar (EnclosureView) aynı parçaları kullanır. Yüzey parçası +Z'ye bakar, altı y = 0'dır.

const BAY := 2.0
## Damın bir sırası, eğim boyunca.
const COURSE := 1.0


## Tekrarlanabilir rastgele: aynı tohum ve sıra hep aynı değeri verir.
static func dice(seed_of: int, salt: int, low: float, high: float) -> float:
	return lerpf(low, high, fposmod(sin(seed_of * 0.137 + salt * 78.233) * 43758.5453, 1.0))


static func put(kit: MeshKit, name: String, frame: Transform3D, at: Vector3, size: Vector3 = Vector3.ONE, tilt: Basis = Basis.IDENTITY) -> void:
	kit.stamp(name, frame * Transform3D(tilt.scaled_local(size), at))


## Taş dip: frame'in başlangıcı yüzün ortasında, yerdedir.
static func footing(kit: MeshKit, frame: Transform3D, long: float, tall: float, seed_of: int) -> void:
	var count := maxi(1, roundi(long / BAY))
	for i in count:
		put(kit, "prop_city_footing_a" if dice(seed_of, i, 0.0, 1.0) < 0.5 else "prop_city_footing_b", frame,
				Vector3(((i + 0.5) / count - 0.5) * long, 0, 0), Vector3(long / count / BAY, tall, 1.0))


## Biçimine göre duvar yüzü: panolar, varsa dikme ve kirişler. window: pencerenin hâli ("lit", "dark", "plain"); windows: pencere
## basılacak gözler; door: kapının gözü, yoksa -1.
static func wall(kit: MeshKit, frame: Transform3D, long: float, low: float, high: float, seed_of: int, style: HouseStyle, is_plank: bool, window: String,
		windows: Array[int], door: int = -1) -> void:
	var bays := bays_of(long)
	var rows := rows_of(high - low, style.course)
	var each := long / bays
	var tall := (high - low) / rows
	var fit := Vector3(each / BAY, tall * 0.5, 1.0)
	var can_open := each > 1.35
	for row in rows:
		var y := low + row * tall
		for i in bays:
			var at := Vector3(((i + 0.5) / bays - 0.5) * long, y, 0)
			var salt := row * 31 + i
			var is_open := row == 0 and i == door
			var has_window := i in windows and not is_open and can_open
			# Dökülmüş sıva köşe parçasının ya da kapı üstünün altında yarım kalmasın.
			var is_whole := has_window or is_open or (style.corner and (i == 0 or i == bays - 1 or high - low < 1.6))
			var skin := "prop_city_wall_plank" if is_plank else style.solid[0 if is_whole else int(dice(seed_of, salt, 0.0, style.solid.size() - 0.01))]
			put(kit, skin, frame, at, fit)
			if not is_plank and style.braces and not is_open and not has_window and each > 1.1 and dice(seed_of, salt + 400, 0.0, 1.0) < 0.55:
				put(kit, style.braces[int(dice(seed_of, salt + 500, 0.0, style.braces.size() - 0.01))], frame, at, fit)
		for i in bays + 1 if style.stud else 0:
			var x := clampf((float(i) / bays - 0.5) * long, -long * 0.5 + 0.11, long * 0.5 - 0.11)
			put(kit, style.stud, frame, Vector3(x, y, 0), Vector3(1.0, tall * 0.5, 1.0))
		if style.beam:
			beam(kit, frame, long, y + (0.09 if row == 0 else 0.0), seed_of)
	# Kapı ve pencere köşe parçasına girmez; pencere sırası panonunkinden değil kattan gelir.
	var storeys := rows_of(high - low)
	var storey := (high - low) / storeys
	for i in bays:
		var x := clampf(((i + 0.5) / bays - 0.5) * long, minf(0.0, style.margin - long * 0.5), maxf(0.0, long * 0.5 - style.margin))
		if i == door:
			# Söve duvarın taş dibinden de öne çıkar.
			put(kit, style.door, frame, Vector3(x, 0.0, 0.08), Vector3(minf(1.0, each / 1.5), minf(1.0, (high - 0.1) / 2.2), 1.0))
		if i in windows and can_open:
			for k in range(1 if i == door else 0, storeys):
				put(kit, "%s_%s" % [style.window, window if each > 1.7 or not style.has_shutters else "plain"], frame, Vector3(x, low + (k + style.sill) * storey, 0.02),
						Vector3.ONE * clampf(storey / 2.0, 0.72, 1.0))
	if style.beam:
		beam(kit, frame, long, high - 0.1, seed_of)
	if style.vigas and high - low > 1.4:
		for i in bays:
			put(kit, style.vigas, frame, Vector3(((i + 0.5) / bays - 0.5) * long, high - 0.32, 0), Vector3(each / BAY, 1, 1))


## Düz damın kenarı: frame duvarın üstünde, ortasında.
static func parapet(kit: MeshKit, frame: Transform3D, long: float, seed_of: int) -> void:
	var count := maxi(1, roundi(long / BAY))
	for i in count:
		put(kit, "prop_city_parapet_b" if dice(seed_of, i + 800, 0.0, 1.0) < 0.3 else "prop_city_parapet_a", frame,
				Vector3(((i + 0.5) / count - 0.5) * long, 0, 0), Vector3(long / count / BAY, 1, 1))


static func rows_of(tall: float, course: float = 2.4) -> int:
	return maxi(1, roundi(tall / course))


## İki duvarın birleştiği köşe; at yerdedir, duvar low'dan high'a çıkar. Düz damlınınki korkuluğa kadar uzar.
static func corner(kit: MeshKit, style: HouseStyle, frame: Transform3D, at: Vector3, low: float, high: float, thick: float) -> void:
	if style.is_flat:
		high += TownKit.PARAPET
	var rows := rows_of(high - low, style.course) if style.is_corner_stacked else 1
	var each := (high - low) / rows
	for row in rows:
		put(kit, style.corner, frame, at + Vector3.UP * (low + row * each), Vector3(thick, each * 0.5, thick))
	if style.is_corner_stacked:
		kit.box(style.skin, frame * (at + Vector3.UP * (low + high) * 0.5), Vector3(0.3 * thick, high - low, 0.3 * thick), frame.basis.orthonormalized())


static func bays_of(long: float) -> int:
	return maxi(1, roundi(long / BAY))


static func beam(kit: MeshKit, frame: Transform3D, long: float, up: float, seed_of: int, thick: float = 1.0) -> void:
	var count := maxi(1, roundi(long / 2.4))
	for i in count:
		var turn := Basis(Vector3.UP, PI) if dice(seed_of, i + 700, 0.0, 1.0) < 0.5 else Basis.IDENTITY
		put(kit, "prop_city_beam", frame, Vector3(((i + 0.5) / count - 0.5) * long, up, 0.01), Vector3(long / count / BAY, thick, thick), turn)


## Damın bir yüzünün bir sütunu: top mahyada, low saçakta; wide sütunun eni. Sıralar saçaktan yukarı biner. is_snowy: en üst ve en
## alt sıra karlıdır.
static func slope(kit: MeshKit, name: String, top: Vector3, low: Vector3, along: Vector3, wide: float, seed_of: int, is_snowy: bool = false) -> void:
	var down := low - top
	var rows := maxi(1, roundi(down.length() / COURSE))
	var side := along.normalized()
	var out := down.normalized().cross(side)
	if out.y < 0.0:
		side = -side
		out = -out
	var step := down.length() / rows
	for row in rows:
		var one := name + ("_a" if dice(seed_of, row, 0.0, 1.0) < 0.5 else "_b")
		if is_snowy and dice(seed_of, row + 90, 0.0, 1.0) < (0.97 if row == 0 or row == rows - 1 else 0.0):
			one = name + "_snow"
		kit.stamp(one, Transform3D(Basis(side * wide / BAY, out, down.normalized() * step / COURSE), top + down * (float(row) / rows)))


## Mahyanın kapağı.
static func ridge(kit: MeshKit, name: String, from: Vector3, to: Vector3) -> void:
	var count := maxi(1, roundi(from.distance_to(to)))
	var side := (to - from) / count
	var out := Vector3(-side.z, 0, side.x).normalized()
	for i in count:
		kit.stamp(name, Transform3D(Basis(side, out.cross(side).normalized(), out), from + side * (i + 0.5)))


## Büyük taşlarla örülmüş yüz (sur, yıkık duvar). Sıralar yandaki parçaya kenetlenir.
static func masonry(kit: MeshKit, frame: Transform3D, long: float, low: float, high: float, seed_of: int, bay: float = 3.0, course: float = 2.5) -> void:
	var cols := maxi(1, roundi(long / bay))
	var rows := maxi(1, roundi((high - low) / course))
	for row in rows:
		for i in cols:
			put(kit, "prop_city_rampart_a" if dice(seed_of, row * 17 + i, 0.0, 1.0) < 0.5 else "prop_city_rampart_b", frame,
					Vector3(((i + 0.5) / cols - 0.5) * long, low + (high - low) * row / rows, 0), Vector3(long / cols / 3.0, (high - low) / rows / 2.5, 1.0))


## Dört yüzü taş ayak ya da baca gövdesi. frame yerde, ortadadır.
static func shaft(kit: MeshKit, frame: Transform3D, size: Vector3, seed_of: int) -> void:
	kit.box("mat_stone_dark", frame * Vector3(0, size.y * 0.5, 0), Vector3(size.x - 0.2, size.y, size.z - 0.2), frame.basis)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var wide := size.x if side % 2 == 0 else size.z
		var deep := size.z if side % 2 == 0 else size.x
		var face := frame * Transform3D(turn, turn * Vector3(0, 0, deep * 0.5 - 0.09))
		var rows := maxi(1, roundi(size.y))
		for row in rows:
			put(kit, "prop_city_footing_a" if (row + side + seed_of) % 2 else "prop_city_footing_b", face, Vector3(0, size.y * row / rows, 0),
					Vector3((wide - 0.04) / BAY, size.y / rows, 1.0))
