# Firebase Foundation

## Scope and verified project setup

- Branch created from GitHub `main` before editing: `feat/firebase-foundation`.
- Project: `liqaa-app-49f38`; Android and iOS registered with the official FlutterFire CLI.
- Android package remains `com.example.liqaa_app`; iOS bundle remains `com.example.liqaaApp`.
- `lib/firebase_options.dart`, Android JSON and iOS plist were downloaded/generated from the registered Firebase apps. They contain public client configuration, not service-account credentials. Never add refresh tokens, service-account JSON, private keys, CLI debug logs, or recordings.
- Email/password provider verified enabled, password required, Firebase Auth subtype `FIREBASE_AUTH`. No Identity Platform upgrade, billing change, additional provider, Functions, Analytics or Storage activation was performed.
- Existing default Firestore database verified present in `nam5`, with `freeTier: true`. No database or child data was imported.
- Only Android/iOS are configured. Other platforms fail closed at authentication until explicitly configured. iOS deployment target is 15, required by the current Firebase SDK; iOS compilation requires macOS/Xcode and was not verified on Windows.

## Authentication and authorization

FlutterFire versions are pinned to `firebase_core 4.4.0`, `firebase_auth 6.1.4` and `cloud_firestore 6.1.2` for compatibility with this repository's existing Kotlin 2.2.20. The initially resolved Auth 7 release required Kotlin metadata 2.4, so it was replaced rather than upgrading the Android toolchain.

Production GetIt uses `FirebaseAuthRepo`; the former offline account store and fake authentication implementation have been removed. Firebase handles credentials and persistent authentication. Application sessions do not serialize tokens into SharedPreferences.

Registration creates `/profiles/{firebaseUid}` with `name`, `organization`, `requestedRole`, and server `createdAt`. Choosing specialist/parent records a request only. Authorization comes exclusively from the signed Firebase ID-token custom claim `role`; missing/unrecognized claims receive child access. Only a trusted administrator may assign `parent` or `specialist` with an Admin SDK in a separately secured environment. No admin credentials or client-side role-granting endpoint is included. Sign out/in after approval to refresh the role.

Login and restoration require a refreshed token and a server profile read. Missing profiles, network errors and SDK configuration errors cannot produce a successful application session. If Auth creation succeeds but profile creation fails, registration reports failure and signs out; the Auth account may remain and needs administrator-assisted profile repair before login. There is no fabricated fallback profile.

Password recovery uses `sendPasswordResetEmail` and Firebase's hosted email action handler. Old OTP and direct password-change routes redirect to the recovery request page, and their repository methods explicitly reject attempts. Logout clears the application session, resets loaded account repositories/cubits, and invokes Firebase `signOut`.

GoRouter checks deep links and refreshes on session changes. All product routes require a session. Specialist routes and case-linked training additionally require an authorized specialist claim. Navigation checks are defense in depth; Firestore rules remain the cloud boundary.

## Data isolation

World profiles/state, progress, cases, sessions, notes, assignments and attempt lists use account-prefixed local keys in production. Account switches reset the associated singleton repositories and cubits, so loaded data is not shared between accounts. Legacy unowned keys are left intact and never automatically adopted, uploaded or migrated. Local training remains local in Foundation; this is not a cloud migration of clinical data.

`firestore.rules` allows only validated owner profile get/create/update. List/delete, authorization fields, other users' profiles, clinical paths, child data and every unknown collection are denied. Even a specialist claim does not open clinical collections. `storage.rules` denies every object. No recording upload adapter exists.

## Deployment boundary and remaining work

**These rules have NOT been deployed. No production deploy or merge is authorized by this task.** Existing live project rules are not replaced by adding these files. Review and publish the rules in a separately authorized change before using this branch with real accounts or children. Until then, do not treat the live Firestore project as protected by the rules in this commit.

After rules are reviewed/published, verify Android and iOS on devices with synthetic accounts: registration/profile creation, wrong credentials, restart restoration, hosted email reset delivery, logout/back navigation, two-account isolation, specialist approval and rejection of direct foreign-document access. Real-project end-to-end profile/auth testing and email delivery were not claimed; automated authentication uses local emulators only. Do not upload old children or recordings to perform acceptance tests.

## Reproducible checks

```powershell
flutter pub get
flutter analyze
flutter test test/features/authentication test/features/splash test/features/specialist test/phase0_2/world_persistence_and_profiles_test.dart
npm ci --prefix test/firebase
firebase emulators:exec --only 'firestore,auth' --project demo-liqaa-foundation "npm --prefix test/firebase test"
flutter test
flutter build apk --debug
```

The emulator suite requires Java 21+ and available local ports 8287 (Firestore), 9297 (Auth). It uses a `demo-` project, synthetic `.invalid` accounts and no production credentials. It tests owner/cross-account permissions, field injection/role escalation, deny-by-default clinical paths, and real emulator registration/login/logout/email-link password reset. Flutter tests additionally cover the production repository's SDK calls, requested-role separation, failure handling, route protection, legacy-key isolation and account-switch memory reset. The JS test dependency override pins gRPC to its patched compatible line; `npm audit` reported zero vulnerabilities after installation.

## Actual validation results (2026-12-03)

- `flutter analyze --no-pub`: no issues.
- Targeted Flutter suite above: 34 passed, zero failed.
- Firestore/Auth emulator suite: 5 passed, zero failed (including real reset action-code confirmation and rejection of the old password).
- Full `flutter test`: 136 passed, 2 failed. The two failures are `yasser_master_rig_integration_test.dart` and `yasser_native_privacy_test.dart`, both unable to load `rive_native.dll` on this Windows host. No animation assets or training code were changed to bypass them.
- Android debug APK build: succeeded, exit code 0. Initial build diagnosed incompatible Kotlin metadata in the newest Auth SDK. The final build uses the compatible pinned FlutterFire versions and a command-scoped `ORG_GRADLE_PROJECT_kotlin.incremental=false` to avoid the existing cross-drive Kotlin cache failure (project on C:, pub cache on E:). No global Gradle setting was changed. APK is a local validation artifact, not deployed or committed.
- iOS build/device test: not run (Windows host).
- Live project: official app registrations, email/password configuration and default free-tier Firestore existence verified. No production test account, child data, record or deployed rule change was created.
- `npm audit`: zero vulnerabilities for the JS test dependencies after the compatible gRPC patch override.


Official references: [FlutterFire setup](https://firebase.google.com/docs/flutter/setup), [password authentication](https://firebase.google.com/docs/auth/flutter/password-auth), [security rules and authentication](https://firebase.google.com/docs/rules/rules-and-auth).
