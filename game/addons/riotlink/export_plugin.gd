@tool
extends EditorPlugin

var _p: Exporter


func _enter_tree() -> void:
	_p = Exporter.new()
	add_export_plugin(_p)


func _exit_tree() -> void:
	remove_export_plugin(_p)
	_p = null


class Exporter:
	extends EditorExportPlugin

	func _get_name() -> String: return "RiotLink"
	func _supports_platform(p: EditorExportPlatform) -> bool: return p is EditorExportPlatformAndroid
	func _get_android_libraries(_p: EditorExportPlatform, _debug: bool) -> PackedStringArray: return PackedStringArray(["riotlink/riotlink.aar"])

	func _get_android_manifest_element_contents(_p: EditorExportPlatform, _debug: bool) -> String:
		return """
	<uses-feature android:name="android.hardware.bluetooth" android:required="false" />
	<uses-feature android:name="android.hardware.touchscreen" android:required="false" />
	<uses-feature android:name="android.hardware.gamepad" android:required="false" />
	<uses-feature android:name="android.hardware.sensor.accelerometer" android:required="false" />
	<uses-feature android:name="android.hardware.location" android:required="false" />
	<!-- Android 12 and newer: nearby-devices permissions, asked for when you first host or join -->
	<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
	<uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation" />
	<uses-permission android:name="android.permission.BLUETOOTH_ADVERTISE" />
	<!-- Android 11 and older: classic Bluetooth, plus location, which those versions need to list nearby devices -->
	<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />
	<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />
	<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30" />
	<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" android:maxSdkVersion="30" />
"""

	# The 1.x app launched from .MainActivity. Keeping that name as the launcher entry means home-screen icons people
	# already have go on working after the update (the preset turns Godot's own launcher entry off).
	func _get_android_manifest_application_element_contents(_p: EditorExportPlatform, _debug: bool) -> String:
		return """
		<activity-alias
			android:name="io.github.upamanyu92.redlineriot.MainActivity"
			android:exported="true"
			android:targetActivity="com.godot.game.GodotApp">
			<intent-filter>
				<action android:name="android.intent.action.MAIN" />
				<category android:name="android.intent.category.DEFAULT" />
				<category android:name="android.intent.category.LAUNCHER" />
			</intent-filter>
		</activity-alias>
"""
