extends RefCounted

static func forest() -> Array:
	return [
		_task("grove_roots", "Коріння біля нори", Vector2(151, 446), [
			_press(151, 446, "E · Виштовхнути шишку"), _land(192, 449, "Дістанься відкритої схованки")]),
		_task("grove_leaves", "Схил із листям", Vector2(550, 385), [
			_land(548, 385, "Застрибни на уступ за листям")]),
		_task("grove_hollow", "Дупло сови", Vector2(691, 317), [
			_press(692, 317, "E · Відкрити короткий шлях")]),
		_task("grove_canopy", "Клітка в кронах", Vector2(865, 176), [
			_press(744, 317, "E · Відпустити засув на нижній гілці"),
			_story(865, 176, "Піднімися до дверцят клітки")]),
		_task("grove_ravine", "Східний яр", Vector2(1710, 452), [])
	]

static func basin() -> Array:
	return [
		_task("basin_driftwood", "Підмитий берег", Vector2(689, 414), [
			_land(695, 414, "Застрибни на рухому колоду", 39.0)]),
		_task("basin_mooring", "Опора серед води", Vector2(943, 408), [
			_press(944, 408, "E · Відпустити зачіп переправи")]),
		_task("basin_channel", "Широке русло", Vector2(1835, 422), []),
		_task("basin_tracks", "Сліди на мулі", Vector2(1978, 422), [
			_press(1978, 422, "E · Оглянути сліди"), _land(2130, 383, "Знайди схованку далі вздовж берега")]),
		_task("basin_cage", "Клітка під старим деревом", Vector2(2470, 381), [
			_press(2386, 381, "E · Витягнути засув із сухого боку"),
			_story(2470, 381, "Повернися до дверцят клітки")])
	]

static func understory() -> Array:
	return [
		_task("roots_loose", "Сухий корінь", Vector2(247, 410), [
			_press(247, 410, "E · Опустити застряглу гілку"),
			_land(327, 346, "Піднімися на гілку за монетою")]),
		_task("roots_fork", "Розвилка під корінням", Vector2(532, 368), [
			_land(533, 368, "Оглянь розвилку з верхнього кореня"),
			_press(605, 448, "S / ↓ · Під коренем, E · Відкрити схованку")]),
		_task("roots_thorns", "Ожина в улоговині", Vector2(1045, 426), [
			_land(1045, 426, "Перестрибни ожину й приземлися за нею", 37.0)]),
		_task("roots_upper", "Верхній корінь", Vector2(1270, 271), [
			_press(1270, 271, "E · Відпустити гілку над розломом")]),
		_task("roots_gate", "Вихід до води", Vector2(1860, 407), [
			_press(1860, 407, "E · Підняти засув із боку тунелю")])
	]

static func moss_creek() -> Array:
	return [
		_task("moss_bank", "Нанос біля струмка", Vector2(400, 444), [
			_press(400, 444, "E · Розгребти гілки біля води")]),
		_task("moss_ferns", "Зарості папороті", Vector2(846, 434), [
			{"at": Vector2(846, 434), "mode": "crouch", "hint": "S / ↓ · Прокрадись під папороттю"}]),
		_task("moss_stones", "Промоїна", Vector2(1735, 438), [
			_land(1735, 438, "Перестрибни промоїну й приземлися на дальньому березі", 36.0)]),
		_task("moss_crown", "Гілки над водою", Vector2(2555, 305), [
			_land(2555, 305, "Застрибни на середню гілку", 38.0)]),
		_task("moss_lookout", "Гребінь над струмком", Vector2(3975, 422), [
			_press(3975, 422, "E · Відкрити коротку стежку до Підліску")])
	]

static func forest_puzzles(terraces: bool) -> Array:
	var prefix := "terrace_" if terraces else "reed_"
	if terraces:
		return [
			_task(prefix + "0", "", Vector2(510, 440), [_press(410, 440, ""), _land(625, 370, "", 36.0)]),
			_task(prefix + "1", "", Vector2(1180, 440), [_land(1060, 374, "", 35.0), _press(1280, 440, "")]),
			_task(prefix + "2", "", Vector2(1910, 440), [_press(1790, 440, ""), _press(1995, 440, "")]),
			_task(prefix + "3", "", Vector2(2740, 440), [_land(2560, 375, "", 33.0), _land(2760, 311, "", 32.0)]),
			_task(prefix + "4", "", Vector2(3500, 440), [_press(3380, 440, ""), _press(3600, 440, "")])
		]
	return [
		_task(prefix + "0", "", Vector2(510, 440), [_press(415, 440, "")]),
		_task(prefix + "1", "", Vector2(1180, 440), [_press(1000, 440, ""), _press(1230, 440, "")]),
		_task(prefix + "2", "", Vector2(1910, 440), [
			{"at": Vector2(1810, 440), "mode": "crouch", "hint": "", "radius": 34.0},
			_press(1980, 440, "")]),
		_task(prefix + "3", "", Vector2(2690, 440), [_land(2535, 368, "", 34.0), _land(2735, 309, "", 33.0)]),
		_task(prefix + "4", "", Vector2(3500, 440), [_press(3380, 440, ""), _land(3595, 370, "", 34.0)])
	]

static func station() -> Array:
	return [
		_task("station_ramp", "Підхід до станції", Vector2(293, 452), [
			_press(293, 452, "E · Опустити рампу")]),
		_task("station_deck", "Нижній настил", Vector2(537, 374), [
			_press(537, 374, "E · Посунути вантажну платформу"),
			_land(704, 374, "Дійди до вільного краю настилу")]),
		_task("station_counterweight", "Зал із противагою", Vector2(1002, 433), [
			_press(1002, 433, "E · Запустити підвіску"),
			_land(998, 262, "Стань на підвіску у верхній точці", 23.0)]),
		_task("station_gallery", "Верхня галерея", Vector2(640, 177), [
			_land(649, 177, "Піднімися потрійним стрибком", 44.0)]),
		_task("station_mother", "Клітка мами", Vector2(815, 177), [
			_press(714, 177, "E · Підняти засув галереї"),
			_story(815, 177, "Підійди до клітки")])
	]

static func factory() -> Array:
	return [
		_task("factory_entry", "Вхідний цех", Vector2(291, 438), [
			_press(291, 438, "E · Підняти ґрати проходу")]),
		_task("factory_upper", "Верхня галерея", Vector2(502, 174), []),
		_task("factory_channel", "Канал", Vector2(729, 438), [
			_press(729, 438, "E · Опустити місток з дальнього боку")]),
		_task("factory_steam", "Другий перемикач", Vector2(840, 438), []),
		_task("factory_pump", "Насосна зала", Vector2(1406, 438), [])
	]

static func _task(id: String, title: String, anchor: Vector2, steps: Array) -> Dictionary:
	return {"id": id, "title": title, "anchor": anchor, "steps": steps}

static func _press(x: float, y: float, hint: String) -> Dictionary:
	return {"at": Vector2(x, y), "mode": "press", "hint": hint}

static func _land(x: float, y: float, hint: String, radius := 24.0) -> Dictionary:
	return {"at": Vector2(x, y), "mode": "land", "hint": hint, "radius": radius}

static func _story(x: float, y: float, hint: String) -> Dictionary:
	return {"at": Vector2(x, y), "mode": "story", "hint": hint}
