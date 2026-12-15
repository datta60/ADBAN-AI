# Cross-Platform Build & Verification Guide

ADBAN AI targets **Windows, macOS, Android, iOS, and Web**. All platforms cannot be compiled or verified from a single host OS.

## Platform Matrix

| Platform | Required Host OS | Required SDKs & Tools | Signing / Distribution | Key Permissions |
| :--- | :--- | :--- | :--- | :--- |
| **Web** | macOS, Linux, or Windows | Flutter SDK + Chrome | HTTPS + strict CSP | Browser Mic/Camera (HTTPS) |
| **macOS** | macOS | Full Xcode + CocoaPods + Flutter | Apple Developer ID + Notarization | Mic, Camera, Keychain, Accessibility (Phase 8) |
| **iOS** | macOS | Full Xcode + CocoaPods + Flutter | Apple Developer Provisioning Profile | Mic, Camera, APNs Notifications |
| **Android** | macOS, Linux, or Windows | Android Studio + Android SDK + JDK 17 | Upload Key + Play App Signing | `RECORD_AUDIO`, `CAMERA`, `POST_NOTIFICATIONS` |
| **Windows** | Windows 10/11 | Visual Studio 2022 (C++ Desktop) + Flutter + Python | Authenticode / MSIX cert | Mic, Camera, Credential Manager, `127.0.0.1` loopback |

## Phase 1 Verification Scope
- **Verified locally on this machine:** Backend Express + TypeScript tests (`npm test`, `npm run build`, live `/api/v1/health` check) and **Flutter Web** (`flutter analyze`, `flutter test`, `flutter build web`).
- **Not yet verified locally:** Android (requires Android SDK), iOS & native macOS (require full `Xcode.app`), and Windows (requires Windows runner/VM).
