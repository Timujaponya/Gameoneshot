class_name NetMessages
extends RefCounted
## Sunucu ile istemci arasında gidip gelen iletilerin içeriği. Baytlara NetCodec çevirir.

enum Reject { VERSION, FULL }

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
	var party := 0
	var map := RegionLayouts.Map.TRAINING
	## B17 risk bölgesinin GameWorld.ZONES içindeki sırası.
	var zone := 0
	var friendly_fire := 1.0
	## Kopunca aynı karaktere dönmek için.
	var token: PackedByteArray


class NumberedEvent:
	var number := 0
	var tick := 0
	var event: CombatEvent


class Snapshot:
	var tick := 0
	## Bu istemciden işlenen son girdinin numarası.
	var last_command := 0
	var own: FighterState
	var others: Array[FighterState] = []
	var events: Array[NumberedEvent] = []
	var objects: Array[WorldObject] = []


## İstemcinin envanter isteği. item_id, o yerde gördüğü eşyadır.
class Action:
	var op := GameWorld.Op.WEAR
	var bag_index := 0
	var item_id := 0


## Yalnızca sahibine, değiştikçe ve güvenilir paketle gider.
class Belongings:
	var bound := 0
	var worn: Array[Item] = []
	var bag: Array[Item] = []
