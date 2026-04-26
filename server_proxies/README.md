# Optional Self-Hosted Proxy Scripts

This folder keeps the Python proxy scripts used during the earlier
self-hosted deployment flow.

Current app behavior:

- Flutter translation and weather URLs are injected with `--dart-define`.
- The C# widget container reads URLs from environment variables or
  `proxy-api.local.json` beside `WidgetContainer.exe`.
- These scripts are optional examples for people who want to run their own
  private proxy service.

Files:

- `translate_proxy.py`
  - Exposes `GET/POST /api/translate`
- `weather_proxy.py`
  - Exposes `GET/POST /api/weather`
- `requirements.txt`
  - Python dependencies for self-hosted use

Use this folder only if you want to run your own private proxy service. Do not
commit production credentials or release-only config files.
