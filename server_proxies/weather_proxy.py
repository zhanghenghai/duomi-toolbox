import base64
import json
import os
import time
import urllib.error
import urllib.parse
import urllib.request

from cryptography.hazmat.primitives import serialization
from flask import Flask, jsonify, request


QWEATHER_KEY_ID = os.environ.get("QWEATHER_KEY_ID", "").strip()
QWEATHER_PROJECT_ID = os.environ.get("QWEATHER_PROJECT_ID", "").strip()
QWEATHER_PRIVATE_KEY_PEM = os.environ.get("QWEATHER_PRIVATE_KEY_PEM", "").strip()
QWEATHER_PRIVATE_KEY_BASE64 = os.environ.get("QWEATHER_PRIVATE_KEY_BASE64", "").strip()
QWEATHER_API_HOST = os.environ.get(
    "QWEATHER_API_HOST",
    "j57p423k62.re.qweatherapi.com",
).strip()


app = Flask(__name__)
app.config["JSON_AS_ASCII"] = False


def json_error(message, status_code, error_code=None):
    payload = {
        "success": False,
        "error": message,
    }
    if error_code:
        payload["errorCode"] = error_code
    return jsonify(payload), status_code


def base64url_encode(raw):
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode("utf-8")


def load_private_key():
    if QWEATHER_PRIVATE_KEY_PEM:
        pem_text = QWEATHER_PRIVATE_KEY_PEM.replace("\\n", "\n")
        return serialization.load_pem_private_key(
            pem_text.encode("utf-8"),
            password=None,
        )

    if QWEATHER_PRIVATE_KEY_BASE64:
        return serialization.load_der_private_key(
            base64.b64decode(QWEATHER_PRIVATE_KEY_BASE64),
            password=None,
        )

    raise RuntimeError(
        "Server missing QWeather private key. Set QWEATHER_PRIVATE_KEY_PEM or QWEATHER_PRIVATE_KEY_BASE64."
    )


def build_jwt():
    private_key = load_private_key()
    issued_at = int(time.time()) - 30
    expires_at = issued_at + 900

    header = {"alg": "EdDSA", "kid": QWEATHER_KEY_ID}
    payload = {"sub": QWEATHER_PROJECT_ID, "iat": issued_at, "exp": expires_at}

    header_encoded = base64url_encode(
        json.dumps(header, ensure_ascii=False).encode("utf-8")
    )
    payload_encoded = base64url_encode(
        json.dumps(payload, ensure_ascii=False).encode("utf-8")
    )
    signing_input = "{}.{}".format(header_encoded, payload_encoded).encode("utf-8")
    signature = private_key.sign(signing_input)
    return "{}.{}.{}".format(
        header_encoded,
        payload_encoded,
        base64url_encode(signature),
    )


def read_payload():
    if request.method == "GET":
        return {
            "cityId": request.args.get("cityId", ""),
            "cityName": request.args.get("cityName", ""),
            "latitude": request.args.get("latitude"),
            "longitude": request.args.get("longitude"),
            "days": request.args.get("days", "3"),
        }

    if request.is_json:
        return request.get_json(silent=True) or {}

    return {}


def call_qweather(path, token):
    url = "https://{}{}".format(QWEATHER_API_HOST, path)
    upstream_request = urllib.request.Request(
        url,
        method="GET",
        headers={
            "Accept": "application/json",
            "Authorization": "Bearer {}".format(token),
        },
    )

    with urllib.request.urlopen(upstream_request, timeout=12) as response:
        return json.loads(response.read().decode("utf-8"))


def normalize_days(value):
    try:
        days = int(value)
    except (TypeError, ValueError):
        return 3

    return days if days in (3, 7, 10, 15, 30) else 3


def resolve_city(payload, token):
    city_id = str(payload.get("cityId", "")).strip()
    city_name = str(payload.get("cityName", "")).strip()

    latitude = payload.get("latitude")
    longitude = payload.get("longitude")

    if latitude not in (None, "") and longitude not in (None, ""):
        lookup = call_qweather(
            "/geo/v2/city/lookup?location={},{}".format(
                urllib.parse.quote(str(longitude)),
                urllib.parse.quote(str(latitude)),
            ),
            token,
        )
        locations = lookup.get("location") or []
        if lookup.get("code") != "200" or not locations:
            raise ValueError("Failed to resolve city from latitude/longitude.")

        first_location = locations[0]
        city_id = str(first_location.get("id", "")).strip()
        city_name = str(first_location.get("name", "")).strip()

    if not city_id:
        raise ValueError(
            "cityId is required, or pass both latitude and longitude."
        )

    return city_id, city_name or city_id


@app.route("/healthz", methods=["GET"])
def healthz():
    return jsonify({"success": True, "service": "weather-proxy"})


@app.route("/api/weather", methods=["GET", "POST"])
def weather():
    if not QWEATHER_KEY_ID or not QWEATHER_PROJECT_ID:
        return json_error(
            "Server missing QWeather config. Set QWEATHER_KEY_ID and QWEATHER_PROJECT_ID.",
            500,
            "CONFIG_MISSING",
        )

    try:
        token = build_jwt()
    except Exception as error:
        return json_error(
            "Weather proxy init failed: {}".format(error),
            500,
            "TOKEN_INIT_FAILED",
        )

    payload = read_payload()
    days = normalize_days(payload.get("days", 3))

    try:
        city_id, city_name = resolve_city(payload, token)
    except ValueError as error:
        return json_error(str(error), 400, "CITY_REQUIRED")
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", errors="ignore")
        return json_error(
            "City lookup upstream HTTP error: {} {}".format(error.code, detail).strip(),
            502,
            "CITY_LOOKUP_HTTP_ERROR",
        )
    except urllib.error.URLError as error:
        return json_error(
            "City lookup network error: {}".format(error.reason),
            502,
            "CITY_LOOKUP_NETWORK_ERROR",
        )

    try:
        weather_result = call_qweather(
            "/v7/weather/{}d?location={}".format(
                days,
                urllib.parse.quote(city_id),
            ),
            token,
        )
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", errors="ignore")
        return json_error(
            "Weather upstream HTTP error: {} {}".format(error.code, detail).strip(),
            502,
            "WEATHER_HTTP_ERROR",
        )
    except urllib.error.URLError as error:
        return json_error(
            "Weather upstream network error: {}".format(error.reason),
            502,
            "WEATHER_NETWORK_ERROR",
        )
    except Exception as error:  # pragma: no cover
        return json_error(
            "Weather proxy internal error: {}".format(error),
            500,
            "PROXY_INTERNAL_ERROR",
        )

    if weather_result.get("code") != "200":
        return (
            jsonify(
                {
                    "success": False,
                    "error": "Weather service returned an error.",
                    "errorCode": str(weather_result.get("code", "")),
                }
            ),
            502,
        )

    return jsonify(
        {
            "success": True,
            "cityId": city_id,
            "cityName": city_name,
            "code": weather_result.get("code", ""),
            "updateTime": weather_result.get("updateTime", ""),
            "daily": weather_result.get("daily", []),
        }
    )


if __name__ == "__main__":
    host = os.environ.get("PROXY_HOST", "0.0.0.0")
    port = int(os.environ.get("WEATHER_PROXY_PORT", "18082"))
    app.run(host=host, port=port)
