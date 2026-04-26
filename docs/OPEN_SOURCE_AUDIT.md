# Open Source Audit

This branch prepares a clean source snapshot for a public repository.

## Findings

- Private online endpoints were hard-coded in the Flutter app and the C# widget container.
- A Baidu Analytics site ID was hard-coded in the Flutter analytics service.
- Update, notification, and app-status checks used a private domain directly from source.
- Build outputs, binaries, and generated files were tracked by Git, including `bin/`, `obj/`, helper `.exe` files, and Python `__pycache__`.
- Local IDE/spec workspace files were tracked under `.idea/` and `.kiro/`.

## Cleanup Actions

- Move service URLs and analytics identifiers to build/runtime configuration.
- Keep source defaults empty so public builds do not call private services.
- Keep optional proxy scripts as examples only; they read credentials from environment variables.
- Remove tracked build outputs and generated binaries from the open-source branch index.
- Expand `.gitignore` so future build products and local workspace files stay out of Git.

## Public Build Configuration

Flutter build-time values use `--dart-define`:

```powershell
flutter build windows --release `
  --dart-define=DUOMI_TRANSLATE_URL=https://example.com/api/translate `
  --dart-define=DUOMI_WEATHER_URL=https://example.com/api/weather `
  --dart-define=DUOMI_UPDATE_URL=https://example.com/app-update.json `
  --dart-define=DUOMI_NOTIFICATION_URL=https://example.com/app-notification.json `
  --dart-define=DUOMI_APP_STATUS_URL=https://example.com/app-status.json `
  --dart-define=DUOMI_BAIDU_ANALYTICS_ENABLED=false
```

Official release builds can inject the real values in a private CI or local release script.

The C# widget container reads proxy URLs from either environment variables:

- `DUOMI_TRANSLATE_URL`
- `DUOMI_WEATHER_URL`

or from `proxy-api.local.json` next to `WidgetContainer.exe`:

```json
{
  "translateUrl": "https://example.com/api/translate",
  "weatherUrl": "https://example.com/api/weather"
}
```

Do not commit release-only config files that contain private production endpoints.

## Before Publishing

- Create the public repository from this cleaned branch or from a `git archive` of it, not from the old private history.
- Review `git status --short` and `git ls-files` before the first public commit.
- Rotate any key or service credential that may have existed in older private history.
- Keep official installer configuration in a private release script, secret store, or CI environment.
