class_name MapSheet
extends RefCounted
## Çizilmiş haritanın içeriği (10.2). Çizildiği günde donar; çizenin keşfi sonradan değişse de değişmez (10.6) ve okuyanın
## keşif kaydını açmaz. Değişmediği için kopyalar aynı nesneyi paylaşır.

var title := ""
## Çizenin kalıcı numarası (WorldPlayer.number).
var author := 0
var day := 0
## Bilinen karelerin yüzdesi; almadan önce de görünür.
var share := 0
## İçeriğin özeti. Aynı harita her yerde aynı numarayı taşır; ağda yalnızca başlık gider, içerik istenince.
var id := 0
## Çizildiği dünya, RegionLayout.key. Başka dünyada okunmaz.
var map := ""
## Chart.cells ile aynı sırada; istemcide içeriği henüz gelmemiş haritada boştur.
var cells: PackedByteArray = []
## Yerin adı -> Chart.Stage, en çok REACHED: araştırma ve sır haritayla geçmez.
var places: Dictionary[String, int] = {}
var ink := MapInk.new()


## İçerik tamamlanınca bir kez çağrılır.
func seal() -> void:
	var known := 0
	for cell in cells:
		known += int(cell > 0)
	share = ceili(100.0 * known / maxi(1, cells.size()))
	id = hash([title, author, day, map, cells, places, ink.to_data()]) & 0xffffffff


func is_of(layout: RegionLayout, cell_count: int) -> bool:
	return map == layout.key and cells.size() == cell_count


func write() -> Dictionary:
	return {"title": title, "author": author, "day": day, "map": map, "size": cells.size(),
			"cells": Marshalls.raw_to_base64(cells.compress(FileAccess.COMPRESSION_DEFLATE)), "places": places, "ink": ink.to_data()}


static func read(data: Dictionary) -> MapSheet:
	var sheet := MapSheet.new()
	sheet.title = data.title
	sheet.author = int(data.author)
	sheet.day = int(data.day)
	sheet.map = data.map
	sheet.cells = Marshalls.base64_to_raw(data.cells).decompress(int(data.size), FileAccess.COMPRESSION_DEFLATE)
	for place: String in data.places:
		sheet.places[place] = int(data.places[place])
	sheet.ink = MapInk.from_data(data.ink)
	sheet.seal()
	return sheet
