extends TestCase
## Sunucudaki girdi sırası: adım başına bir girdi, kayıp ve dalgalanmaya dayanıklılık.

var queue := CommandQueue.new()


func _commands(from: int, to: int, buttons: int = 0) -> Array[NetMessages.Command]:
	var list: Array[NetMessages.Command] = []
	for number in range(from, to + 1):
		var command := NetMessages.Command.new()
		command.number = number
		command.input.buttons = buttons
		list.append(command)
	return list


func test_one_command_per_tick_in_order() -> void:
	queue.add(_commands(1, 5))
	queue.add(_commands(2, 5))
	for expected in range(1, 6):
		check_eq(queue.take().number, expected, "sıra")


func test_missing_input_repeats_last_and_is_not_acknowledged() -> void:
	queue.add(_commands(1, 1))
	queue.take()
	check_eq(queue.take().number, 1, "yinelenen")
	check_eq([queue.last_number, queue.starved_ticks], [1, 1], "onay")
	queue.add(_commands(1, 3))
	check_eq(queue.take().number, 2, "geç gelen işlenir")
	check_eq(queue.starved_ticks, 0, "açlık sıfırlanır")


func test_lost_commands_are_skipped() -> void:
	queue.add(_commands(1, 2))
	queue.take()
	queue.take()
	queue.add(_commands(6, 7))
	check_eq(queue.take().number, 6, "atlama")


func test_long_gap_resumes() -> void:
	queue.add(_commands(1, 1))
	queue.take()
	queue.add(_commands(500, 505))
	check_eq(queue.take().number, 500, "kesintiden dönüş")


func test_flood_is_bounded_and_backlog_drains_without_losing_presses() -> void:
	queue.add(_commands(1, 1000))
	check(queue._waiting.size() <= CommandQueue.MAX_WAITING, "sınırsız kuyruk")
	queue = CommandQueue.new()
	queue.add(_commands(1, 10))
	var number := 11
	var presses := 0
	var held := 0
	for i in 60 * 12:
		queue.add(_commands(number, number, 1 if number % 7 == 0 else 0))
		number += 1
		var buttons := queue.take().input.buttons
		presses += int(buttons & ~held != 0)
		held = buttons
	check(queue._waiting.size() <= CommandQueue.SPARE, "kuyruk kısalmadı: %d" % queue._waiting.size())
	check_eq(presses, (queue.last_number) / 7 - 1, "kaybolan basış")
