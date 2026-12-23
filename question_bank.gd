extends RefCounted
## Bank soal dibagi berdasarkan mutant:
## Mutant 1: kelas 1-4, Mutant 2: kelas 5-6,
## Mutant 3: kelas 7-9, Mutant 4: kelas 10-12.
## Soal pada setiap kelompok diacak sebelum digunakan.

var question_groups: Array = []
var order: Array = []
var active_mutant := -1


func _init() -> void:
	var file := FileAccess.open("res://data/questions.json", FileAccess.READ)

	if file == null:
		push_error("File res://data/questions.json tidak ditemukan.")
		return

	var json := JSON.new()
	var parse_error := json.parse(file.get_as_text())
	if parse_error != OK:
		push_error("questions.json tidak valid pada baris %d: %s" % [
			json.get_error_line(), json.get_error_message()
		])
		return

	var parsed = json.data
	if not (parsed is Dictionary):
		push_error("Format questions.json harus berupa Dictionary.")
		return

	question_groups.clear()
	for group_name in ["mutant_1", "mutant_2", "mutant_3", "mutant_4"]:
		var group_data = parsed.get(group_name, [])
		if not (group_data is Array):
			push_error("Data %s harus berupa Array." % group_name)
			question_groups.append([])
			continue

		var valid_questions: Array = []
		for question_index in range(group_data.size()):
			var item = group_data[question_index]
			if not (item is Dictionary):
				push_warning("%s soal ke-%d dilewati: format bukan Dictionary." % [group_name, question_index + 1])
				continue
			var question_text := str(item.get("q", "")).strip_edges()
			var answer_text := str(item.get("answer", "")).strip_edges()
			var wrong_answers = item.get("wrong", [])
			if question_text.is_empty() or answer_text.is_empty() or not (wrong_answers is Array) or wrong_answers.size() < 3:
				push_warning("%s soal ke-%d dilewati: q, answer, dan minimal 3 wrong wajib tersedia." % [group_name, question_index + 1])
				continue
			var normalized_wrong: Array = []
			for wrong in wrong_answers:
				var wrong_text := str(wrong).strip_edges()
				if not wrong_text.is_empty() and wrong_text != answer_text and not normalized_wrong.has(wrong_text):
					normalized_wrong.append(wrong_text)
			if normalized_wrong.size() < 3:
				push_warning("%s soal ke-%d dilewati: pilihan jawaban salah kurang dari 3." % [group_name, question_index + 1])
				continue
			valid_questions.append({
				"q": question_text,
				"answer": answer_text,
				"wrong": normalized_wrong
			})
		question_groups.append(valid_questions)

	for i in range(4):
		if question_groups[i].is_empty():
			push_error("Kelompok soal Mutant %d kosong atau tidak memiliki data valid." % (i + 1))


func next_question(mutant_index: int = 0) -> Dictionary:
	var group_index := clampi(mutant_index, 0, 3)
	if group_index >= question_groups.size():
		push_error("Kelompok soal Mutant %d tidak ditemukan." % (group_index + 1))
		return {
			"q": "Data soal tidak tersedia.",
			"choices": ["Data soal rusak", "Kembali"],
			"correct": 0
		}

	var questions: Array = question_groups[group_index]

	if questions.is_empty():
		push_error("Soal untuk Mutant %d belum tersedia." % (group_index + 1))
		return {
			"q": "Soal untuk mutant ini belum tersedia.",
			"choices": ["OK"],
			"correct": 0
		}

	if active_mutant != group_index or order.is_empty():
		order.clear()
		for i in range(questions.size()):
			order.append(i)
		order.shuffle()
		active_mutant = group_index

	var question_index: int = order.pop_back()
	var item: Dictionary = questions[question_index]
	var correct_answer := str(item.get("answer", ""))
	var choices: Array = [correct_answer]

	for wrong_answer in item.get("wrong", []):
		choices.append(str(wrong_answer))

	choices.shuffle()

	return {
		"q": str(item.get("q", "Soal tidak tersedia.")),
		"choices": choices,
		"correct": choices.find(correct_answer)
	}
