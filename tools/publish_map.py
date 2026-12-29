"""Open a pull request that adds one saved player alley.

The game stores no GitHub token. This uses the gh login already on the computer.
The working tree is left alone: the commit is made in a separate git worktree
from origin/new_maps, and only the map file plus its two locale keys are added.

Usage:
  python tools/publish_map.py <map_id>
  python tools/publish_map.py --self-test
"""

import datetime
import json
import os
import subprocess
import sys
import tempfile

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS_DIR)
sys.path.insert(0, TOOLS_DIR)

from map_rules import validate  # noqa: E402
from save_custom_map import _locale_path, upsert_locale  # noqa: E402


def next_branch_name(map_id, day, taken):
    base = "%s-%s" % (map_id, day)
    if base not in taken:
        return base
    number = 2
    while "%s-%d" % (base, number) in taken:
        number += 1
    return "%s-%d" % (base, number)


def _run(args, cwd):
    return subprocess.run(args, cwd=cwd, capture_output=True, text=True)


def _need(result, what):
    if result.returncode != 0:
        detail = (result.stderr or result.stdout or "").strip()
        raise SystemExit("%s failed.\n%s" % (what, detail))
    return result


def _self_test():
    taken = {"harbor-2026-12-08", "harbor-2026-12-08-2"}
    assert next_branch_name("harbor", "2026-12-08", taken) == "harbor-2026-12-08-3"
    assert next_branch_name("other", "2026-12-08", taken) == "other-2026-12-08"
    print("publish branch names ok")
    return 0


def _remote_heads():
    result = _need(_run(["git", "ls-remote", "--heads", "origin"], ROOT), "git ls-remote")
    names = set()
    for line in result.stdout.splitlines():
        parts = line.split()
        if len(parts) == 2 and parts[1].startswith("refs/heads/"):
            names.add(parts[1][len("refs/heads/"):])
    return names


def _ensure_new_maps(heads):
    if "new_maps" in heads:
        return
    symbolic = _need(
        _run(["git", "symbolic-ref", "refs/remotes/origin/HEAD"], ROOT),
        "finding the default branch",
    )
    default = symbolic.stdout.strip().split("/")[-1]
    if not default:
        raise SystemExit("Could not tell the default branch.")
    _need(
        _run(["git", "push", "origin", "refs/remotes/origin/%s:refs/heads/new_maps" % default], ROOT),
        "creating new_maps",
    )
    _need(_run(["git", "fetch", "origin", "new_maps"], ROOT), "fetching new_maps")


def publish(map_id):
    map_path = os.path.join(ROOT, "content", "maps", "%s.json" % map_id)
    if not os.path.isfile(map_path):
        raise SystemExit("No saved map at content/maps/%s.json" % map_id)
    with open(map_path, "r", encoding="utf-8") as handle:
        data = json.load(handle)
    if data.get("family") != "player":
        raise SystemExit("%s is an official map and is not published from the constructor." % map_id)
    errors = validate(data)
    if errors:
        raise SystemExit("\n".join(errors))

    auth = _run(["gh", "auth", "status"], ROOT)
    if auth.returncode != 0:
        raise SystemExit("gh is not logged in on this computer.\n%s" % (auth.stderr or auth.stdout).strip())

    _need(_run(["git", "fetch", "origin"], ROOT), "git fetch")
    heads = _remote_heads()
    _ensure_new_maps(heads)
    heads = _remote_heads()

    day = datetime.date.today().isoformat()
    branch = next_branch_name(map_id, day, heads)
    en_key = "map.%s" % map_id
    with open(_locale_path("en"), "r", encoding="utf-8") as handle:
        en_name = json.load(handle).get(en_key, data.get("name", map_id))
    with open(_locale_path("uk"), "r", encoding="utf-8") as handle:
        uk_name = json.load(handle).get(en_key, en_name)

    work = tempfile.mkdtemp(prefix="clowder-map-")
    try:
        _need(
            _run(["git", "worktree", "add", "-b", branch, work, "origin/new_maps"], ROOT),
            "creating the worktree",
        )
        dest_map = os.path.join(work, "content", "maps", "%s.json" % map_id)
        with open(map_path, "r", encoding="utf-8") as handle:
            body = handle.read()
        with open(dest_map, "w", encoding="utf-8", newline="\n") as handle:
            handle.write(body)
        upsert_locale(os.path.join(work, "content", "locales", "en.json"), en_key, en_name)
        upsert_locale(os.path.join(work, "content", "locales", "uk.json"), en_key, uk_name)

        title = "Add map %s (%s)" % (en_name, day)
        pr_body = "\n".join([
            "Add this alley to the playable list.",
            "",
            "- id: %s" % map_id,
            "- name: %s" % en_name,
            "- band: %s" % data.get("band", ""),
            "- path length: %s" % data.get("path_length", ""),
            "",
            "Saved from the in-game map constructor.",
            "",
        ])
        _need(_run(["git", "add", "--", "content/maps/%s.json" % map_id, "content/locales/en.json", "content/locales/uk.json"], work), "git add")
        commit = _run(["git", "commit", "-m", title], work)
        if commit.returncode != 0:
            raise SystemExit("git commit failed.\n%s" % (commit.stderr or commit.stdout).strip())
        _need(_run(["git", "push", "-u", "origin", branch], work), "git push")
        pr = _run([
            "gh", "pr", "create",
            "--base", "new_maps",
            "--head", branch,
            "--title", title,
            "--body", pr_body,
        ], work)
        if pr.returncode != 0:
            raise SystemExit("The branch %s was pushed, and the pull request was not opened.\n%s" % (branch, (pr.stderr or pr.stdout).strip()))
        url = (pr.stdout or "").strip().splitlines()[-1]
        print(url)
        return 0
    finally:
        _run(["git", "worktree", "remove", "--force", work], ROOT)
        if os.path.isdir(work):
            try:
                os.rmdir(work)
            except OSError:
                pass


def main():
    if len(sys.argv) == 2 and sys.argv[1] == "--self-test":
        return _self_test()
    if len(sys.argv) != 2:
        print("usage: publish_map.py <map_id>")
        return 2
    return publish(sys.argv[1])


if __name__ == "__main__":
    sys.exit(main())
