<p style="margin-bottom: 0; padding-bottom: 0">
  <a href="https://monarchapp.io">
    <img src="https://raw.githubusercontent.com/Dropsource/monarch/master/_assets/monarch-logo.png" alt="Monarch" height="80" />
  </a>
</p>

# Monarch (repo deep overview)

Monarch is an open source tool for building Flutter widgets in isolation. This README documents how the code in this repo actually works, how the pieces connect, and what the full feature set is.

If you want high level product docs, see https://monarchapp.io. This file focuses on the implementation and capabilities in this repository.

## Repo map

- `cli/` - Dart CLI entrypoint (`monarch run`, `monarch init`, `monarch upgrade`), task runner, analytics, crash reports, downloading UI binaries, and gRPC discovery server.
- `controller/` - Flutter desktop UI for the story browser and controls (devices, themes, locales, scales, debug flags).
- `preview_api/` - Flutter process exposing the Preview API over gRPC (project data, selections state, control commands).
- `packages/monarch/` - Flutter package that runs the preview runtime and renders stories.
- `packages/monarch_annotations/` - `@MonarchTheme` and `@MonarchLocalizations` annotations for code generation.
- `packages/monarch_definitions/` - Shared data models (story ids, devices, themes, locales, scales, dock, debug flags).
- `packages/monarch_grpc/` - gRPC proto and generated client/server stubs.
- `packages/monarch_utils/`, `packages/monarch_io_utils/`, `packages/monarch_http/` - shared logging, IO, and HTTP helpers.
- `platform/` - Native window manager binaries for macOS, Windows, Linux (launches controller and preview windows).
- `_assets/`, `tools/`, `test/` - build assets and tooling.

## Runtime architecture (what happens on `monarch run`)

1. The CLI validates your Flutter project (pubspec, package config, Flutter SDK, minimum version support).
2. The CLI starts a local gRPC discovery server and reads configuration like `monarch.yaml` (devices).
3. Code generation runs (`build_runner`) to produce:
   - `.meta_stories.g.dart` files (story discovery)
   - `.meta_themes.g.dart` files (themes)
   - `.meta_localizations.g.dart` files (localizations)
   - `lib/main_monarch.g.dart` (the preview entrypoint)
4. The CLI builds a Flutter bundle for the preview (`flutter build bundle -t lib/main_monarch.g.dart`), output to `.monarch/flutter_assets`.
5. The CLI launches the platform specific Monarch window manager (native app).
6. The window manager starts the Preview API process and the Preview window, and the Controller UI window.
   - On Windows, Preview and Controller run as separate window manager processes because Flutter cannot host two windows in one process.
7. Preview API registers itself via the discovery API, then the Controller connects to it.
8. The Controller fetches:
   - Reference data (devices, standard themes, scale definitions)
   - Project data (stories, user themes, localizations)
   - Selections state (current story, device, theme, locale, scale, debug flags)
9. The CLI attaches to the preview with `flutter attach` to enable hot reload and hot restart.
10. File watching triggers regeneration and reload based on your chosen reload strategy.

## Capabilities (feature inventory)

### Story discovery and code generation

- Story discovery is based on public, zero argument top level functions in Dart files.
- `MetaStoriesBuilder` generates `.meta_stories.g.dart` files with a list and map of stories for each file.
- `MainBuilder` generates `lib/main_monarch.g.dart`, which collects all meta data and calls `startMonarchPreview`.
- Builders are wired through `build.yaml` and use `build_runner`.
- Warnings are emitted for unsupported story declarations (private functions, wrong signatures, etc).

Relevant files:
- `packages/monarch/lib/src/builders/meta_stories_builder.dart`
- `packages/monarch/lib/src/builders/main_builder.dart`

### Themes and localization annotations

- `@MonarchTheme` marks a top level `ThemeData` getter or variable as a selectable theme.
- `@MonarchLocalizations` marks a top level localization delegate and the locales it supports.
- Builders emit warnings for non top level or non getter declarations to improve hot reload.
- Generated files provide `MetaTheme` and `MetaLocalization` lists consumed by the preview.

Relevant files:
- `packages/monarch_annotations/lib/monarch_annotations.dart`
- `packages/monarch/lib/src/builders/meta_themes_builder.dart`
- `packages/monarch/lib/src/builders/meta_localizations_builder.dart`

### Preview runtime (Flutter)

- `startMonarchPreview` boots the preview, loads project data, and attaches a preview widget tree.
- The preview listens for selection changes (story, device, theme, locale, scale, text scale).
- Story rendering is isolated; it wraps the widget in a controlled `Theme` and `Scaffold`.
- The preview connects to the VM service so debug flags can be toggled in real time.
- It reports readiness to the controller and discovery API.

Relevant files:
- `packages/monarch/lib/src/preview/start_monarch_preview.dart`
- `packages/monarch/lib/src/preview/story_view.dart`
- `packages/monarch/lib/src/preview/visual_debug_flags.dart`

### Controller UI (Flutter desktop)

- Story browser with group names derived from story file paths.
- Search and filtering across story names.
- Selection and control of:
  - Active story
  - Device and target platform
  - Themes (user and standard)
  - Locale and text scale factor
  - Story scale
  - Dock position (left, right, undock)
  - Visual debug flags
- Controller state syncs with Preview API via gRPC.

Relevant files:
- `controller/lib/manager/controller_manager.dart`
- `controller/lib/screens/`

### gRPC APIs (Preview, Notifications, Discovery)

The gRPC layer is the contract between processes:

- `MonarchPreviewApi`
  - Read reference data, project data, selection state
  - Set story, theme, locale, device, scale, dock, text scale
  - Toggle visual debug flags
  - Hot reload, hot restart, launch devtools, terminate preview
- `MonarchPreviewNotificationsApi`
  - VM service URI updates
  - Project data and selection change notifications
  - User message and analytics events
- `MonarchDiscoveryApi`
  - Register and discover Preview API and Notifications servers

Relevant files:
- `packages/monarch_grpc/protos/monarch_grpc.proto`
- `preview_api/lib/src/preview_api_service.dart`
- `controller/lib/data/preview_api_client.dart`

### Device and environment customization

- `monarch.yaml` supports custom device definitions (size, pixel ratio, platform).
- Default device is defined in `monarch_definitions` and mirrored in platform code.
- Story scales and docks are provided as standard definitions.

Example `monarch.yaml`:
```
devices:
  - id: "ios-iphone-14"
    name: "iPhone 14"
    width: 390
    height: 844
    device_pixel_ratio: 3.0
    platform: "ios"
```

Relevant files:
- `preview_api/lib/src/monarch_yaml_reader.dart`
- `packages/monarch_definitions/lib/src/device_definition.dart`
- `packages/monarch_definitions/lib/src/story_scale_definition.dart`
- `packages/monarch_definitions/lib/src/dock_definition.dart`

### Visual debugging and DevTools integration

- Visual debug flags map to Flutter service extensions:
  - slow animations
  - show guidelines
  - show baselines
  - highlight repaints
  - highlight oversized images
  - performance overlay
- Preview listens to VM service extension events so DevTools changes stay in sync.

Relevant files:
- `packages/monarch_definitions/lib/src/visual_debug_flag.dart`
- `packages/monarch/lib/src/preview/visual_debug_flags.dart`

### CLI workflow and reload controls

- `monarch run` executes:
  1. Story generation via `build_runner build`
  2. Bundle build via `flutter build bundle`
  3. Launch of the Monarch desktop app
  4. `flutter attach` to enable hot reload/hot restart
  5. File watching via `build_runner watch` (optional)
- Reload modes:
  - `--reload hot-reload` (default)
  - `--reload hot-restart`
  - `--reload manual` (key commands only)
- Key commands:
  - `r` hot reload
  - `R` hot restart
  - `h` help
  - `Ctrl+C` quit
- `monarch init` scaffolds Monarch config in a project.
- `monarch upgrade` replaces CLI and UI binaries.

Relevant files:
- `cli/bin/main.dart`
- `cli/lib/execute_task_runner.dart`
- `cli/lib/src/task_runner/task_runner.dart`
- `cli/lib/src/task_runner/key_commands.dart`

### Platform window manager (native)

- macOS, Windows, and Linux implementations launch and manage:
  - Preview window
  - Controller window
  - Preview API process
- Native code handles docking, window titles, resizing, and platform specific behavior.
- The build system produces binaries per Flutter SDK version and caches them under `out/monarch/bin/cache/monarch_ui/`.

Relevant files:
- `platform/macos/README.md`
- `platform/windows/README.md`
- `platform/linux/README.md`

### Supporting utilities

- Crash reporting and analytics hooks (CLI).
- Notifications API for user messages and update notifications.
- Shared logging utilities and log streams.
- HTTP helper package for basic auth and request helpers.

Relevant files:
- `cli/lib/src/crash_reports/`
- `cli/lib/src/analytics/`
- `packages/monarch_utils/`
- `packages/monarch_io_utils/`
- `packages/monarch_http/`

## Quick entrypoints

- CLI entry: `cli/bin/main.dart`
- Preview runtime entry: `packages/monarch/lib/src/preview/start_monarch_preview.dart`
- Preview API entry: `preview_api/lib/main.dart`
- Controller entry: `controller/lib/main.dart`
- gRPC contract: `packages/monarch_grpc/protos/monarch_grpc.proto`

## Contributing

See `CONTRIBUTING.md` for repo level setup and contribution guidance.
