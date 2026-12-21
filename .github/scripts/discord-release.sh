#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${DISCORD_WEBHOOK:-}" ]]; then
  echo "DISCORD_WEBHOOK is not set"
  exit 1
fi

tag=$(jq -r '.release.tag_name' "$GITHUB_EVENT_PATH")
release_url=$(jq -r '.release.html_url' "$GITHUB_EVENT_PATH")
release_body=$(jq -r '.release.body // empty' "$GITHUB_EVENT_PATH")
version="${tag#v}"

title=""
curse=""
forum=""

case "$GITHUB_REPOSITORY" in
  ValixxOnline/DaylightPolestar)
    title="⭐  Daylight Polestar ${version}"
    curse="https://www.curseforge.com/wow/addons/daylight-polestar-daylightui-plugin"
    forum="https://discord.com/channels/202318171624046595/1583595023633752175"
    ;;
  ValixxOnline/DaylightNames)
    title="🏷️  Daylight Names ${version}"
    curse="https://www.curseforge.com/wow/addons/daylight-names-daylightui-plugin"
    forum="https://discord.com/channels/202318171624046595/1583595027785982115"
    ;;
  ValixxOnline/DaylightBFC)
    title="🧩  Daylight BFC ${version}"
    curse="https://www.curseforge.com/wow/addons/daylight-bfc-daylightui-plugin"
    forum="https://discord.com/channels/202318171624046595/1583595034735808614"
    ;;
  ValixxOnline/DaylightBisCheck)
    title="🛡️  Daylight BiS Check ${version}"
    curse="https://www.curseforge.com/wow/addons/daylight-bis-check-daylightui-plugin"
    forum="https://discord.com/channels/202318171624046595/1584288210731929724"
    ;;
  ValixxOnline/DaylightQoL)
    title="✨  Daylight QoL ${version}"
    ;;
  *)
    title="${GITHUB_REPOSITORY##*/} ${version}"
    ;;
esac

notes=""
if [[ -f CHANGELOG.md ]]; then
  notes=$(awk -v ver="$version" '
    $0 == "## " ver { grab=1; next }
    grab && /^## / { exit }
    grab { print }
  ' CHANGELOG.md | sed '/^[[:space:]]*$/d')
fi

if [[ -z "$notes" ]]; then
  notes="$release_body"
fi

if [[ -z "$notes" ]]; then
  notes="No changelog notes were published for this version."
fi

notes="${notes:0:3900}"

links="[GitHub release](${release_url})"
if [[ -n "$curse" ]]; then
  links="[CurseForge](${curse}) · ${links}"
fi
if [[ -n "$forum" ]]; then
  links="${links} · [Changelog](${forum})"
fi

payload=$(jq -n \
  --arg title "$title" \
  --arg desc "$notes" \
  --arg links "$links" \
  '{
    username: "Valixx Releases",
    embeds: [{
      title: $title,
      color: 15844367,
      description: $desc,
      fields: [{ name: "Links", value: $links }],
      footer: { text: "World of Warcraft: Forever" }
    }]
  }')

curl -fsS -H "Content-Type: application/json" -d "$payload" "${DISCORD_WEBHOOK}?wait=true" >/dev/null
echo "Posted ${title}"
