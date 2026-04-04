# Smart Khaata

Smart Khaata is a Flutter app for managing customer ledger entries with online and offline support, sync, and Google Drive backup.

## Features

- Customer and entry management
- Offline-first data handling with later sync
- Dashboard, entries, and settings pages
- Dark mode
- Haptic feedback controls (including offline haptic alerts)
- Google Drive backup integration

## Clone Project

```bash
git clone https://github.com/bhavneetv/khaatabook
cd khaatabook
```

## Local Development Setup

1. Install Flutter SDK and platform tools:
- Android: Android Studio + Android SDK
- iOS: Xcode (macOS only)

2. Create `.env` from `example.env` and fill values:

```bash
cp example.env .env
```

3. Install packages:

```bash
flutter pub get
```

4. Run app in debug mode:

```bash
flutter run
```

## Build App

### Android release APK

```bash
flutter build apk --release
```

### Android App Bundle (Play Store)

```bash
flutter build appbundle --release
```

### iOS release build (macOS only)

```bash
flutter build ios --release
```

For App Store distribution, open the iOS project in Xcode, configure signing, then archive and upload.

## Security Notes

- Never commit real secrets to git.
- Keep `.env` local only.
- Rotate any key that was accidentally exposed.
