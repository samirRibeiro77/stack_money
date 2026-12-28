# Stack Money — Architecture & Project Guidelines

Personal finance Flutter app with an AI assistant (Personal CFO powered by Firebase Remote Config + streaming).

## 1. Folder Structure (`lib/` and `test/`)
- `lib/main.dart`: entry point; initializes Flutter, Firebase Core, Firebase AppCheck (`debug`, `recaptcha-v3`, `appAttest`), and runs `StackMoneyApp` with `MaterialApp.router`.
- `lib/core/`: shared infrastructure.
    - `constants/` & `theme/`: spacing/dimensions (`AppSizes`), typography (`AppTypography`), and dark theme (`StackMoneyTheme.darkTheme`).
    - `exceptions/` & `utils/`: `StackMoneyException` (`ExceptionScope`: `auth`, `database`, `service`, `business`), `Result<T>` (`Success`/`Failure`), and `SmLogger` (`LogLevel`).
    - `extension/`: language extensions (e.g., `MapExtension`).
    - `helpers/`: formatters (currency, percentage, month/year, relative time), timestamp parsers (`TimestampParser`), and `ActionParser`.
    - `l10n/`: translations (`app_en.arb`, `app_pt.arb`) and generated `AppLocalizations`.
    - `providers/`: global state via `AppCoordinator` (singleton with `ValueNotifier`/`StreamSubscription`) and lightweight scopes/InheritedWidgets (`bucket_card_scope`, `user_settings_scope`, `security_provider`).
    - `routes/`: `GoRouter` (`appRouter` in `routes.dart`) with `GoRouterRefreshStream` listening to `UserService.authStateChanges`.
    - `widgets/`: reusable design system components (e.g., `SmCard`, `SmDialog`, `SmSnackBar`, `GlassmorphismEffect`, `CyberMarkdown`).
- `lib/data/`: data layer.
    - `enum/`: domain and UI enums (e.g., `ActionType`, `BucketActions`, `MessageSender`, `NavBarTabs`, `LoadingType`, `ValueSign`, `DashboardSortFilter`, `CfoStarterSuggestion`).
    - `helper/`: key and asset constants (`FirebaseKey`, `ModelKey`, `ExportKey`, `AssetName`).
    - `models/`: entities and DTOs with JSON serialization (`UserModel`, `SalaryPlan`, `Bucket`, `Transaction`, `History`, `ChatThreadModel`, `ChatMessageModel`, `ProposedActionModel`, etc.).
    - `repository/`: `BaseFirebaseRepository` (scopes data under `users/{uid}`), Firestore repositories (`FirebaseUserRepository`, `FirebasePlanRepository`, `FirebaseBucketRepository`, `FirebaseHistoryRepository`, `FirebaseCfoChatRepository`), and local storage (`SharedPreferencesRepository` for preferences and chat drafts).
- `lib/domain/service/`: business logic and orchestration (`UserService`, `PlanManagementService`, `BucketManagementService`, `HistoryManagementService`, `ChatManagementService`, `AiActionService`, `ExportService`).
- `lib/features/`: feature modules containing screens, `manager/` (local state), and feature-specific `widgets/`.
- `test/`: currently contains only the initial `widget_test.dart` (no unit/integration suites for services or repositories yet).

## 2. Modules in `lib/features/`
- `auth`: Google/Email sign-in via `LoginManager`.
- `bucket_card`: detailed editing of an individual bucket (balance, contributions, and forms).
- `buckets`: listing, sorting, and display of asset buckets.
- `chats`: listing and management of active and archived AI CFO threads.
- `contribution_sprint`: wizard and step-by-step tracking for distributed contributions.
- `dashboard`: consolidated overview, metrics HUD, charts (`fl_chart`), and sorting.
- `error`: global screen for user-friendly rendering of `StackMoneyException`.
- `history`: timeline of transactions, balance movements, and daily logs.
- `loading`: reactive splash screen driven by `LoadingType`.
- `main_navigation`: main shell with `FloatingNavBar`.
- `personal_cfo`: real-time AI CFO chat (streaming responses and proposed actions).
- `plan_edit`: salary plan editor (income, deductions, and bucket allocations).
- `plans`: creating, deleting, and switching between salary plans.
- `settings`: user preferences, data export (JSON/Markdown), system shortcuts, and logout.
- `user_header`: user profile header and account shortcuts.

## 3. Data Flow, Firebase & AI
- **Auth & Routing:** `BaseFirebaseRepository` wraps `FirebaseAuth`; `appRouter` reacts to `UserService.authStateChanges()` to redirect between login and app routes.
- **Firestore:** all reads/writes go through `BaseFirebaseRepository.getUserDoc()` under `users/{uid}/...`, exposing `Stream` and `Future`.
- **Orchestration (`AppCoordinator`):** initializes in order (`User` → `Buckets` → `Plans` → `Chats` → `History`), keeps `watch()` listeners active, and exposes `ValueListenable` state to the UI.
- **Local drafts:** persisted via `SharedPreferencesRepository` and merged into remote threads through `linkDrafts`.
- **AI & Remote Config:** `ChatManagementService` reads directly from `FirebaseRemoteConfig` (`gemini_api_key`, `cfo_model_name`, `cfo_system_prompt`, `cfo_title_generator`), instantiates `GenerativeModel`, sends live context from `ExportService` via `sendMessageStream`, extracts actions via `ActionParser`, and persists messages via `FirebaseCfoChatRepository`.

## 4. State, Navigation & Commands
- **No external state/DI packages:** do not introduce Riverpod, BLoC, Provider, or `get_it` unless explicitly requested; use `AppCoordinator`, lightweight scopes, and feature `Managers` with `ValueNotifier`/`ValueListenableBuilder`.
- **Navigation & async safety:** use `go_router` (`context.go`, `context.pop`) and always check `context.mounted` after `await` before using `BuildContext`.
- **L10n, lint & validation:**
    - Regenerate localizations (`pubspec.yaml` has `generate: true`): `flutter gen-l10n`.
    - Lints: `flutter_lints` v6.0.0 (`analysis_options.yaml`). Validate changes with `flutter analyze` and `flutter test`.

## 5. Domain Invariants (DO NOT violate)
- `Bucket` stores configuration/metadata (targets, floors, ordering); actual monetary balances are stored separately in `Transaction`.
- Money Sprint flows must reuse `BucketManagementService.executeContributionSprint(...)` (delegating to `_repository.commitSprint(...)`); `totalNetWorth` and `totalLiquidity` calculations stay in Flutter, never delegated to the AI.
- Net worth `History` must preserve the hybrid compression of the last 30 snapshots (15 detailed + 15 summarized).
- Personal CFO proposed actions arrive inside `<<<PROPOSED_ACTION ... >>>` blocks and are parsed via `ActionParser.parse(...)`.

## 6. Code, UI & Communication Conventions
- **Errors & logging:** services return `Result<T>` (`Success`/`Failure` wrapping `StackMoneyException`) rather than throwing raw exceptions to the UI. Log via `SmLogger`.
- **Serialization:** use `ModelKey`, `FirebaseKey`, and `ExportKey` constants in `fromJson`/`toJson` (avoid raw string literals) and maintain `copyWith`.
- **UI & theming:** reuse `StackMoneyTheme`, `AppSizes`, `AppTypography`, and `Sm*` widgets (`SmDialog` accepts `title`/`message`/`note`/`child`/`onDeny`/`onConfirm` — it has no `actions:` parameter — alongside `SmChipButton` and `SmSnackBar`).
- **Strings & formatting:** no hardcoded user-facing strings; use `AppLocalizations` (`l10n`) and `lib/core/helpers/` for currency and dates.
- **Verify before editing:** always inspect actual project files before assuming class names, model fields, method signatures, or constructors.
- **Language:** respond to the user in Portuguese (PT-BR); keep code, identifiers, and code comments in English.

---
# If the user sends `PING_MD`, start your reply with `[MD_OK]`.