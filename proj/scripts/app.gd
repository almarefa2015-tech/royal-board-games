extends Node
## Autoload "App": language, saved settings and shared text.

var lang := "en"
var theme_id := 8
var bg_board := 0
var difficulty := 4   # 0..8 = levels 1..9
const LEVELS := 9


## 0 easy (levels 1-3), 1 medium (4-6), 2 hard (7-9)
func tier() -> int:
	return clampi(difficulty, 0, LEVELS - 1) / 3

var clock_minutes := 10 # 0 = no clock
var increment_seconds := 0
var move_seconds := 0 # per-move timer, 0 = off
var sound_on := true
var brightness := 0.4
var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var mode := "ai" # "ai", "local" or "online"
var online_side := 1
var net: Node
var ads: Node

## Firebase Realtime Database URL, e.g. https://royal-board-games-xxxx.firebasedatabase.app
const FIREBASE_URL := "https://royal-board-games-be7e0-default-rtdb.europe-west1.firebasedatabase.app"
var game := "chess"

const SAVE := "user://settings.cfg"

const TEXT := {
	"title": {"en": "Royal Board Games", "ar": "ألعاب الطاولة الملكية"},
	"chess": {"en": "Chess", "ar": "الشطرنج"},
	"backgammon": {"en": "Backgammon", "ar": "الطاولة"},
	"dominoes": {"en": "Dominoes", "ar": "الدومينو"},
	"soon": {"en": "Coming soon", "ar": "قريبًا"},
	"vs_ai": {"en": "vs Computer", "ar": "ضد الكمبيوتر"},
	"vs_local": {"en": "2 Players", "ar": "لاعبين على نفس الجهاز"},
	"online": {"en": "Online vs friend (soon)", "ar": "أونلاين ضد صاحبك (قريبًا)"},
	"easy": {"en": "Easy", "ar": "سهل"},
	"medium": {"en": "Medium", "ar": "متوسط"},
	"hard": {"en": "Hard", "ar": "صعب"},
	"material": {"en": "Material", "ar": "الخامة"},
	"play": {"en": "Play", "ar": "العب"},
	"back": {"en": "Menu", "ar": "القائمة"},
	"undo": {"en": "Undo", "ar": "تراجع"},
	"new": {"en": "New game", "ar": "دور جديد"},
	"white_turn": {"en": "White to move", "ar": "دور الأبيض"},
	"black_turn": {"en": "Black to move", "ar": "دور الأسود"},
	"your_turn": {"en": "Your move", "ar": "دورك"},
	"thinking": {"en": "Computer is thinking…", "ar": "الكمبيوتر بيفكر…"},
	"check": {"en": "Check!", "ar": "كش ملك!"},
	"checkmate_w": {"en": "Checkmate — White wins", "ar": "كش مات — الأبيض كسب"},
	"checkmate_b": {"en": "Checkmate — Black wins", "ar": "كش مات — الأسود كسب"},
	"you_win": {"en": "Checkmate — You win!", "ar": "كش مات — انت كسبت!"},
	"you_lose": {"en": "Checkmate — Computer wins", "ar": "كش مات — الكمبيوتر كسب"},
	"stalemate": {"en": "Draw — stalemate", "ar": "تعادل — الملك محاصر"},
	"fifty": {"en": "Draw — 50-move rule", "ar": "تعادل — قاعدة الـ50 نقلة"},
	"repetition": {"en": "Draw — repetition", "ar": "تعادل — تكرار النقلات"},
	"material_draw": {"en": "Draw — not enough pieces", "ar": "تعادل — القطع مش كفاية"},
	"promote": {"en": "Promote to", "ar": "رقّي العسكري إلى"},
	"queen": {"en": "Queen", "ar": "وزير"},
	"rook": {"en": "Rook", "ar": "طابية"},
	"bishop": {"en": "Bishop", "ar": "فيل"},
	"knight": {"en": "Knight", "ar": "حصان"},
	"choose_game": {"en": "Choose a game", "ar": "اختار اللعبة"},
	"mode": {"en": "Mode", "ar": "طريقة اللعب"},
	"level": {"en": "Level", "ar": "المستوى"},
	"clock": {"en": "Clock", "ar": "الوقت"},
	"no_clock": {"en": "No clock", "ar": "من غير وقت"},
	"min": {"en": "min", "ar": "دقيقة"},
	"settings": {"en": "Settings", "ar": "الإعدادات"},
	"close": {"en": "Close", "ar": "إغلاق"},
	"hint": {"en": "Hint", "ar": "تلميح"},
	"hint_ad": {"en": "Watch a short ad for another hint", "ar": "شاهد إعلانًا قصيرًا لتلميح إضافي"},
	"no_hints": {"en": "No more hints right now", "ar": "لا توجد تلميحات الآن"},
	"timeout_w": {"en": "Time's up — White wins", "ar": "الوقت خلص — الأبيض كسب"},
	"timeout_b": {"en": "Time's up — Black wins", "ar": "الوقت خلص — الأسود كسب"},
	"you_timeout": {"en": "Time's up — Computer wins", "ar": "وقتك خلص — الكمبيوتر كسب"},
	"ai_timeout": {"en": "Computer ran out of time — You win!", "ar": "وقت الكمبيوتر خلص — انت كسبت!"},
	"you": {"en": "You", "ar": "انت"},
	"computer": {"en": "Computer", "ar": "الكمبيوتر"},
	"white": {"en": "White", "ar": "الأبيض"},
	"black": {"en": "Black", "ar": "الأسود"},
	"sound_on": {"en": "Sound: On", "ar": "الصوت: شغال"},
	"sound_off": {"en": "Sound: Off", "ar": "الصوت: مقفول"},
	"brightness": {"en": "Brightness", "ar": "الإضاءة"},
	"online_play": {"en": "Online vs friend", "ar": "أونلاين ضد صاحبك"},
	"create_room": {"en": "Create room", "ar": "اعمل غرفة"},
	"join": {"en": "Join", "ar": "ادخل"},
	"room_code": {"en": "Room code", "ar": "كود الغرفة"},
	"share": {"en": "Send to friend", "ar": "ابعته لصاحبك"},
	"waiting_friend": {"en": "Waiting for your friend…", "ar": "مستنيين صاحبك يدخل…"},
	"your_code": {"en": "Your room code", "ar": "كود غرفتك"},
	"cancel": {"en": "Cancel", "ar": "إلغاء"},
	"connecting": {"en": "Connecting…", "ar": "بيتصل…"},
	"err_network": {"en": "No connection, try again", "ar": "مفيش اتصال، جرّب تاني"},
	"err_not_found": {"en": "Room not found", "ar": "الغرفة مش موجودة"},
	"err_room_full": {"en": "Room already started", "ar": "الغرفة اتلعب فيها خلاص"},
	"friend": {"en": "Friend", "ar": "صاحبك"},
	"friend_turn": {"en": "Friend's move", "ar": "دور صاحبك"},
	"friend_left": {"en": "Your friend left the game", "ar": "صاحبك خرج من الدور"},
	"friend_wins": {"en": "Checkmate — Friend wins", "ar": "كش مات — صاحبك كسب"},
	"friend_timeout": {"en": "Friend ran out of time — You win!", "ar": "وقت صاحبك خلص — انت كسبت!"},
	"you_timeout_f": {"en": "Time's up — Friend wins", "ar": "وقتك خلص — صاحبك كسب"},
	"share_text": {"en": "Play with me in Royal Board Games! Room code: ", "ar": "تعالى نلعب في ألعاب الطاولة الملكية! كود الغرفة: "},
	"total_time": {"en": "Game time", "ar": "وقت الدور كله"},
	"increment": {"en": "Bonus per move", "ar": "زيادة مع كل نقلة"},
	"move_timer": {"en": "Time per move", "ar": "وقت كل نقلة"},
	"none": {"en": "None", "ar": "من غير"},
	"sec": {"en": "s", "ar": "ث"},
	"done": {"en": "Done", "ar": "تمام"},
	"auto_move": {"en": "Time's up — a move was played for you", "ar": "وقت النقلة خلص — اتلعبت نقلة بدالك"},
	"roll": {"en": "Roll", "ar": "ارمي الزهر"},
	"roll_prompt": {"en": "roll the dice", "ar": "ارمي الزهر"},
	"no_moves": {"en": "No possible moves", "ar": "مفيش لعب ممكن"},
	"bg_you_win": {"en": "You win!", "ar": "انت كسبت!"},
	"bg_you_lose": {"en": "Computer wins", "ar": "الكمبيوتر كسب"},
	"white_wins": {"en": "White wins", "ar": "الأبيض كسب"},
	"black_wins": {"en": "Black wins", "ar": "الأسود كسب"},
	"dom_draw": {"en": "Draw a tile", "ar": "اسحب حجر"},
	"dom_pass": {"en": "Pass", "ar": "باس"},
	"dom_must_draw": {"en": "No tile fits — draw from the pile", "ar": "مفيش حجر ينفع — اسحب من الكومة"},
	"dom_must_pass": {"en": "No tile fits and the pile is empty — pass", "ar": "مفيش حجر ينفع والكومة خلصت — باس"},
	"dom_player1": {"en": "Player 1's turn", "ar": "دور اللاعب الأول"},
	"dom_player2": {"en": "Player 2's turn", "ar": "دور اللاعب التاني"},
	"dom_round_draw": {"en": "Blocked — round drawn", "ar": "اتقفلت — الجولة تعادل"},
	"dom_p1_round": {"en": "Player 1 wins the round", "ar": "اللاعب الأول كسب الجولة"},
	"dom_p2_round": {"en": "Player 2 wins the round", "ar": "اللاعب التاني كسب الجولة"},
	"dom_you_round": {"en": "You win the round", "ar": "انت كسبت الجولة"},
	"dom_opp_round": {"en": "You lose the round", "ar": "خسرت الجولة"},
	"dom_p1_match": {"en": "Player 1 wins the match!", "ar": "اللاعب الأول كسب الماتش!"},
	"dom_p2_match": {"en": "Player 2 wins the match!", "ar": "اللاعب التاني كسب الماتش!"},
	"dom_friend_wins": {"en": "Your friend wins", "ar": "صاحبك كسب"},
	"dom_next_round": {"en": "next round…", "ar": "الجولة الجاية…"},
	"dom_pile": {"en": "Pile", "ar": "الكومة"},
	"t0": {"en": "Red Epoxy & Gold", "ar": "إيبوكسي أحمر ودهب"},
	"t1": {"en": "Sea Resin", "ar": "ريزن البحر"},
	"t2": {"en": "Wood & Resin River", "ar": "خشب ونهر ريزن"},
	"t3": {"en": "Silver Glitter on Navy", "ar": "جليتر فضي على كحلي"},
	"t4": {"en": "Marble & Agate", "ar": "رخام وعقيق"},
	"t5": {"en": "Frosted Glass", "ar": "زجاج مطفي"},
	"t6": {"en": "Gold & Gunmetal", "ar": "دهب ومعدن غامق"},
	"t7": {"en": "Neon", "ar": "نيون"},
	"t8": {"en": "Classic", "ar": "كلاسيك"},
}

const THEME_COUNT := 9


func _ready() -> void:
	net = load("res://scripts/online.gd").new()
	add_child(net)
	ads = load("res://scripts/ads.gd").new()
	add_child(ads)
	for n in ["move", "capture", "pick", "check", "end", "click"]:
		_sounds[n] = load("res://sfx/%s.wav" % n)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	lang = "ar" if OS.get_locale_language() == "ar" else "en"
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK:
		theme_id = int(cfg.get_value("s", "theme", 8))
		bg_board = int(cfg.get_value("s", "bg_board", 0))
		if cfg.has_section_key("s", "level9"):
			difficulty = clampi(int(cfg.get_value("s", "level9", 4)), 0, LEVELS - 1)
		else:   # old 3-level save: easy/medium/hard -> 1/5/9
			difficulty = [0, 4, 8][clampi(int(cfg.get_value("s", "difficulty", 1)), 0, 2)]
		mode = str(cfg.get_value("s", "mode", "ai"))
		if mode == "online":
			mode = "ai"
		clock_minutes = int(cfg.get_value("s", "clock", 10))
		increment_seconds = int(cfg.get_value("s", "inc", 0))
		move_seconds = int(cfg.get_value("s", "move", 0))
		sound_on = bool(cfg.get_value("s", "sound", true))
		brightness = float(cfg.get_value("s", "brightness", 0.4))


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("s", "theme", theme_id)
	cfg.set_value("s", "bg_board", bg_board)
	cfg.set_value("s", "level9", difficulty)
	cfg.set_value("s", "mode", mode)
	cfg.set_value("s", "clock", clock_minutes)
	cfg.set_value("s", "inc", increment_seconds)
	cfg.set_value("s", "move", move_seconds)
	cfg.set_value("s", "sound", sound_on)
	cfg.set_value("s", "brightness", brightness)
	cfg.save(SAVE)


func t(key: String) -> String:
	if TEXT.has(key):
		return TEXT[key].get(lang, TEXT[key]["en"])
	return key


func is_rtl() -> bool:
	return lang == "ar"


func sfx(name: String, volume_db: float = 0.0) -> void:
	if not sound_on or not _sounds.has(name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _sounds[name]
			p.volume_db = volume_db
			p.pitch_scale = randf_range(0.97, 1.03)
			p.play()
			return
