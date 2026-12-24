extends TestCase
## docs/GDD.md başındaki satır dizini eskirse yakalar (yenilemek için: python3 tools/gdd_index.py).


func test_gdd_index_points_at_its_headings() -> void:
	var lines := FileAccess.get_file_as_string("res://docs/GDD.md").replace("\r", "").split("\n")
	var row := RegEx.create_from_string("^\\| (?:↳ )?(.+?) \\| (\\d+)–(\\d+) \\|")
	var listed := 0
	var headings := 0
	for line: String in lines:
		if line.begins_with("##"):
			headings += 1
		var found := row.search(line)
		if found == null:
			continue
		listed += 1
		var title := found.get_string(1)
		var first := found.get_string(2).to_int()
		var heading := lines[first - 1].lstrip("# ").replace("|", "/") if first <= lines.size() else ""
		check_eq(heading, title, "dizindeki %d. satır (python3 tools/gdd_index.py)" % first)
	check_eq(listed, headings, "dizindeki bölüm sayısı (python3 tools/gdd_index.py)")
