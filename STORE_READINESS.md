# Store Readiness

Status of App Store / Play submission requirements for the AI Expense Splitter.

## Done in code

- **Data deletion** — Settings → "Delete all data" wipes the local Drift DB
  (`AppDatabase.wipeAllData`). Since there are no accounts and no cloud storage,
  this + uninstall fully satisfies data-deletion expectations.
- **iOS App Tracking Transparency** — prompt requested after first frame
  (`AdsService.requestTracking`); `NSUserTrackingUsageDescription` set. AdMob
  serves non-personalized ads unless the user authorizes tracking.
- **iOS permission strings** — camera + photo library (receipt scan), tracking.
- **iOS Privacy Manifest** — `ios/Runner/PrivacyInfo.xcprivacy` declares tracking,
  the advertising device-id collection, and required-reason APIs.
- **App icons** — generated for Android (incl. adaptive) and iOS via
  `flutter_launcher_icons` from `assets/icon/app_icon.png` (placeholder art).
- **No secrets in the binary** — the Claude key lives only on the gateway; the
  RevenueCat *public* key is injected via `--dart-define`.
- **Android target** — uses Flutter-managed `targetSdkVersion` (currently API 35,
  Play-compliant).

## Manual steps before release

1. **Xcode: add `PrivacyInfo.xcprivacy` to the Runner target.** The file exists
   but must be added to the target's "Copy Bundle Resources" in Xcode so it ships.
2. **Bundle identifiers** — change from the default `com.example.*`
   (`android/app/build.gradle.kts` `applicationId`, iOS `PRODUCT_BUNDLE_IDENTIFIER`).
3. **Real AdMob ids** — replace Google's test app id + banner unit id
   (`AndroidManifest.xml`, iOS `Info.plist`, `AdsService.bannerAdUnitId`).
4. **RevenueCat** — create the `premium` entitlement + products; ship the public
   SDK key via `--dart-define=REVENUECAT_KEY=...`.
5. **Gateway `ANTHROPIC_API_KEY`** — set on the deployed Laravel gateway; point the
   app at it with `--dart-define=AI_GATEWAY_URL=https://...`. Turn
   `ENTITLEMENT_DEV_BYPASS` **off** in production.
6. **App icon art** — replace the placeholder `assets/icon/app_icon.png` and
   re-run `dart run flutter_launcher_icons`.

## Store privacy disclosures

- **Apple privacy "nutrition label":** *Identifiers → Device ID*, linked to the
  user = No, **used for tracking = Yes**, purpose = Third-Party Advertising. No
  other data is collected (expenses never leave the device).
- **Play Data Safety:** No personal/financial data collected or shared by the app.
  AdMob collects a device advertising id for ads. Data is **not** stored on a
  server by us. Users can delete all in-app data (Settings → Delete all data).
