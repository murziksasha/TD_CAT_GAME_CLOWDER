"""Write one player alley into content/maps and the two locale catalogues.

Official alleys (anything whose family is not "player") are never overwritten.
"""

import json
import os
import sys

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS_DIR)
sys.path.insert(0, TOOLS_DIR)

from map_rules import route_length, validate  # noqa: E402


def _locale_path(code):
    return os.path.join(ROOT, "content", "locales", "%s.json" % code)


def _json_escape(value):
    return json.dumps(value, ensure_ascii=False)


def upsert_locale(path, key, value):
    with open(path, "r", encoding="utf-8") as handle:
        text = handle.read()
    line = "  %s: %s" % (_json_escape(key), _json_escape(value))
    needle = "  %s:" % _json_escape(key)
    lines = text.splitlines()
    replaced = False
    for index, existing in enumerate(lines):
        if existing.startswith(needle):
            comma = "," if existing.rstrip().endswith(",") else ""
            lines[index] = line + comma
            replaced = True
            break
    if not replaced:
        close = None
        for index in range(len(lines) - 1, -1, -1):
            if lines[index].strip() == "}":
                close = index
                break
        if close is None:
            raise SystemExit("locale file has no closing brace: %s" % path)
        previous = close - 1
        while previous >= 0 and lines[previous].strip() == "":
            previous -= 1
        if previous >= 0 and not lines[previous].rstrip().endswith(","):
            lines[previous] = lines[previous] + ","
        lines.insert(close, line)
    body = "\n".join(lines)
    if not body.endswith("\n"):
        body += "\n"
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(body)


def save_payload(payload):
    data = payload.get("map")
    errors = validate(data) if isinstance(data, dict) else ["map is not an object"]
    if errors:
        print("\n".join(errors))
        return 1

    map_id = str(data.get("id", "")).strip()
    if not map_id or any(ch != "_" and not ch.isalnum() or ch.isupper() for ch in map_id):
        print("map id must be lowercase letters, numbers, and underscores")
        return 1

    measured = min(route_length(path["points"]) for path in data["paths"])
    data["path_length"] = round(measured, 4)
    data["family"] = "player"

    dest = os.path.join(ROOT, "content", "maps", "%s.json" % map_id)
    if os.path.exists(dest):
        with open(dest, "r", encoding="utf-8") as handle:
            existing = json.load(handle)
        if existing.get("family") != "player":
            print("refusing to overwrite official map %s" % map_id)
            return 1
        if not payload.get("overwrite"):
            print("refusing to overwrite %s" % map_id)
            return 1

    en_name = str(payload.get("en_name") or data.get("name") or map_id)
    uk_name = str(payload.get("uk_name") or en_name)
    with open(dest, "w", encoding="utf-8", newline="\n") as handle:
        json.dump(data, handle, indent=2, ensure_ascii=False)
        handle.write("\n")
    key = "map.%s" % map_id
    upsert_locale(_locale_path("en"), key, en_name)
    upsert_locale(_locale_path("uk"), key, uk_name)
    print("saved %s" % dest)
    return 0


def main():
    if len(sys.argv) != 2:
        print("usage: save_custom_map.py payload.json")
        return 2
    with open(sys.argv[1], "r", encoding="utf-8") as handle:
        payload = json.load(handle)
    return save_payload(payload)


if __name__ == "__main__":
    sys.exit(main())
