"""Lock the alley rules against the maps on disk, and round-trip one player alley."""

import json
import os
import subprocess
import sys

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS_DIR)
sys.path.insert(0, TOOLS_DIR)

from map_rules import validate  # noqa: E402
from save_custom_map import save_payload  # noqa: E402

MAPS_DIR = os.path.join(ROOT, "content", "maps")
PROBE_ID = "rule_probe_alley"


def _fail(message):
    print(message)
    return 1


def _check_disk_maps():
    names = [name for name in os.listdir(MAPS_DIR) if name.endswith(".json")]
    if not names:
        return _fail("no maps to check")
    for name in sorted(names):
        with open(os.path.join(MAPS_DIR, name), "r", encoding="utf-8") as handle:
            errors = validate(json.load(handle))
        if errors:
            return _fail("%s\n%s" % (name, "\n".join(errors)))
    print("existing maps pass geometry rules (%d)" % len(names))
    return 0


def _check_illegal():
    with open(os.path.join(MAPS_DIR, "sunny_gutter.json"), "r", encoding="utf-8") as handle:
        data = json.load(handle)
    data["path_length"] = 1
    errors = validate(data)
    if not any("path_length" in error for error in errors):
        return _fail("a wrong path_length was accepted")
    print("illegal path_length rejected")
    return 0


def _round_trip():
    probe = os.path.join(MAPS_DIR, "%s.json" % PROBE_ID)
    if os.path.exists(probe):
        os.remove(probe)
    en_path = os.path.join(ROOT, "content", "locales", "en.json")
    uk_path = os.path.join(ROOT, "content", "locales", "uk.json")
    with open(en_path, "rb") as handle:
        en_before = handle.read()
    with open(uk_path, "rb") as handle:
        uk_before = handle.read()
    with open(os.path.join(MAPS_DIR, "sunny_gutter.json"), "r", encoding="utf-8") as handle:
        data = json.load(handle)
    data["id"] = PROBE_ID
    data["name"] = "Rule Probe"
    data["family"] = "player"
    for obstacle, tag in zip(data["obstacles"], ("small", "medium", "large")):
        obstacle["id"] = "%s_%s" % (PROBE_ID, tag)
    try:
        code = save_payload({
            "map": data,
            "en_name": "Rule Probe",
            "uk_name": "Пробний провулок",
            "overwrite": False,
        })
        if code != 0:
            return _fail("save_payload returned %s" % code)
        with open(probe, "r", encoding="utf-8") as handle:
            saved = json.load(handle)
        errors = validate(saved)
        if errors:
            return _fail("saved probe is illegal\n%s" % "\n".join(errors))
        if saved.get("family") != "player":
            return _fail("probe family was not player")
        with open(en_path, "r", encoding="utf-8") as handle:
            if json.load(handle).get("map.%s" % PROBE_ID) != "Rule Probe":
                return _fail("English name was not written")
        with open(uk_path, "r", encoding="utf-8") as handle:
            if json.load(handle).get("map.%s" % PROBE_ID) != "Пробний провулок":
                return _fail("Ukrainian name was not written")
        refused = save_payload({
            "map": json.load(open(os.path.join(MAPS_DIR, "sunny_gutter.json"), encoding="utf-8")),
            "en_name": "Sunny Gutter",
            "uk_name": "Sunny Gutter",
            "overwrite": True,
        })
        if refused == 0:
            return _fail("official overwrite was allowed")
        print("player alley round-trip ok")
        return 0
    finally:
        if os.path.exists(probe):
            os.remove(probe)
        with open(en_path, "wb") as handle:
            handle.write(en_before)
        with open(uk_path, "wb") as handle:
            handle.write(uk_before)


def _branch_names():
    result = subprocess.run(
        [sys.executable, os.path.join(TOOLS_DIR, "publish_map.py"), "--self-test"],
        capture_output=True,
        text=True,
        cwd=ROOT,
    )
    if result.returncode != 0:
        return _fail(result.stdout + result.stderr)
    print(result.stdout.strip())
    return 0


def main():
    for check in (_check_disk_maps, _check_illegal, _round_trip, _branch_names):
        code = check()
        if code != 0:
            return code
    print("map rules ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
