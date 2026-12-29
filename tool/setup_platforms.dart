// Adds the permissions this app needs to the files `flutter create` generates.
// Run from the project root, after `flutter create`:
//   dart run tool/setup_platforms.dart
import 'dart:io';

void main() {
  _android();
  _ios();
}

void _android() {
  final manifest = File('android/app/src/main/AndroidManifest.xml');
  if (!manifest.existsSync()) {
    stdout.writeln('Android: no manifest found, skipped (run `flutter create .` first).');
    return;
  }
  var xml = manifest.readAsStringSync();
  const perms = [
    'INTERNET', // needed for any socket, even local-only ones
    'ACCESS_NETWORK_STATE',
    'ACCESS_WIFI_STATE',
    'CHANGE_WIFI_MULTICAST_STATE',
    'RECORD_AUDIO',
    'MODIFY_AUDIO_SETTINGS',
  ];
  final missing = perms
      .where((p) => !xml.contains('android.permission.$p"'))
      .map((p) => '    <uses-permission android:name="android.permission.$p"/>')
      .join('\n');
  if (missing.isNotEmpty) {
    xml = xml.replaceFirstMapped(
        RegExp(r'<manifest[^>]*>'), (m) => '${m[0]}\n$missing');
    manifest.writeAsStringSync(xml);
  }
  stdout.writeln('Android: permissions OK.');

  // The audio plugins need Android 7.0+ (API 24).
  for (final path in ['android/app/build.gradle.kts', 'android/app/build.gradle']) {
    final f = File(path);
    if (!f.existsSync()) continue;
    final src = f.readAsStringSync();
    if (src.contains('flutter.minSdkVersion')) {
      f.writeAsStringSync(src.replaceAll('flutter.minSdkVersion', '24'));
      stdout.writeln('Android: minSdk set to 24 in $path.');
    }
  }

  _raisePluginCompileSdk();
}

const _compileSdkMarker = '// offline_talk: raise plugin compileSdk';

// Some plugins (flutter_pcm_sound) compile against an Android SDK that is
// too old for the AndroidX libraries they pull in. Raise it for every plugin.
void _raisePluginCompileSdk() {
  const kts = '''
$_compileSdkMarker
subprojects {
    val raiseCompileSdk = {
        extensions.findByType(com.android.build.api.dsl.LibraryExtension::class.java)?.let {
            if ((it.compileSdk ?: 0) < 36) it.compileSdk = 36
        }
    }
    if (state.executed) raiseCompileSdk() else afterEvaluate { raiseCompileSdk() }
}

''';
  const groovy = '''
$_compileSdkMarker
subprojects { p ->
    def raise = {
        if (p.plugins.hasPlugin('com.android.library') && (p.android.compileSdk ?: 0) < 36) {
            p.android.compileSdk = 36
        }
    }
    if (p.state.executed) raise() else p.afterEvaluate { raise() }
}

''';
  for (final entry in {
    'android/build.gradle.kts': kts,
    'android/build.gradle': groovy,
  }.entries) {
    final f = File(entry.key);
    if (!f.existsSync()) continue;
    var src = f.readAsStringSync();
    if (src.contains(_compileSdkMarker)) return;
    // Must come before Flutter's `evaluationDependsOn(":app")` block.
    final i = src.indexOf('subprojects');
    src = i < 0 ? src + entry.value : src.substring(0, i) + entry.value + src.substring(i);
    f.writeAsStringSync(src);
    stdout.writeln('Android: plugin compileSdk raised to 36 in ${entry.key}.');
    return;
  }
}

void _ios() {
  final plist = File('ios/Runner/Info.plist');
  if (!plist.existsSync()) {
    stdout.writeln('iOS: no Info.plist found, skipped.');
    return;
  }
  var xml = plist.readAsStringSync();
  const entries = {
    'NSMicrophoneUsageDescription':
        'The microphone is used when you hold the talk button.',
    'NSLocalNetworkUsageDescription':
        'Used to connect directly to the other phone on your hotspot or Wi-Fi.',
  };
  final add = StringBuffer();
  entries.forEach((key, value) {
    if (!xml.contains('<key>$key</key>')) {
      add.write('\t<key>$key</key>\n\t<string>$value</string>\n');
    }
  });
  if (add.isNotEmpty) {
    final i = xml.lastIndexOf('</dict>');
    xml = xml.substring(0, i) + add.toString() + xml.substring(i);
    plist.writeAsStringSync(xml);
  }
  stdout.writeln('iOS: Info.plist keys OK.');
}
