# Open UV Bridge

[![License: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](https://github.com/Josh-702/uvpro-tak-bridge/blob/main/LICENSE)

Open UV Bridge is a free bridge between a Bluetooth KISS handheld and iTAK. iTAK cannot load plugins, so the app hosts a small TAK server on the phone. You import one data package. That server entry stays put when you have cell service and when you do not.

It is an open alternative to a closed Android-only radio relay. It is not affiliated with TAK, iTAK, or BTECH. The working name does not lead with those marks.

Josh Howard, WA7BRM (General), Las Vegas, Nevada. Licensed under [Apache-2.0](https://github.com/Josh-702/uvpro-tak-bridge/blob/main/LICENSE).

## What it does

- Connects to a UV-PRO (firmware 0.7.11 or newer) over the open BLE KISS service. The same bytes cover Mobilinkd, PicoAPRS, the Vero VR-N76, and the Radioddity GA-5WB. Android also falls back to Bluetooth Classic SPP KISS, which an iPhone cannot use. The on-air format is the same either way. See [docs/ON-AIR-FORMAT.md](docs/ON-AIR-FORMAT.md).
- Turns APRS positions, objects, items, status, and messages into CoT for iTAK, and turns your GeoChat into APRS messages.
- A TAK Portal data package is imported from Settings. iOS can unlock PKCS12 files that use PBE-SHA1-3DES. Packages made by `makeCert.sh` or `openssl -legacy` use `pbeWithSHA1And40BitRC2-CBC`, which iOS cannot read. That shows up as "certificate format not supported" and an OSStatus, not as a wrong password. Re-export with `openssl pkcs12 -export -certpbe PBE-SHA1-3DES -keypbe PBE-SHA1-3DES`. The pref may name the client certificate `certificateLocation` or `clientLocation`.
- Keeps iTAK on `127.0.0.1:17747` only. Offline, APRS is radio to radio and iTAK still has a map and chat. Online, the app also bridges to the TAK server you configure, queues while it is unreachable, and dedupes stations that show up on both paths.
- Will not transmit until you set a callsign. Your callsign goes out in the clear on every transmission. The default mode is team only: no APRS-IS, an empty digipeater path, and RF stations that are not on the team roster are dropped. Public APRS, with `WIDE1-1,WIDE2-1`, is available and off. Emergency encryption of the payload is off until you accept the Part 97 warning. The team shares one key by QR code. WA7BRM-7 is an example, not a default.
- On a UV-PRO the same Bluetooth link can run KISS and the radio's control service, so the app can show channel, volume, power, and battery, and offer next/previous channel from a notification.

## Radio setup

1. Update the handheld to firmware 0.7.11 or newer.
2. Menu, General Settings, KISS TNC, On.
3. Quit the vendor app. The radio keeps a single Bluetooth link. If it is busy, the bridge says so.
4. Install this app and iTAK.
5. Connect to the radio.
6. Tap **Add to iTAK** and import the zip. Do this once. Do not point iTAK at your upstream server. The bridge does that when the phone can reach it.
7. When you are ready to transmit, set your own callsign and SSID.

## Sharing the team key

Emergency encryption seals the APRS payload. It does not hide your callsign. Each phone creates its own key the first time you turn encryption on, so two phones cannot read each other until they hold the same key. The key never goes on the air. The on-air format is unchanged. See [docs/ON-AIR-FORMAT.md](docs/ON-AIR-FORMAT.md).

1. On the phone that has the key, open **Settings**, then **Team**.
2. Turn on **Emergency encryption** and accept the warning, or tap **New team key** if a key already exists and the team has agreed to rotate.
3. Tap **Show team key QR**. The screen says that anyone who scans the code can read the team's encrypted traffic. Leave that screen up. Do not photograph it.
4. Read the check code aloud. It looks like `A1B2 C3D4`. It is not the key. Both phones show the same code when they hold the same key.
5. On the other phone, open **Settings**, **Team**, **Scan a team key**, and point the camera at the QR code. The first time, iOS asks to use the camera. That permission is only for this scan.
6. Compare the check code in the confirmation with the code you just heard. If this phone already has a different key, the button says **Replace**. The previous key stays on the phone so older packets still open. If the codes do not match what you heard, tap **Cancel**.
7. If the camera cannot be used, tap **Share as text** or **Copy key text** on the first phone. Copy stays on that phone and expires after two minutes. On the other phone tap **Paste a team key**. The text starts with `UVBKEY1.` and it is the key. Do not put it in a log, a photo, or a message to anyone outside the team.

A malformed code or paste is rejected and the stored key is left alone. The key is kept in the keychain. The encryption audit records only that the switch was turned on or off.

## Build

Swift package, on Linux or a Mac:

```sh
swift test
```

iOS app (needs Xcode, or the cloud Mac in [docs/RELEASE-NO-MAC.md](docs/RELEASE-NO-MAC.md)):

```sh
brew install xcodegen
xcodegen generate
open OpenUVBridge.xcodeproj
```

The generated project is not committed. Android:

```sh
cd android
./gradlew test assembleDebug
```

There is no Xcode on the machine where this tree was first tested. `swift test` passed there with Swift 6.2.3. The iOS target is source-complete and is compiled by the macOS CI job with signing turned off until you add the TestFlight secrets. The Android debug APK is built by `.github/workflows/android.yml`.

## Docs

- [Architecture](docs/ARCHITECTURE.md)
- [Testing, the iTAK background spike, and the TestFlight checklist](docs/TESTING.md)
- [Releasing without a Mac](docs/RELEASE-NO-MAC.md)
- [Contributing and the DCO](CONTRIBUTING.md)

## References

Protocol behavior follows the public specs, not copied code.

- BLE KISS: [hessu/aprs-specs BLE-KISS-API.md](https://github.com/hessu/aprs-specs/blob/master/BLE-KISS-API.md)
- Why a local server instead of a plugin: [Meshtastic, No Plugins, No Problem](https://meshtastic.org/blog/tak-server-integration-ios/) (ideas only; their iOS app is GPL-3.0)
- APRS 1.0.1 and [WB4APR's Mic-E examples](https://www.aprs.org/aprs12/mic-e-examples.txt)
- Part 97, including 47 CFR 97.113 on encryption and identification

Apache-2.0 and MIT projects that were useful as references, and were not copied: khusmann/benlink, Ylianst/HTCommander, flighttactics/SwiftTAK, snstac/aprscot, darksteal/BTECH-Relay. atakmaps/TAK-UV-CORE is Commons Clause and was not used.
