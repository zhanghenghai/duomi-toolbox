# Proxy API Contract

The app can use optional proxy endpoints for translation and weather. Public
source builds do not include production URLs. Inject your own endpoints at build
time or provide local runtime configuration for the C# widget container.

## Flutter Configuration

```powershell
flutter build windows --release `
  --dart-define=DUOMI_TRANSLATE_URL=https://example.com/api/translate `
  --dart-define=DUOMI_WEATHER_URL=https://example.com/api/weather
```

## C# Widget Configuration

Set environment variables:

- `DUOMI_TRANSLATE_URL`
- `DUOMI_WEATHER_URL`

or place `proxy-api.local.json` next to `WidgetContainer.exe`:

```json
{
  "translateUrl": "https://example.com/api/translate",
  "weatherUrl": "https://example.com/api/weather"
}
```

## Translate Endpoint

```text
POST /api/translate
Content-Type: application/json
Accept: application/json
```

Request:

```json
{
  "q": "hello",
  "from": "en",
  "to": "zh"
}
```

Response:

```json
{
  "success": true,
  "from": "en",
  "to": "zh",
  "result": "你好",
  "transResult": [
    {
      "src": "hello",
      "dst": "你好"
    }
  ]
}
```

## Weather Endpoint

```text
POST /api/weather
Content-Type: application/json
Accept: application/json
```

Request by city ID:

```json
{
  "cityId": "101010100",
  "cityName": "北京",
  "days": 3
}
```

Request by coordinates:

```json
{
  "latitude": 39.9042,
  "longitude": 116.4074,
  "days": 3
}
```

Response:

```json
{
  "success": true,
  "cityId": "101010100",
  "cityName": "北京",
  "code": "200",
  "updateTime": "2026-04-24T16:00+08:00",
  "daily": []
}
```

## Errors

Endpoints should return JSON with `success: false` and a short `error` message:

```json
{
  "success": false,
  "error": "Request failed.",
  "errorCode": "UPSTREAM_HTTP_ERROR"
}
```
