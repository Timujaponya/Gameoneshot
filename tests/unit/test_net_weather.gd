extends NetCase
## Havanın iki tarafta aynı görünmesi ve çamurda tahmin (B17).


func test_client_finds_the_same_weather() -> void:
	start_server("yellow", false, RegionLayouts.Map.VALE)
	server.game.climate.days = 300
	server.game.climate.weather_seed = 987654
	var client := add_client(80.0, 10.0, 1.0)
	run(60)
	var ours := client.climate
	var theirs := server.game.climate
	check_eq(ours.days, theirs.days, "gün")
	check_eq(ours.season(), theirs.season(), "mevsim")
	# Sonradan bağlanan kadar, uzun süre bağlı kalan da aynı havayı görür.
	theirs.advance(60 * 60 * 60 * 9)
	ours.advance(60 * 60 * 60 * 9)
	for i in 30:
		theirs.advance(60 * 700)
		ours.advance(60 * 700)
		check(ours.sky_of("forest").kind == theirs.sky_of("forest").kind, "hava farklı")
		check(ours.sky_of("forest").wind.distance_to(theirs.sky_of("forest").wind) < 0.1, "rüzgâr farklı")


func test_mud_is_predicted() -> void:
	start_server("yellow", false, RegionLayouts.Map.VALE)
	server.game.climate.hold(Climate.Kind.STORM)
	var client := add_client(120.0)
	run(60)
	check_eq(client.climate.held, Climate.Kind.STORM, "sabit hava")
	var s := real(client)
	s.position = Vector3(-30, 0, -30)
	s.position.y = server.game.layout.arena.ground_height(s.position + Vector3.UP * 30)
	run(130)
	check(s.footing < 1.0, "zemin çamur değil")
	var worst := 0.0
	for i in 90:
		run(1, func(_k: int) -> CombatInput: return command(0, Vector2(0, -1)))
		worst = maxf(worst, client.correction.length())
	check(worst < 0.05, "çamurda düzeltme %.3f m" % worst)
