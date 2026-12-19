@tool
extends EditorPlugin

var _exporter: AdsExport


func _enter_tree() -> void:
	_exporter = AdsExport.new()
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)
	_exporter = null


class AdsExport extends EditorExportPlugin:
	const Cfg = preload("res://scripts/ads_config.gd")

	func _get_name() -> String:
		return "RoyalAds"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["royal_ads/bin/RoyalAds-release.aar"])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["com.google.android.gms:play-services-ads:23.6.0"])

	func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, debug: bool) -> String:
		var id: String = Cfg.TEST_APP_ID if (debug or Cfg.APP_ID == "") else Cfg.APP_ID
		return '<meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="%s"/>\n' % id
