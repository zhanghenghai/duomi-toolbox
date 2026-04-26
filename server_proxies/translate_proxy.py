import hashlib
import json
import os
import random
import urllib.error
import urllib.parse
import urllib.request

from flask import Flask, jsonify, request


BAIDU_TRANSLATE_APPID = os.environ.get("BAIDU_TRANSLATE_APPID", "").strip()
BAIDU_TRANSLATE_SECRET = os.environ.get("BAIDU_TRANSLATE_SECRET", "").strip()
BAIDU_TRANSLATE_ENDPOINT = os.environ.get(
    "BAIDU_TRANSLATE_ENDPOINT",
    "https://fanyi-api.baidu.com/api/trans/vip/translate",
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


def read_payload():
    if request.method == "GET":
        return {
            "q": request.args.get("q", ""),
            "from": request.args.get("from", "auto"),
            "to": request.args.get("to", "zh"),
        }

    if request.is_json:
        return request.get_json(silent=True) or {}

    return {}


def translate_via_baidu(query, from_lang, to_lang):
    salt = str(random.randint(100000, 999999))
    sign_source = "{}{}{}{}".format(
        BAIDU_TRANSLATE_APPID,
        query,
        salt,
        BAIDU_TRANSLATE_SECRET,
    )
    sign = hashlib.md5(sign_source.encode("utf-8")).hexdigest()

    params = urllib.parse.urlencode(
        {
            "q": query,
            "from": from_lang,
            "to": to_lang,
            "appid": BAIDU_TRANSLATE_APPID,
            "salt": salt,
            "sign": sign,
        }
    )

    upstream_url = "{}?{}".format(BAIDU_TRANSLATE_ENDPOINT, params)
    upstream_request = urllib.request.Request(
        upstream_url,
        method="GET",
        headers={"Accept": "application/json"},
    )

    with urllib.request.urlopen(upstream_request, timeout=12) as response:
        return json.loads(response.read().decode("utf-8"))


@app.route("/healthz", methods=["GET"])
def healthz():
    return jsonify({"success": True, "service": "translate-proxy"})


@app.route("/api/translate", methods=["GET", "POST"])
def translate():
    if not BAIDU_TRANSLATE_APPID or not BAIDU_TRANSLATE_SECRET:
        return json_error(
            "Server missing Baidu Translate config. Set BAIDU_TRANSLATE_APPID and BAIDU_TRANSLATE_SECRET.",
            500,
            "CONFIG_MISSING",
        )

    payload = read_payload()
    query = str(payload.get("q", "")).strip()
    from_lang = str(payload.get("from", "auto")).strip() or "auto"
    to_lang = str(payload.get("to", "zh")).strip() or "zh"

    if not query:
        return json_error("Parameter q is required.", 400, "Q_REQUIRED")

    try:
        upstream = translate_via_baidu(query, from_lang, to_lang)
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", errors="ignore")
        return json_error(
            "Upstream translate HTTP error: {} {}".format(error.code, detail).strip(),
            502,
            "UPSTREAM_HTTP_ERROR",
        )
    except urllib.error.URLError as error:
        return json_error(
            "Upstream translate network error: {}".format(error.reason),
            502,
            "UPSTREAM_NETWORK_ERROR",
        )
    except Exception as error:  # pragma: no cover
        return json_error(
            "Translate proxy internal error: {}".format(error),
            500,
            "PROXY_INTERNAL_ERROR",
        )

    if "error_code" in upstream:
        return (
            jsonify(
                {
                    "success": False,
                    "error": upstream.get("error_msg", "Translate request failed."),
                    "errorCode": str(upstream.get("error_code", "")),
                }
            ),
            502,
        )

    trans_result = upstream.get("trans_result") or []
    result_text = "\n".join(
        str(item.get("dst", "")).strip() for item in trans_result if item.get("dst")
    )

    return jsonify(
        {
            "success": True,
            "from": upstream.get("from", from_lang),
            "to": upstream.get("to", to_lang),
            "result": result_text,
            "transResult": trans_result,
        }
    )


if __name__ == "__main__":
    host = os.environ.get("PROXY_HOST", "0.0.0.0")
    port = int(os.environ.get("TRANSLATE_PROXY_PORT", "18081"))
    app.run(host=host, port=port)
