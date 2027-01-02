#!/usr/bin/env bash
# Publishes a built place file through Roblox Open Cloud and waits for the result.
# Needs PLACE_ID and ROBLOX_API_KEY. The key is never printed and never an argument of a command.
set -euo pipefail

file="$1"
api="https://apis.roblox.com/assets/v1"

if [[ -z "${ROBLOX_API_KEY:-}" ]]; then
  echo "::error::The repository secret ROBLOX_API_KEY is missing."
  exit 1
fi

call() {
  curl --silent --show-error --fail-with-body --max-time 120 --header @<(printf 'x-api-key: %s' "$ROBLOX_API_KEY") "$@"
}

if ! answer=$(call --request PATCH "$api/assets/$PLACE_ID" \
  --form-string "request={\"assetId\": $PLACE_ID, \"assetType\": \"Place\", \"published\": true}" \
  --form "fileContent=@$file;type=application/octet-stream"); then
  echo "::error::Roblox refused the upload: $(tr '\n' ' ' <<<"$answer")"
  exit 1
fi

operation=$(jq -r '.path // empty' <<<"$answer")
if [[ ! "$operation" =~ ^operations/[A-Za-z0-9_-]+$ ]]; then
  echo "::error::Unexpected answer from Roblox: $(tr '\n' ' ' <<<"$answer")"
  exit 1
fi

for _ in $(seq 1 40); do
  state=$(call "$api/$operation") || state='{}'
  if [[ $(jq -r '.done // false' <<<"$state") == true ]]; then
    if [[ $(jq -r '.response.isPublished // false' <<<"$state") == true ]]; then
      echo "::notice::Published version $(jq -r '.response.revisionId' <<<"$state")"
      exit 0
    fi
    if grep -q PlaceOngoingTeamCreateSession <<<"$state"; then
      echo "::error::The place is still open in Roblox Studio. Close it there, then run this job again."
      exit 1
    fi
    echo "::error::Roblox did not publish: $(jq -c '.error // .response' <<<"$state")"
    exit 1
  fi
  sleep 3
done
echo "::error::No result from Roblox after two minutes. Check the version history before trying again."
exit 1
