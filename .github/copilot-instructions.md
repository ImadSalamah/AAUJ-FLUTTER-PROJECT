# Copilot Instructions — Dental Clinic Management System (DCMS-AAUJ)

**Quick Summary**: Feature-first Flutter app with 7 role-based modules (Admin, Doctor, Nurse, Secretary, Student, Security, Radiology). Provider-based state management, JWT auth, Firebase hosting, Arabic localization. Complex medical domain with loose coupling between UI and business logic.

## Quick Start

### **Build & Run Locally**
```bash
# Install dependencies
flutter pub get

# Run on mobile device/emulator
flutter run

# Run on web
flutter run -d chrome

# Build for production
flutter build web          # → build/web/ (Firebase hosting)
flutter build apk --release
flutter build ios --release
```

### **Code Style & Quality**
```bash
# Format code
dart format lib/

# Lint check (many checks disabled; see analysis_options.yaml)
flutter analyze

# Run tests (minimal coverage; see test/widget_test.dart)
flutter test
```

### **API Configuration**
- **Base URL**: Hardcoded to `https://dcs.aaup.edu` (no local dev fallback)
- **Auth**: JWT Bearer token stored in SharedPreferences at `authToken`
- **No token refresh**: 403 responses trigger app-wide logout via `TokenForbiddenNotifier`

---

## Architecture Overview

### **Folder Structure & Modules**

```
lib/
├── main.dart                    # App initialization, MultiProvider setup, route generation
├── startup_router.dart          # Route guard (auth check before rendering)
├── loginpage.dart               # Login form + UserRole enum (7 roles defined)
├── auth_service.dart            # Token/user persistence (SharedPreferences)
├── dashboard/                   # Role-specific dashboards + RoleGuard widget
│   ├── admin_dashboard.dart     # Admin navigation
│   ├── doctor_dashboard.dart    # Doctor navigation
│   ├── [...7 role dashboards]
│   └── role_guard.dart          # Authorization widget (checks userData['ROLE'])
├── Admin/                       # Admin features (user mgmt, patient assignment, settings)
├── Doctor/                      # Doctor features (exams, student assignments, X-ray reviews)
├── Student/                     # Student features (patient booking, exams, X-ray uploads)
├── Secretry/                    # [Note: typo] Secretary features (registration, approvals)
├── nurse/                       # Nurse features (patient tracking, vital monitoring)
├── radiology/                   # Radiology features (X-ray approvals, reports)
├── security/                    # Security features (appointment verification)
├── Shared/                      # Common components (WaitingListPage, layouts)
├── providers/                   # State management (LanguageProvider, SecretaryProvider, PatientProvider)
├── services/                    # API client, notifications, image processing
├── config/                      # ApiConfig.baseUrl and environment constants
├── utils/                       # Helpers (validators, error formatting, API response parsing)
└── widgets/                     # Reusable UI components
```

### **State Management**

| Provider | Scope | Usage |
|----------|-------|-------|
| **LanguageProvider** | Global (MultiProvider) | User language (ar/en), role, user metadata cache |
| **SecretaryProvider** | Global | Secretary-specific state (rarely used; consider refactor) |
| **PatientProvider** | Global | Patient list + search (unreliable; local `List<Map>` in state) |
| **Data in StatefulWidget** | Local | Most state lives here (anti-pattern; no clear separation) |

**Key Services** (not providers, just singletons):
- `AuthService`: Token/user persistence (SharedPreferences)
- `AuthHttpClient`: HTTP wrapper with JWT header injection + 403 listener
- `NotificationService`: Push notifications (minimal implementation)

### **Authorization Model**

1. **Role-Based Access**: 7 roles defined in `loginpage.dart` (`enum UserRole`)
   ```dart
   enum UserRole { admin, doctor, nurse, secretary, student, security, radiology }
   ```

2. **Route Guards**: `RoleGuard` widget wraps pages; checks `userData['ROLE']` at runtime
   - No compile-time safety; vulnerabilities possible if role enum updates aren't synchronized

3. **Feature Gating**: Some endpoints return `allowedFeatures` list (parsed but inconsistently enforced)

4. **No Permission System**: Role = full access to all role features (no granular permissions)

---

## Key Files to Understand First

| File | Purpose | Priority |
|------|---------|----------|
| [auth_service.dart](lib/auth_service.dart) | JWT token lifecycle, logout flow | 🔴 CRITICAL |
| [role_guard.dart](lib/dashboard/role_guard.dart) | Authorization gate for pages | 🔴 CRITICAL |
| [loginpage.dart](lib/loginpage.dart#L1-L30) | UserRole enum (single source of truth) | 🔴 CRITICAL |
| [main.dart](lib/main.dart) | MultiProvider setup, route generation | 🟠 IMPORTANT |
| [startup_router.dart](lib/startup_router.dart) | Initial route logic post-login | 🟠 IMPORTANT |
| [api_response_utils.dart](lib/utils/api_response_utils.dart) | Response wrapper parsing (critical for all API calls) | 🟠 IMPORTANT |
| [friendly_error.dart](lib/utils/friendly_error.dart) | User-facing error messages (en/ar) | 🟡 USEFUL |

---

## Development Workflow

### **Adding a New Feature**

1. **Determine ownership**: Which role should access it? (e.g., Doctor, Student, Admin)
2. **Create page**: `lib/{RoleName}/SomeFeaturePage.dart`
   - Wrap in `RoleGuard([UserRole.yourRole])` if different from parent
   - Use `AuthHttpClient` for API calls (injects JWT automatically)
3. **Add navigation**: Update dashboard sidebar or route in `main.dart`
4. **State management**:
   - If role-specific: use local `StatefulWidget` state
   - If shared across roles: add to `LanguageProvider` or new global provider
5. **Localization**: Add keys to `lib/assets/locale` (if locale files exist; currently implicit)
6. **Test**: Manual testing only (no automated tests currently)

### **Modifying Authorization**

⚠️ **Critical**: Role enum, RoleGuard checks, and backend must stay in sync.

1. Add role to `enum UserRole` in [loginpage.dart](lib/loginpage.dart)
2. Create dashboard: `lib/dashboard/{NewRole}Dashboard.dart`
3. Update `startup_router.dart` to route to new dashboard
4. Create role folder: `lib/{NewRole}/` with feature pages
5. Update backend API to recognize and return new role
6. Test login flow with all role types

### **Fixing a 403 Unauthorized**

- **Cause**: Token expired (no refresh mechanism) OR user role mismatch
- **Flow**: [AuthHttpClient](lib/services/) catches 403 → triggers `TokenForbiddenNotifier` → app navigates to login
- **Fix options**:
  1. Update backend to issue longer-lived tokens OR implement refresh endpoint
  2. Check that user's assigned role matches expected roles for the page
  3. Verify JWT structure: must contain sub (user ID) + roles claim (if used)

### **Testing Medical Workflows**

Most features require specific user roles + patient/doctor relationships. Without test credentials/staging env:
- Use production API (risky) OR
- Mock `AuthHttpClient.get()` responses in dev build OR
- Request staging credentials from backend team

---

## Code Conventions & Patterns

### **Naming**
- **Files**: `snake_case.dart` (mostly; some violations ignored)
- **Classes/Enums**: `PascalCase` (e.g., `AdminDashboard`, `UserRole`)
- **Methods/Variables**: `camelCase`; prefix private with `_`
- **Constants**: `camelCase` preferred, some `UPPER_CASE` (inconsistent)

### **API Response Parsing**

Standard pattern (seen in 100+ API calls):
```dart
final response = await AuthHttpClient.get(Uri.parse('$baseUrl/endpoint'));
final data = extractDataList(response.body); // Handles { data: [...] } or [...]
if (response.statusCode == 200) {
  // Process data
} else if (response.statusCode == 403) {
  // TokenForbiddenNotifier handles logout
} else {
  final msg = friendlyErrorMessage(response.statusCode, response.body);
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
```

### **Image Handling (Medical X-rays)**

Critical workflow for radiology features:
1. Capture via `image_picker` or `camera` package
2. Convert HEIC (iOS) → JPG via `heic_to_png_jpg` package
3. Compress via `flutter_image_compress`
4. Upload to API with multipart/form-data
5. Display via `cached_network_image` or `photo_view` (zoomable)

**Gotcha**: HEIC conversion fragile on Android; fallback to PNG/JPG only.

### **Error Messages**

Use `friendlyErrorMessage()` for all user-facing errors:
```dart
// ✅ Good
ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(content: Text(friendlyErrorMessage(statusCode, body)))
);

// ❌ Bad
ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(content: Text('Server error'))
);
```

---

## Known Issues & Gotchas

### **Critical Pitfalls**

| Issue | Impact | Workaround |
|-------|--------|-----------|
| **No token refresh** | User logged out after token expires (~1 hour) | Implement refresh endpoint on backend + update AuthService |
| **No offline mode** | App crashes if network unavailable | `connectivity_plus` imported but unused; implement caching layer |
| **State in StatefulWidget** | Hard to test, entangled business logic + UI | Extract service classes; migrate to Riverpod for testability |
| **Direct API calls in UI** | Duplicate error handling, hard to refactor | Create repository layer isolating API details |
| **Linting disabled** (`use_build_context_synchronously`) | Race conditions in routing | Re-enable lints, fix violations methodically |

### **Environment-Specific**

1. **Android Build**
   - NDK version **27.0.12077973** pinned (mismatch = cryptic build errors)
   - Fix: Update `android/app/build.gradle.kts` if NDK differs
   - Java 11 required (not 8)

2. **iOS Deployment**
   - Platform version **15.5** minimum
   - Pod dependencies may fail (corrupted cache):
     ```bash
     cd ios && rm -rf Pods Podfile.lock && pod install && cd ..
     ```

3. **HEIC Image Conversion**
   - Succeeds on iOS, may fail silently on Android
   - Test with JPG/PNG during development

4. **Firebase Hosting** (web only)
   - API redirect: `/api/**` → `https://dcs.aaup.edu/API` (302 redirect)
   - Check `firebase.json` for rewrite rules

### **Code Smells to Avoid**

- ❌ **Hardcoded colors**: `Color(0xFF2A7A94)` scattered across 50+ files → use theme constants
- ❌ **Race conditions in navigation**: `_saveRoute()` fires on every pop/push
- ❌ **Mixed roles in a single page**: Breaks RoleGuard; use separate pages per role
- ❌ **Validation only on client**: SQL injection patterns possible; always sanitize server-side
- ❌ **Unused imports**: `connectivity_plus`, some `permissions_handler` calls unused

---

## Testing & Debugging

### **Current Testing Coverage**
- ❌ Minimal: Only `test/widget_test.dart` exists (no actual tests)
- ⚠️ No unit tests for services, providers, or utilities
- ⚠️ No integration tests

### **Manual Testing Tips**

1. **Test role-based access**: Log in as each role, verify sidebar/features match role
2. **Test auth flow**: Token expiry (request long-lived token), logout, re-login
3. **Test API calls**: Monitor network tab in Chrome DevTools (web build)
4. **Test images**: Upload HEIC on iOS, JPG/PNG on Android/web
5. **Test offline**: Disable network, verify graceful failure (currently crashes)

### **Debug Builds**

```bash
# Enable verbose logging
flutter run -v

# Debug web in browser
flutter run -d chrome --profile  # or --debug for DevTools

# Inspect Redux/Provider state (no official DevTools integration yet)
# Use: Provider.of<LanguageProvider>(context, listen: false) in debug prints
```

### **Common Runtime Errors**

| Error | Cause | Solution |
|-------|-------|----------|
| `TokenForbiddenNotifier logout triggered` | 403 from API | Check token expiry, user role assignment |
| `RenderFlex exceeded maxWidth` | Layout issue on small screens | Use `Expanded`, `Flexible`, or responsive design |
| `HEIC conversion failed` | Unsupported format or corrupt file | Fall back to PNG/JPG; add error logging |
| `SharedPreferences not initialized` | Platform-specific issue | Ensure `WidgetsFlutterBinding` in main() |

---

## Deployment

### **Web (Firebase Hosting)**
```bash
flutter build web
firebase deploy
```
**Config**: See `firebase.json` for rewrite rules and redirects.

### **Android & iOS (Mobile)**
Generate release builds for Play Store / App Store:
```bash
flutter build apk --release      # APK for sideload/internal testing
flutter build aab --release      # App Bundle for Play Store
flutter build ios --release      # iOS .app for TestFlight/App Store
```

### **Backend (Heroku)**
- **Language**: Python/Node.js (gunicorn gateway in Procfile)
- **Deployment**: Push to Heroku remote or CI/CD pipeline
- **API Endpoint**: `https://dcs.aaup.edu` (hardcoded in app; update if moving)

---

## Important Dependencies

### **State & Storage**
- `provider: ^6.1.4` — Minimal global state (ChangeNotifier)
- `shared_preferences: ^2.3.2` — Token/user cache (unencrypted)

### **Networking & Auth**
- `http: ^1.2.2` — HTTP client (wrapped by AuthHttpClient)
- JWT handling via manual Bearer token injection

### **Localization**
- `flutter_localizations`, `intl: ^0.20.2` — Arabic (ar) + English (en)

### **Medical Workflows**
- `image_picker`, `camera`, `heic_to_png_jpg`, `flutter_image_compress` — X-ray capture & conversion
- `pdf`, `printing` — Prescription/report generation
- `permission_handler` — Camera/gallery access

### **UI & Navigation**
- `font_awesome_flutter` — Medical icons
- `photo_view` — Zoomable X-ray viewer
- `cached_network_image` — Efficient image rendering

---

## Future Improvements (Recommended)

1. **State Management**: Migrate to **Riverpod** for testability + type safety
2. **Repository Pattern**: Isolate API calls from UI logic
3. **Offline Sync**: Implement caching + sync layer (Hive + SyncFusion or custom)
4. **Token Refresh**: Add refresh endpoint + automatic token renewal
5. **Testing**: Add unit + widget tests (currently ~0% coverage)
6. **Error Logging**: Integrate Sentry or Firebase Crashlytics
7. **Theme System**: Extract hardcoded colors to theme constants
8. **Docs**: Create ADRs, API spec, setup guide, contributing guide
9. **Encryption**: Migrate SharedPreferences to flutter_secure_storage
10. **Linting**: Re-enable strict checks; fix race conditions in routing

---

## Quick Reference

| Question | Answer |
|----------|--------|
| How do I add a new user role? | Edit `enum UserRole` in [loginpage.dart](lib/loginpage.dart), create dashboard + folder, update startup_router |
| How do I log an API error? | Use `friendlyErrorMessage(statusCode, body)` for UI; add to `utils/friendly_error.dart` if new type |
| Where's the token stored? | `SharedPreferences` key: `authToken` (see [auth_service.dart](lib/auth_service.dart)) |
| How do I upload an X-ray image? | Capture → convert HEIC → compress → POST multipart to API (see radiology module) |
| Why is the app logging me out? | 403 response (token expired or invalid role); no refresh mechanism implemented |
| How do I test an admin-only feature? | Log in as Admin role (test credentials required) OR mock AuthHttpClient.get() |
| Can the app work offline? | No. `connectivity_plus` is imported but unused; implement caching to add offline support |

---

**Last Updated**: April 2026 | **Status**: Active Development | **Risk Level**: 🟠 MEDIUM (complex medical domain, loose coupling between UI/business logic)
