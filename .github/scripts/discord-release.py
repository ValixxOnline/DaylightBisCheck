#!/usr/bin/env python3
import json
import os
import sys
import urllib.error
import urllib.request

API = "https://discord.com/api/v10"
USER_AGENT = "DiscordBot (https://github.com/ValixxOnline, 1.0)"
CHANGELOG_LIMIT = 2000

ADDONS = {
    "ValixxOnline/DaylightPolestar": {
        "title": "⭐  Daylight Polestar",
        "curse": "https://www.curseforge.com/wow/addons/daylight-polestar-daylightui-plugin",
        "thread": "1583595023633752175",
    },
    "ValixxOnline/DaylightNames": {
        "title": "🏷️  Daylight Names",
        "curse": "https://www.curseforge.com/wow/addons/daylight-names-daylightui-plugin",
        "thread": "1583595027785982115",
    },
    "ValixxOnline/DaylightBFC": {
        "title": "🧩  Daylight BFC",
        "curse": "https://www.curseforge.com/wow/addons/daylight-bfc-daylightui-plugin",
        "thread": "1583595034735808614",
    },
    "ValixxOnline/DaylightBisCheck": {
        "title": "🛡️  Daylight BiS Check",
        "curse": "https://www.curseforge.com/wow/addons/daylight-bis-check-daylightui-plugin",
        "thread": "1584288210731929724",
    },
    "ValixxOnline/DaylightQoL": {
        "title": "✨  Daylight QoL",
        "curse": "",
        "thread": "",
    },
}


def fail(message):
    print(message, file=sys.stderr)
    sys.exit(1)


def request(method, url, payload=None, token=None):
    data = None if payload is None else json.dumps(payload).encode("utf-8")
    headers = {"User-Agent": USER_AGENT, "Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bot {token}"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req) as resp:
            body = resp.read().decode("utf-8")
            return resp.status, body
    except urllib.error.HTTPError as err:
        detail = err.read().decode("utf-8", errors="replace")
        fail(f"{method} {url} failed: {err.code} {detail}")


def parse_changelog(text):
    versions = []
    current = None
    for raw in text.splitlines():
        line = raw.rstrip()
        if line.startswith("## "):
            current = {"version": line[3:].strip(), "lines": []}
            versions.append(current)
            continue
        if current is None or not line.strip():
            continue
        if line.startswith("### "):
            current["lines"].append(f"**{line[4:].strip()}**")
        else:
            current["lines"].append(line)
    return versions


def version_block(entry):
    body = "\n".join(entry["lines"])
    return f"**{entry['version']}**\n{body}" if body else f"**{entry['version']}**"


def build_changelog_message(repo, versions):
    header = f"**Changelog**\nhttps://github.com/{repo}/blob/master/CHANGELOG.md\n"
    blocks = [version_block(entry) for entry in versions]
    full = header + "\n" + "\n\n".join(blocks)
    if len(full) <= CHANGELOG_LIMIT:
        return full

    kept = []
    for index, block in enumerate(blocks):
        older = [entry["version"] for entry in versions[index + 1 :]]
        earlier = ""
        if older:
            earlier = "\n\n**Earlier**\n" + ". ".join(older) + ". Full notes are in the GitHub changelog."
        candidate = header + "\n" + "\n\n".join(kept + [block]) + earlier
        if len(candidate) > CHANGELOG_LIMIT:
            break
        kept.append(block)

    if not kept:
        fail("Changelog message does not fit in 2000 characters")

    older = [entry["version"] for entry in versions[len(kept) :]]
    message = header + "\n" + "\n\n".join(kept)
    if older:
        message += "\n\n**Earlier**\n" + ". ".join(older) + ". Full notes are in the GitHub changelog."
    if len(message) > CHANGELOG_LIMIT:
        fail("Changelog message does not fit in 2000 characters")
    return message


def announcement_notes(versions, version, release_body):
    for entry in versions:
        if entry["version"] == version and entry["lines"]:
            return "\n".join(entry["lines"])[:3900]
    if release_body.strip():
        return release_body.strip()[:3900]
    return "No changelog notes were published for this version."


def main():
    webhook = os.environ.get("DISCORD_WEBHOOK", "").strip()
    token = os.environ.get("DISCORD_BOT_TOKEN", "").strip()
    if not webhook:
        fail("DISCORD_WEBHOOK is not set")

    event_path = os.environ.get("GITHUB_EVENT_PATH")
    repo = os.environ.get("GITHUB_REPOSITORY", "")
    if not event_path or not repo:
        fail("GITHUB_EVENT_PATH and GITHUB_REPOSITORY are required")

    with open(event_path, encoding="utf-8") as handle:
        event = json.load(handle)

    release = event.get("release") or {}
    tag = release.get("tag_name") or ""
    version = tag[1:] if tag.startswith("v") else tag
    release_url = release.get("html_url") or f"https://github.com/{repo}/releases/tag/{tag}"
    release_body = release.get("body") or ""

    addon = ADDONS.get(repo, {"title": repo.split("/")[-1], "curse": "", "thread": ""})
    versions = []
    if os.path.exists("CHANGELOG.md"):
        with open("CHANGELOG.md", encoding="utf-8") as handle:
            versions = parse_changelog(handle.read())

    notes = announcement_notes(versions, version, release_body)
    links = [f"[GitHub release]({release_url})"]
    if addon["curse"]:
        links.insert(0, f"[CurseForge]({addon['curse']})")
    if addon["thread"]:
        links.append(f"[Changelog](https://discord.com/channels/202318171624046595/{addon['thread']})")

    payload = {
        "username": "Valixx Releases",
        "embeds": [
            {
                "title": f"{addon['title']} {version}",
                "color": 15844367,
                "description": notes,
                "fields": [{"name": "Links", "value": " · ".join(links)}],
                "footer": {"text": "World of Warcraft: Forever"},
            }
        ],
    }
    request("POST", f"{webhook}?wait=true", payload)
    print(f"Announced {addon['title']} {version}")

    thread = addon["thread"]
    if not thread:
        print("No changelog thread for this addon")
        return
    if not token:
        fail("DISCORD_BOT_TOKEN is not set")
    if not versions:
        fail("CHANGELOG.md has no versions")

    request("PATCH", f"{API}/channels/{thread}", {"archived": False}, token)
    request(
        "PATCH",
        f"{API}/channels/{thread}/messages/{thread}",
        {"content": build_changelog_message(repo, versions)},
        token,
    )
    request(
        "POST",
        f"{API}/channels/{thread}/messages",
        {"content": f"**{version} released.**"},
        token,
    )
    print(f"Updated changelog thread {thread}")


if __name__ == "__main__":
    main()
