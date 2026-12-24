class_name NetCase
extends TestCase
## Ağ testlerinin ortak kurulumu: bir sunucu, istemciler ve elle ilerletilen saat.
## Bağlantı bellek içidir; gecikme, dalgalanma ve kayıp BadLink ile eklenir. Sonuç her koşuda aynıdır.

const Action := FighterState.Action
const Press := CombatInput.Press
const Type := CombatEvent.Type

var balance: Node
var hub: LoopbackTransport
var server: MatchServer
var clients: Array[MatchClient] = []
var links: Array[LoopbackTransport] = []
## İstemci başına ekranda oynatılan olaylar.
var seen_events: Array[Array] = []
var server_events: Array[CombatEvent] = []
var now := 0.0
## Kötü hattın rastgeleliği; aynı tohum aynı kayıpları verir.
var link_seed := 7


func before_each() -> void:
	balance = tree.root.get_node("Balance")
	start_server()


func start_server(zone: String = "red", same_party: bool = false,
		map: RegionLayouts.Map = RegionLayouts.Map.TRAINING) -> void:
	if hub:
		hub.close()
	hub = LoopbackTransport.new()
	server = MatchServer.new(hub, balance, map, zone, same_party)
	clients.clear()
	links.clear()
	seen_events.clear()
	server_events.clear()
	now = 0.0


## Süreler milisaniye, kayıp yüzde.
func add_client(round_trip: float = 0.0, jitter: float = 0.0, loss: float = 0.0, token: PackedByteArray = []) -> MatchClient:
	var link := hub.connect_client(100 + links.size())
	var transport := BadLink.new(link, round_trip / 1000.0, jitter / 1000.0, loss / 100.0, link_seed + links.size())
	var client := MatchClient.new(transport, balance, token)
	# Yeni hesap karakterini hemen yaratır; adı istemci sırasındandır.
	var sheet := CharacterSheet.new()
	var order := clients.size()
	sheet.name = "Deneme " + char(65 + order % 26) + ("" if order < 26 else char(96 + order / 26))
	client.character_needed.connect(func(_problem: int) -> void: client.create(sheet))
	links.append(link)
	clients.append(client)
	seen_events.append([])
	return client


## think(istemci sırası) -> CombatInput. Verilmezse herkes durur.
func run(ticks: int, think: Callable = Callable()) -> void:
	for i in ticks:
		now += CombatRules.DT
		server.tick(now)
		server_events.append_array(server.tick_events)
		for k in clients.size():
			if clients[k].receive(now):
				var input: CombatInput = think.call(k) if think.is_valid() else still(clients[k])
				seen_events[k].append_array(clients[k].advance(input, now))


func still(client: MatchClient) -> CombatInput:
	return command(0, Vector2.ZERO, client.world.fighters[client.id].yaw)


func command(buttons: int = 0, move: Vector2 = Vector2.ZERO, aim: float = 0.0) -> CombatInput:
	var input := CombatInput.new()
	input.buttons = buttons
	input.move = move
	input.aim_yaw = aim
	return input


## Savaşçının sunucudaki gerçek durumu.
func real(client: MatchClient) -> FighterState:
	return server.world.fighters.get(client.id)


func count(events: Array, type: CombatEvent.Type) -> int:
	return events.filter(func(e: CombatEvent) -> bool: return e.type == type).size()
