# 廣告試接：橫幅、全螢幕、看廣告換獎勵各一顆按鈕，畫面下方列出每一步的結果。
# 只用 Google 公開的測試廣告編號，不會產生真的廣告收入。
extends Control

# 環境變數 ADTEST_AUTO 設成 banner、full、reward 時，載入完自動播那一種，給雲端截圖用

const UNIT := {
	"banner": "ca-app-pub-3940256099942544/2934735716",
	"full": "ca-app-pub-3940256099942544/4411468910",
	"reward": "ca-app-pub-3940256099942544/1712485313",
}

var log_label: Label
var buttons := {}
var banner: AdView
var full_ad: InterstitialAd
var reward_ad: RewardedAd
var full_loader: InterstitialAdLoader
var reward_loader: RewardedAdLoader
var rewards := 0
var lines: Array[String] = []
var auto := OS.get_environment("ADTEST_AUTO")


func _ready() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(40, 100)
	box.size = Vector2(640, 800)
	box.add_theme_constant_override("separation", 20)
	add_child(box)
	for b in [["banner", "橫幅：顯示／收掉", toggle_banner], ["full", "全螢幕廣告", show_full], ["reward", "看廣告換獎勵", show_reward]]:
		var btn := Button.new()
		btn.text = b[1]
		btn.custom_minimum_size = Vector2(640, 110)
		btn.add_theme_font_size_override("font_size", 36)
		btn.disabled = true
		btn.pressed.connect(b[2])
		box.add_child(btn)
		buttons[b[0]] = btn
	log_label = Label.new()
	log_label.add_theme_font_size_override("font_size", 24)
	log_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	log_label.custom_minimum_size = Vector2(640, 0)
	box.add_child(log_label)
	note("外掛 %s，Godot %s" % [MobileAds.get_version(), Engine.get_version_info()["string"]])
	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = func(_s: InitializationStatus) -> void:
		note("初始化完成")
		buttons["banner"].disabled = false
		if auto == "banner":
			toggle_banner()
		load_full()
		load_reward()
	MobileAds.initialize(listener)


func note(s: String) -> void:
	print("ADTEST ", s)
	lines.append(s)
	log_label.text = "\n".join(lines.slice(-14))


func toggle_banner() -> void:
	if banner:
		banner.destroy()
		banner = null
		note("橫幅收掉")
		return
	var ad_size := AdSize.get_current_orientation_anchored_adaptive_banner_ad_size(AdSize.FULL_WIDTH)
	note("橫幅尺寸 %d×%d dp" % [ad_size.width, ad_size.height])
	banner = AdView.new(UNIT["banner"], ad_size, AdPosition.BOTTOM)
	banner.ad_listener.on_ad_loaded = func() -> void:
		note("橫幅載入完成，高 %d px" % (banner.get_height_in_pixels() if banner else 0))
	banner.ad_listener.on_ad_failed_to_load = func(e: LoadAdError) -> void: note("橫幅載入失敗：%s" % e.message)
	banner.load_ad(AdRequest.new())


func load_full() -> void:
	buttons["full"].disabled = true
	var cb := InterstitialAdLoadCallback.new()
	cb.on_ad_failed_to_load = func(e: LoadAdError) -> void: note("全螢幕載入失敗：%s" % e.message)
	cb.on_ad_loaded = func(ad: InterstitialAd) -> void:
		full_ad = ad
		ad.full_screen_content_callback.on_ad_showed_full_screen_content = func() -> void: note("全螢幕打開")
		ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(e: AdError) -> void: note("全螢幕播放失敗：%s" % e.message)
		ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func() -> void:
			note("全螢幕關閉，回到遊戲")
			full_ad.destroy()
			full_ad = null
			load_full()
		note("全螢幕載入完成")
		buttons["full"].disabled = false
		if auto == "full":
			auto = ""
			show_full()
	full_loader = InterstitialAdLoader.new()
	full_loader.load(UNIT["full"], AdRequest.new(), cb)


func show_full() -> void:
	buttons["full"].disabled = true
	full_ad.show()


func load_reward() -> void:
	buttons["reward"].disabled = true
	var cb := RewardedAdLoadCallback.new()
	cb.on_ad_failed_to_load = func(e: LoadAdError) -> void: note("獎勵廣告載入失敗：%s" % e.message)
	cb.on_ad_loaded = func(ad: RewardedAd) -> void:
		reward_ad = ad
		ad.full_screen_content_callback.on_ad_showed_full_screen_content = func() -> void: note("獎勵廣告打開")
		ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(e: AdError) -> void: note("獎勵廣告播放失敗：%s" % e.message)
		ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func() -> void:
			note("獎勵廣告關閉，累計獎勵 %d 次" % rewards)
			reward_ad.destroy()
			reward_ad = null
			load_reward()
		note("獎勵廣告載入完成")
		buttons["reward"].disabled = false
		if auto == "reward":
			auto = ""
			show_reward()
	reward_loader = RewardedAdLoader.new()
	reward_loader.load(UNIT["reward"], AdRequest.new(), cb)


func show_reward() -> void:
	buttons["reward"].disabled = true
	var l := OnUserEarnedRewardListener.new()
	l.on_user_earned_reward = func(item: RewardedItem) -> void:
		rewards += 1
		note("拿到獎勵：%s ×%d" % [item.type, item.amount])
	reward_ad.show(l)
