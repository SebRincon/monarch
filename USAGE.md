# Monarch Usage Guide (Deep, Practical)

This guide explains how to use the Monarch toolchain in this repo to isolate Flutter widgets, build stories, and run the Controller + Preview workflow. It is intentionally detailed and workflow oriented.

If you just want the short overview, see `README.md`. This file is the full usage playbook.

---

## What Monarch is (in one paragraph)

Monarch is a Flutter "storybook" tool. You write story functions (widgets) and optional annotations (themes/localizations). Monarch generates a separate preview entrypoint, builds a Flutter bundle, launches a desktop Controller UI and a Preview window, and connects them over gRPC. The CLI manages the lifecycle, hot reload/restart, and file watching.

---

## Quick Start (same repo)

This is the fastest path for most teams.

1) Add dev dependencies to your Flutter app:

```yaml
dev_dependencies:
  monarch: ^<version>
  build_runner: ^<version>
  monarch_annotations: ^<version>
```

2) Create a story file (any Dart file, recommended in `lib/stories/`):

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:your_app/widgets/primary_button.dart';

Widget primaryButtonStory() {
  return ProviderScope(
    child: MaterialApp(
      home: Scaffold(
        body: Center(
          child: PrimaryButton(
            label: 'Tap Me',
            onPressed: () {},
          ),
        ),
      ),
    ),
  );
}
```

3) Run Monarch:

```bash
monarch run
```

You should see the Controller UI with your story listed. Select it to render in the Preview window.

---

## Core Concepts

### Story
- A story is a **public, top level, zero-argument Dart function** that returns a `Widget`.
- Example: `Widget loginFormStory() => LoginForm();`
- Monarch discovers stories via code generation.

### Meta data
Monarch generates metadata from:
- Story functions (story list and mapping)
- `@MonarchTheme` annotations
- `@MonarchLocalizations` annotations

### Controller
A Flutter desktop app for:
- Browsing stories
- Changing device, theme, locale, scale, text scale
- Toggling debug flags
- Triggering reloads

### Preview
A Flutter runtime that renders your story in a controlled environment and responds to Controller changes.

### CLI
`monarch` is the orchestrator. It runs codegen, builds the preview bundle, launches the native app, and attaches for hot reload.

---

## CLI Commands and Flags

### `monarch run`
Primary workflow. Runs codegen, builds bundle, launches Controller + Preview.

Options:
- `--reload hot-reload` (default): auto-reload on changes
- `--reload hot-restart`: auto hot restart on changes
- `--reload manual`: no automatic watch; use key commands
- `--delete-conflicting-outputs`: passes through to build_runner
- `--no-sound-null-safety`: generates output for non-null safe code
- `--discovery-api-port`: override discovery port (mostly for tests)

Key commands while running:
- `r` hot reload
- `R` hot restart
- `h` help
- `Ctrl+C` quit

### `monarch init`
Initializes Monarch in a Flutter project (adds configuration and guidance).

### `monarch upgrade`
Upgrades the CLI and UI binaries.

---

## Story Organization Patterns

### Simple story file
- `lib/stories/button_stories.dart`
- Keep stories grouped by feature.

### Story grouping
Stories are grouped by their source file path. For example:
- `lib/stories/login_stories.dart` shows as `stories/login_stories` in the Controller.

### Suggested naming
- Use consistent suffix: `_stories.dart`
- Public functions: `Widget myStoryName()`

---

## Riverpod Setup (Most Requested)

### Baseline wrapper
Wrap each story in a `ProviderScope` and optionally `MaterialApp`.

```dart
Widget loginStory() {
  return ProviderScope(
    child: MaterialApp(
      home: LoginScreen(),
    ),
  );
}
```

### Override providers for mocks
Use overrides to inject fakes.

```dart
final userRepoProvider = Provider<UserRepo>((ref) => UserRepo());

class FakeUserRepo implements UserRepo {
  @override
  Future<User> getCurrentUser() async => User.fake();
}

Widget profileStory() {
  return ProviderScope(
    overrides: [
      userRepoProvider.overrideWithValue(FakeUserRepo()),
    ],
    child: MaterialApp(home: ProfileScreen()),
  );
}
```

### AsyncNotifier / StreamProvider overrides
```dart
final userStreamProvider = StreamProvider<User>((ref) => ...);

Widget story() {
  return ProviderScope(
    overrides: [
      userStreamProvider.overrideWith((ref) => Stream.value(User.fake())),
    ],
    child: MaterialApp(home: UserWidget()),
  );
}
```

### Global setup helper
Create a reusable wrapper to keep stories minimal:

```dart
Widget storyShell(Widget child, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      home: Scaffold(body: child),
    ),
  );
}
```

Then:
```dart
Widget settingsStory() => storyShell(SettingsScreen());
```

---

## Themes and Localizations

### Themes
Use `@MonarchTheme` on a top level getter or variable.

```dart
import 'package:flutter/material.dart';
import 'package:monarch_annotations/monarch_annotations.dart';

@MonarchTheme('Light')
ThemeData get lightTheme => ThemeData.light();

@MonarchTheme('Dark')
ThemeData get darkTheme => ThemeData.dark();
```

### Localizations
Use `@MonarchLocalizations` on a top level const or getter delegate.

```dart
import 'package:flutter/material.dart';
import 'package:monarch_annotations/monarch_annotations.dart';

class MyLocalizationsDelegate extends LocalizationsDelegate<MyLocalizations> {
  ...
}

@MonarchLocalizations([
  MonarchLocale('en', 'US'),
  MonarchLocale('es')
])
const myLocalizations = MyLocalizationsDelegate();
```

---

## Device Customization via monarch.yaml

Create a `monarch.yaml` file in your project root:

```yaml
devices:
  - id: "ios-iphone-14"
    name: "iPhone 14"
    width: 390
    height: 844
    device_pixel_ratio: 3.0
    platform: "ios"
```

Monarch reads this file and adds custom devices to the Controller device list.

---

## Visual Debugging and DevTools

Monarch exposes visual debug flags through Flutter VM service extensions:
- slow animations
- show guidelines
- show baselines
- highlight repaints
- highlight oversized images
- performance overlay

You can toggle these in the Controller. Changes from DevTools are also listened to and kept in sync.

---

## Hot Reload vs Hot Restart

- Hot reload updates code without losing state. Fastest iteration.
- Hot restart rebuilds the preview bundle and restarts the preview runtime.
- If UI seems out of sync or stateful widgets behave oddly, use hot restart.

Switch modes:

```bash
monarch run --reload hot-restart
```

Manual mode:

```bash
monarch run --reload manual
```

Then use `r` or `R`.

---

## Workflow Recipes

### A) Standard development (same repo)
- Write stories next to widgets.
- Override providers for mocks.
- `monarch run` and iterate.

### B) Separate showcase app (no changes to prod app)
- Create `ui_showcase/` Flutter app.
- Depend on your main app or widget package.
- Add Monarch dev deps there.
- Write stories in the showcase app.
- Run Monarch from that app.

### C) Design system / component library
- Extract widgets into a library package.
- Provide a small host app with stories.
- Use Monarch in that host app for visual QA and documentation.

### D) Feature branch testing with overrides
- Use Riverpod overrides to simulate API states:
  - loading
  - empty data
  - error state
- Add a story per state.

### E) Localization QA
- Add `@MonarchLocalizations` and include all supported locales.
- Add story variants showing long strings or RTL locales.

### F) Responsive QA
- Add custom devices in `monarch.yaml`.
- Use text scale factors + story scales in Controller.

---

## Troubleshooting and Common Issues

### Stories not showing
- Ensure story functions are public top level functions with zero params.
- Run `flutter pub get` and `monarch run` again.
- Check codegen output in `.dart_tool/build/generated/...`.

### Hot reload not updating
- Ensure story functions are getters or top level functions, not local closures.
- Try `R` for hot restart.
- Watch for build_runner errors in CLI output.

### Localizations not showing
- Ensure `@MonarchLocalizations` is on a top level const or getter.
- The annotated file must live in `lib/`.

### Build_runner conflicts
- Use `--delete-conflicting-outputs`.

### Flutter SDK version errors
- Monarch validates the Flutter version in use. Upgrade Flutter if needed.

---

## Advanced: Using Monarch in CI

Monarch is primarily an interactive tool. For CI:
- Use `build_runner` and `flutter test` for automated checks.
- Optionally run `monarch run` in headless environments but note that it expects GUI processes.

---

## Architecture Deep Dive (Short)

- CLI runs codegen and builds a preview bundle.
- Preview runtime (`packages/monarch`) loads stories and listens for selections.
- Controller (`controller/`) connects over gRPC to preview.
- Discovery API is used to find Preview and Notifications servers.
- Platform native app launches preview and controller windows.

Files:
- `cli/bin/main.dart`
- `cli/lib/src/task_runner/task_runner.dart`
- `preview_api/lib/main.dart`
- `controller/lib/main.dart`
- `packages/monarch/lib/src/preview/start_monarch_preview.dart`

---

## How to debug Monarch itself

See platform specific docs:
- `platform/macos/README.md`
- `platform/windows/README.md`
- `platform/linux/README.md`

---

## Checklist: Minimal Story for a New Project

- [ ] Add dev dependencies
- [ ] Write at least one story function
- [ ] Run `monarch run`
- [ ] Verify story shows in Controller
- [ ] Test a mock override
- [ ] Optional: add themes/localizations

---

## FAQ

### Do I need to modify production code?
No. You can keep stories in separate files and provide mock data via overrides. For zero edits to the app, create a separate showcase app.

### Does Monarch replace widget tests?
No. Monarch complements widget tests with interactive visual QA.

### Can I use it with Riverpod?
Yes. Wrap each story in `ProviderScope` and override providers to inject mocks.

---

## File pointers for contributors

- CLI entry: `cli/bin/main.dart`
- Task runner: `cli/lib/src/task_runner/task_runner.dart`
- Preview runtime: `packages/monarch/lib/src/preview/`
- Controller UI: `controller/lib/`
- gRPC contract: `packages/monarch_grpc/protos/monarch_grpc.proto`
- Builders: `packages/monarch/lib/src/builders/`

