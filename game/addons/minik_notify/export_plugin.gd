@tool
extends EditorPlugin
## Registers the MinikNotify native plugins with the exporters:
##  - Android: AAR (Godot plugin v2) from bin/MinikNotify.aar (needs the Gradle build).
##  - iOS: static library built by CI (plugins/ios), see ios/MinikNotify.gdip.

var _exporter: EditorExportPlugin


func _enter_tree() -> void:
	_exporter = MinikNotifyExport.new()
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)
	_exporter = null


class MinikNotifyExport extends EditorExportPlugin:
	const AAR := "res://addons/minik_notify/bin/MinikNotify.aar"

	func _get_name() -> String:
		return "MinikNotifyExport"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		return PackedStringArray([AAR])
