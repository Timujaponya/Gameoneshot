class_name HouseParts
extends RefCounted
## Hazır duvar, dam ve taş parçalarını (assets/models/prop_city_*.glb) verilen boya sığdırıp MeshKit'e basar. Şehrin kapalı
## evleri (TownKit) ve girilebilen yapılar (EnclosureView) aynı parçaları kullanır. Yüzey parçası +Z'ye bakar, altı y = 0'dır.

const FOOT := 0.75
const BAY := 2.0
## Damın bir sırası, eğim boyunca.
const COURSE := 1.0
const SOLID_WALLS: Array[String] = ["prop_city_wall_plaster_a", "prop_city_wall_plaster_a", "prop_city_wall_plaster_a", "prop_city_wall_plaster_b", "prop_city_wall_plaster_c"]
const BRACES: Array[String] = ["prop_city_brace_a", "prop_city_brace_b", "prop_city_brace_c"]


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


## Ahşap çatkılı duvar yüzü: panolar, dikmeler, kirişler. windows: boş sıralar yerine pencere basılacak gözler; door: kapının gözü, yoksa -1.
static func wall(kit: MeshKit, frame: Transform3D, long: float, low: float, high: float, seed_of: int, is_plank: bool, window: String,
		windows: Array[int], door: int = -1) -> void:
	var bays := bays_of(long)
	var rows := maxi(1, roundi((high - low) / 2.4))
	var each := long / bays
	var tall := (high - low) / rows
	var fit := Vector3(each / BAY, tall * 0.5, 1.0)
	for row in rows:
		var y := low + row * tall
		for i in bays:
			var at := Vector3(((i + 0.5) / bays - 0.5) * long, y, 0)
			var salt := row * 31 + i
			var is_open := row == 0 and i == door
			var has_window := i in windows and not is_open and each > 1.35
			var skin := "prop_city_wall_plank" if is_plank else SOLID_WALLS[0 if has_window or is_open else int(dice(seed_of, salt, 0.0, 4.99))]
			put(kit, skin, frame, at, fit)
			if is_open:
				# Söve duvarın taş dibinden de öne çıkar.
				put(kit, "prop_city_door", frame, Vector3(at.x, 0.0, 0.08), Vector3(minf(1.0, each / 1.5), minf(1.0, (high - 0.1) / 2.2), 1.0))
			elif has_window:
				# Kepenkler dar göze sığmaz.
				put(kit, window if each > 1.7 else "prop_city_window_plain", frame, at + Vector3(0, tall * 0.52, 0.02), Vector3.ONE * clampf(tall / 2.0, 0.72, 1.0))
			elif not is_plank and each > 1.1 and dice(seed_of, salt + 400, 0.0, 1.0) < 0.55:
				put(kit, BRACES[int(dice(seed_of, salt + 500, 0.0, 2.99))], frame, at, fit)
		for i in bays + 1:
			var x := clampf((float(i) / bays - 0.5) * long, -long * 0.5 + 0.11, long * 0.5 - 0.11)
			put(kit, "prop_city_stud", frame, Vector3(x, y, 0), Vector3(1.0, tall * 0.5, 1.0))
		beam(kit, frame, long, y + (0.09 if row == 0 else 0.0), seed_of)
	beam(kit, frame, long, high - 0.1, seed_of)


static func bays_of(long: float) -> int:
	return maxi(1, roundi(long / BAY))


static func beam(kit: MeshKit, frame: Transform3D, long: float, up: float, seed_of: int, thick: float = 1.0) -> void:
	var count := maxi(1, roundi(long / 2.4))
	for i in count:
		var turn := Basis(Vector3.UP, PI) if dice(seed_of, i + 700, 0.0, 1.0) < 0.5 else Basis.IDENTITY
		put(kit, "prop_city_beam", frame, Vector3(((i + 0.5) / count - 0.5) * long, up, 0.01), Vector3(long / count / BAY, thick, thick), turn)


## Damın bir yüzünün bir sütunu: top mahyada, low saçakta; wide sütunun eni. Sıralar saçaktan yukarı biner.
static func slope(kit: MeshKit, name: String, top: Vector3, low: Vector3, along: Vector3, wide: float, seed_of: int) -> void:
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
