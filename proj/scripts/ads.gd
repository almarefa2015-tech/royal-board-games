extends Node
## Ads manager: app-open ad at launch, interstitial every few finished games,
## rewarded ad to unlock extra hints. Silently does nothing without the plugin.

const Cfg = preload("res://scripts/ads_config.gd")
const GAMES_PER_INTERSTITIAL := 2
const FREE_HINTS := 3
const APP_OPEN_WAIT := 4.0

signal reward_granted

var plugin: Object
var games_done := 0
var hints_used := 0
var _launch_shown := false
var _launch_deadline := 0.0
var _reward_pending := false


func _ready() -> void:
	if not Engine.has_singleton("RoyalAds"):
		return
	plugin = Engine.get_singleton("RoyalAds")
	plugin.connect("initialized", _on_init)
	plugin.connect("app_open_loaded", _on_app_open_loaded)
	plugin.connect("interstitial_closed", _load_interstitial)
	plugin.connect("rewarded_earned", func(): _reward_pending = true)
	plugin.connect("rewarded_closed", _on_rewarded_closed)
	plugin.connect("ad_failed", func(kind, msg): print("ad failed ", kind, " ", msg))
	_launch_deadline = Time.get_ticks_msec() / 1000.0 + APP_OPEN_WAIT
	plugin.init()


func _id(real: String, test: String) -> String:
	return real if (real != "" and not OS.is_debug_build()) else test


func _on_init() -> void:
	plugin.loadAppOpen(_id(Cfg.APP_OPEN, Cfg.TEST_APP_OPEN))
	_load_interstitial()
	_load_rewarded()


func _on_app_open_loaded() -> void:
	# Only right after launch; never pop up later in the middle of things.
	if _launch_shown:
		return
	_launch_shown = true
	if Time.get_ticks_msec() / 1000.0 <= _launch_deadline:
		plugin.showAppOpen()


func _load_interstitial() -> void:
	if plugin:
		plugin.loadInterstitial(_id(Cfg.INTERSTITIAL, Cfg.TEST_INTERSTITIAL))


func _load_rewarded() -> void:
	if plugin:
		plugin.loadRewarded(_id(Cfg.REWARDED, Cfg.TEST_REWARDED))


## Call when a game finishes or the player starts a new one after playing.
func game_finished() -> void:
	games_done += 1
	if plugin and games_done % GAMES_PER_INTERSTITIAL == 0 and plugin.isInterstitialReady():
		plugin.showInterstitial()


func new_game_started() -> void:
	hints_used = 0


func free_hints_left() -> int:
	return maxi(0, FREE_HINTS - hints_used)


func can_watch_for_hint() -> bool:
	return plugin != null and plugin.isRewardedReady()


## Spend a free hint. Returns false when none are left.
func use_free_hint() -> bool:
	if plugin == null:
		return true # no ads available: hints stay free
	if hints_used < FREE_HINTS:
		hints_used += 1
		return true
	return false


func watch_for_hint() -> void:
	if can_watch_for_hint():
		_reward_pending = false
		plugin.showRewarded()


func _on_rewarded_closed() -> void:
	_load_rewarded()
	if _reward_pending:
		_reward_pending = false
		reward_granted.emit()
