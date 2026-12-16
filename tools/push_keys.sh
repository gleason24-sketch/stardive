#!/bin/zsh
# Hand the API keys in the environment to the app on the phone, which stores them in its
# Keychain. Needs a debug build of Stardive running and its port forwarded:
#   iproxy 8201:8201
# Prints which keys the app now holds, never their values.
source "${0:A:h}/dev-keys.sh"
if [ -z "${GHOSTLAB_API_KEY:-}" ] && [ -f "$HOME/OpenSource/gateway/.env" ]; then
  GHOSTLAB_API_KEY="$(grep -E '^HIVE_TOKEN=' "$HOME/OpenSource/gateway/.env" | head -1 | cut -d= -f2- | tr -d "\"' \r\n")"
  export GHOSTLAB_API_KEY
fi
if [ -z "${GHOSTLAB_URL:-}" ] && command -v tailscale >/dev/null 2>&1; then
  TS_DNS="$(tailscale status --json 2>/dev/null | /usr/bin/python3 -c 'import json,sys; d=json.load(sys.stdin); print((d.get("Self",{}).get("DNSName") or "").rstrip("."))' 2>/dev/null || true)"
  if [ -n "$TS_DNS" ]; then
    export GHOSTLAB_URL="https://${TS_DNS}/v1/chat/completions"
  fi
fi
python3 -I - <<'PY'
import json, os, urllib.request

names = {"openrouter": "OPENROUTER_API_KEY", "soniox": "SONIOX_API_KEY",
         "cerebras": "CEREBRAS_API_KEY", "gmi": "GMI_API_KEY",
         "ghostlab": "GHOSTLAB_API_KEY", "ghostlab_url": "GHOSTLAB_URL"}
keys = {name: os.environ[variable] for name, variable in names.items() if os.environ.get(variable)}
request = urllib.request.Request("http://127.0.0.1:8201/secrets", data=json.dumps(keys).encode(),
                                 headers={"Content-Type": "application/json"}, method="POST")
if not keys:
    raise SystemExit("no keys in the environment: set OPENROUTER_API_KEY, SONIOX_API_KEY, or GHOSTLAB_API_KEY")
try:
    with urllib.request.urlopen(request, timeout=10) as response:
        stored = json.load(response).get("secrets", {})
except OSError:
    raise SystemExit("Stardive is not answering on 127.0.0.1:8201: is the app open on the phone, "
                     "and is `iproxy 8201:8201` running?")
print("stored on the phone:", ", ".join(sorted(name for name, present in stored.items() if present)) or "nothing")
PY
