# Offline Talk

Two phones talk to each other with **no internet and no mobile data**: text chat plus
hold-to-talk live voice (walkie-talkie style). Works on Android and iPhone, in any mix.

## How people use it

1. Phone A turns on its **Wi-Fi hotspot** in system settings. Mobile data can stay off.
2. Phone B joins that hotspot in its Wi-Fi settings.
3. Phone A opens the app and taps **Host**. Phone B taps **Join** and picks the host
   (found automatically, or "Phone sharing this hotspot", or by typing the address
   shown on Phone A).
4. Chat, or hold the mic button to talk.

Both phones on the same Wi-Fi router works too.

## Why hotspot and not Bluetooth

An iPhone and an Android phone can't open a Bluetooth link that carries live voice:
iOS blocks Classic Bluetooth for apps, and Bluetooth Low Energy is too slow for audio.
A hotspot works between any two phones and is much faster. Apps also can't switch the
hotspot on themselves, which is why step 1 happens in system settings.

## Get it on your phone without building

Every push to `main` builds both apps on GitHub. Open the repo's **Actions** tab,
click the latest **Build apps** run, and download from **Artifacts**
(you must be signed in to GitHub). Each download is a zip: unzip it first.

- **Android:** `offline-talk-android` contains `app-release.apk`. Copy it to the phone,
  tap it, and allow "Install unknown apps" when asked.
- **iPhone:** `offline-talk-ios` contains `offline-talk-unsigned.ipa`. On Windows, install
  iTunes (from apple.com) and Sideloadly, plug in the iPhone, drag the `.ipa` into
  Sideloadly and sign in with your Apple ID. On the iPhone, turn on
  Settings → Privacy & Security → Developer Mode, then trust your Apple ID under
  Settings → General → VPN & Device Management. With a free Apple ID the app must be
  reinstalled every 7 days.

## Build it

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) and Android
Studio (for Android). Building for iPhone needs a Mac with Xcode.

```
cd offline_talk
flutter create --platforms=android,ios --org com.offlinetalk .
dart run tool/setup_platforms.dart
flutter pub get
flutter run
```

`flutter create .` adds the `android/` and `ios/` folders without touching `lib/`.
The setup script then adds microphone and local-network permissions and sets Android's
minimum version to 7.0.

Release APK for sharing with friends: `flutter build apk --release`
(output in `build/app/outputs/flutter-apk/app-release.apk`).

## How it works

| File | Job |
| --- | --- |
| `lib/discovery.dart` | Host sends a UDP beacon every second on port 45455; Join listens for it. |
| `lib/connection.dart` | One TCP connection on port 45454 with a name handshake. |
| `lib/protocol.dart` | Frames: `[type][length][payload]` for text, audio and talk start/stop. |
| `lib/voice.dart` | Mic → 16 kHz mono PCM chunks → sent live → played on the other phone. |
| `lib/screens/` | Home, Host, Join and Chat screens. |

## Known limits

- **iPhone auto-discovery:** iOS needs a special Apple entitlement for UDP broadcast,
  so an iPhone may not show up in (or see) the "found nearby" list. The hotspot-owner
  button and typed address still work.
- **One-to-one only:** the host accepts one friend at a time.
- **Not encrypted:** traffic stays on your local hotspot, but anyone on that same
  hotspot could capture it.
- **Range:** about the range of Wi-Fi, roughly 30–50 m in open space.
