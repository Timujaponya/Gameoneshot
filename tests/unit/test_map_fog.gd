extends NetCase
## Haritanın sisi (10.1) yalnızca değişen satırlarda boyanır; sonuç bütünü boyamakla aynı olmalı.


func test_fog_follows_a_chart_that_arrives_in_pieces() -> void:
	start_server("yellow", true, RegionLayouts.Map.WORLD)
	var client := add_client()
	run(60)
	var view := MapView.new(true)
	var terrain := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	view.set_up(client, terrain, 100.0)
	check(_wrong(view, client) == 0, "ilk açılışta %d kare yanlış" % _wrong(view, client))
	var random := RandomNumberGenerator.new()
	random.seed = 2
	for i in 5:
		for k in 30:
			client.chart.cells[random.randi_range(0, client.chart.cells.size() - 1)] = random.randi_range(1, 2)
		view.show_chart()
		check(_wrong(view, client) == 0, "%d. parçada %d kare yanlış" % [i, _wrong(view, client)])
	view.free()


func _wrong(view: MapView, client: MatchClient) -> int:
	var wrong := 0
	for i in client.chart.cells.size():
		var alpha: float = [1.0, 0.6, 0.0][client.chart.cells[i]]
		wrong += int(absf(view._fog_image.get_pixel(i % client.chart_side, i / client.chart_side).a - alpha) > 0.01)
	return wrong
