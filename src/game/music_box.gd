class_name MusicBox
extends Node
## Müziği çalar (autoload: Music). Sahne ne istediğini ask() ile her karede söyler; ne zaman ve nasıl geçileceği buradadır:
## dövüş hemen girer, dolaşma parçaları yer oturunca değişir ve aralarında uzun sessizlik bırakır.
## Parçaları assets/audio/source/claude_music.py üretir.

const PATH := "res://assets/audio/mus_%s.ogg"
const BUS := &"Music"
const MENU := &"menu"
const FALL := &"fall"
const PIECES: Array[StringName] = [MENU, &"town", &"wild_green", &"wild_high", &"wild_waste", &"night", &"deep", &"home", &"fight", &"boss", FALL]
## Bitince baştan başlayanlar; ötekiler bir kez çalar ve susar.
const LOOPS: Array[StringName] = [MENU, &"home", &"fight", &"boss"]
## Beklemeden girenler. NONE da öyledir: yere düşünce müzik hemen çekilir.
const URGENT: Array[StringName] = [MENU, &"fight", &"boss", MusicMood.NONE]
## Dövüş parçasının girilebilecek bölümleri, sn: her dövüş aynı ölçüyle başlamasın (sekiz ölçülük bölüm, 138 vuruş).
const FIGHT_DOORS: Array[float] = [0.0, 8 * 240.0 / 138.0, 16 * 240.0 / 138.0, 32 * 240.0 / 138.0]
const SILENT := 0.0001

class Deck:
	var player := AudioStreamPlayer.new()
	var loudness := 0.0
	## Saniyede değişim; eksiyse sönüyordur.
	var speed := 0.0


## Şimdi çalan ya da sırası beklenen parça.
var piece := MusicMood.NONE

var _asked := MusicMood.NONE
var _patience := 0.0
## Parça seçili ama susuyorken başlamasına kalan süre.
var _rest := 0.0
var _deck: Deck
var _fading: Array[Deck] = []
var _sting := AudioStreamPlayer.new()
## Yarıda kesilen dolaşma parçasının kaldığı yer.
var _left_at: Dictionary[StringName, float] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sting.bus = BUS
	add_child(_sting)


func ask(wanted: StringName) -> void:
	if wanted == _asked:
		return
	_asked = wanted
	_patience = Balance.num("music.settle")
	if wanted in URGENT:
		_patience = 0.0
	elif piece in URGENT:
		_patience = Balance.num("music.linger." + piece) if Balance.has_value("music.linger." + piece) else 0.0


## Oyuncu yere düştü: çalan her şey çekilir, kısa ağıt bir kez duyulur.
func mourn() -> void:
	ask(MusicMood.NONE)
	_sting.stream = _stream(FALL)
	_sting.play()


func is_playing() -> bool:
	return _deck != null


func _process(delta: float) -> void:
	_patience -= delta
	if _asked != piece and _patience <= 0.0:
		_switch()
	if piece != MusicMood.NONE and _deck == null and piece == _asked:
		_rest -= delta
		if _rest <= 0.0:
			_start()
	if _deck:
		_turn(_deck, delta)
	for deck: Deck in _fading.duplicate():
		_turn(deck, delta)
		if deck.loudness <= 0.0:
			_fading.erase(deck)
			deck.player.queue_free()


func _switch() -> void:
	var old := piece
	var is_urgent := _asked in URGENT
	piece = _asked
	if _deck:
		if not old in LOOPS:
			_left_at[old] = _deck.player.get_playback_position()
		_deck.speed = -1.0 / _fade("fade_out", is_urgent)
		_fading.append(_deck)
		_deck = null
	_rest = 0.0 if is_urgent else Balance.num("music.first_rest")


func _start() -> void:
	var stream := _stream(piece)
	var is_urgent := piece in URGENT
	_deck = Deck.new()
	_deck.speed = 1.0 / _fade("fade_in", is_urgent)
	_deck.player.stream = stream
	_deck.player.bus = BUS
	_deck.player.volume_linear = SILENT
	add_child(_deck.player)
	_deck.player.finished.connect(_on_finished.bind(_deck))
	_deck.player.play(FIGHT_DOORS.pick_random() if piece == MusicMood.FIGHT else _left_at.get(piece, 0.0))


func _on_finished(deck: Deck) -> void:
	if deck != _deck:
		# Sönerken sonuna geldi.
		return
	_left_at.erase(piece)
	_deck = null
	deck.player.queue_free()
	var pause := Balance.num_range("music.rest")
	_rest = randf_range(pause.x, pause.y)


func _turn(deck: Deck, delta: float) -> void:
	deck.loudness = clampf(deck.loudness + deck.speed * delta, 0.0, 1.0)
	# Kulak düzeyi güçle duyar: kök, geçişin ortasında çukur bırakmaz.
	deck.player.volume_linear = maxf(sqrt(deck.loudness), SILENT)


func _fade(which: String, is_urgent: bool) -> float:
	return Balance.num("music.%s.%s" % [which, "urgent" if is_urgent else "calm"])


static func _stream(what: StringName) -> AudioStreamOggVorbis:
	var stream: AudioStreamOggVorbis = load(PATH % what)
	stream.loop = what in LOOPS
	return stream
