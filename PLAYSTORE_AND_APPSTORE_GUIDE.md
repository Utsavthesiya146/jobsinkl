# JobsInKL Android & iOS Store Submission Guide

This project wraps `https://jobsinkl.com/` in a native Flutter shell so every job listing, login, employer dashboard, resume upload, blog, and pricing page stays **100% live-synced** with your website in real time.

## App Identity
- **App Name**: `JobsInKL`
- **Package / Bundle ID**: `com.jobsinkl.app`
- **Version**: `1.0.0+1` (`versionCode = 1`, `versionName = 1.0.0`)
- **Android Target / Min SDK**: `minSdk 24` (Android 7.0+), `targetSdk 35` (Android 15 — meets Google Play requirement), `compileSdk 36`
- **iOS Deployment Target**: `15.0+`

## Included Native Features
- **Live Sync**: Directly loads `https://jobsinkl.com/` with persistent cookies & sessions.
- **Branded Splash & App Icons**: Generated from JobsInKL brand assets for all Android adaptive icon densities and all iOS AppIcon sizes (`1024x1024` included).
- **Pull-to-Refresh & Top Progress Indicator**: Smooth native refresh and load progress bar.
- **Offline Screen & Auto-Reconnect**: Detects lost connection and automatically reloads when internet returns.
- **Smart Link Routing**: Keeps `jobsinkl.com` and payment gateways (Razorpay, Stripe, Paytm, PhonePe, Cashfree, PayU) in-app on Android; opens `tel:`, `mailto:`, `sms:`, `whatsapp:`, `upi://`, downloads, and external links in native apps. On iOS only, Pricing, Plan, Payments, and checkout routes are automatically hidden/blocked for App Store Guideline 3.1.1 compliance.
- **File Uploads**: Supports `<input type="file">` for resume/document/logo uploads on Android and iOS.
- **Hardware Back Navigation**: Navigates WebView history before showing a double-back exit prompt.

---

## 1. Google Play Store Submission (Ready Now)

Your signed release artifacts are in `release_builds/`:
- **Play Store Bundle (`.aab`)**: `release_builds/JobsInKL-playstore.aab`
- **Direct Install APK (`.apk`)**: `release_builds/JobsInKL-release.apk`
- **Native Debug Symbols**: `release_builds/JobsInKL-native-debug-symbols.zip` (recommended to upload alongside the `.aab` in Play Console to avoid ANR/crash symbol warnings)

### Signing Keystore Backup (IMPORTANT)
Your Android release keystore was generated at `android/app/upload-keystore.jks` with config in `android/key.properties`:
- **Alias**: `upload`
- **Store / Key Password**: `JobsInKL#2026Store`

> Keep a secure backup of `android/app/upload-keystore.jks` and `android/key.properties`. Google Play requires all future app updates to be signed with the same upload key.

### Steps in Google Play Console
1. Create an app named **JobsInKL** in Google Play Console.
2. Go to **Release > Production** (or **Internal / Closed Testing** first) and upload `release_builds/JobsInKL-playstore.aab`.
3. Optionally upload `release_builds/JobsInKL-native-debug-symbols.zip` under **App bundle explorer > Downloads > Native debug symbols**.
4. Complete **App content** (Privacy Policy URL: `https://jobsinkl.com/privacy_policy`, Data Safety, Target Audience, etc.).
5. Add store screenshots, feature graphic (`1024x500`), and submit for review.

---

## 2. Apple App Store Submission (iOS Project Ready)

Because Apple requires Xcode on **macOS** to sign and compile an `.ipa` binary (cannot be compiled locally on Windows), the complete App Store-ready iOS Xcode project (`ios/Runner.xcworkspace`) and cloud CI configs are included.

### Pre-configured iOS Setup
- `ios/Runner/Info.plist`: App display name (`JobsInKL`), `ITSAppUsesNonExemptEncryption = false`, camera/photo/microphone/location usage descriptions, and URL query schemes (`tel`, `mailto`, `sms`, `whatsapp`, `https`, `http`).
- `ios/Runner.xcodeproj/project.pbxproj`: Bundle ID `com.jobsinkl.app`, iOS `15.0+`.
- `ios/Runner/Assets.xcassets/AppIcon.appiconset`: Full generated icon set (no alpha channel).

### Option A: Build on a Mac with Xcode
1. Copy the `d:\HB\jobsinkl` project folder to a Mac with Xcode and Flutter installed.
2. Run:
   ```bash
   flutter pub get
   cd ios && pod install && cd ..
   open ios/Runner.xcworkspace
   ```
3. In Xcode, select **Runner > Signing & Capabilities**, choose your **Apple Developer Team**, and keep Bundle Identifier `com.jobsinkl.app`.
4. Run **Product > Archive**, then click **Distribute App > App Store Connect** (or run `flutter build ipa --release`).

### Option B: Build in the Cloud Without a Mac (Codemagic / GitHub Actions)
- **Codemagic**: `codemagic.yaml` is already included at the project root. Connect this repo in Codemagic, link your App Store Connect API key under `codemagic`, and start the `JobsInKL iOS App Store Build` workflow to build and upload the signed `.ipa` directly to TestFlight / App Store Connect.
- **GitHub Actions**: `.github/workflows/ios-appstore.yml` is included for `macos-latest` builds.

