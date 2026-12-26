#!/usr/bin/env bash
# Publish finished GitHub releases to nostr. See packages/app/RELEASE.md.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: tool/nostr_release.sh TARGET VERSION [FLAVOR...] [options]

  apps VERSION [FLAVOR...]   Android apps: repository releases and Zapstore
  web VERSION [FLAVOR...]    web app Docker images
  coordinator VERSION        coordinator Docker image

FLAVOR is bitblik, bitway, bittwint or veksli; all four when omitted.

  --dry-run             prepare and check everything, publish nothing
  --nsec-file PATH      sign with the key in this file
  --nbunksec-file PATH  sign with the remote signer in this file
  -h, --help            show help

Without a key file, ngit signs with its saved account for the project key.
Environment: BLOSSOM_SERVERS, space separated, for the image files.
EOF
}

die() { echo "Error: $*" >&2; exit 1; }

# Anything signed by another key is refused, by ngit too.
npub="${NOSTR_RELEASE_NPUB:-npub1k3g092rlzvn7nftz3jte9pkx63zp705nh78r6hjpjm55fjg7r2cqx8stj3}"
repo="${NOSTR_RELEASE_REPO:-nostr://$npub/relay.ngit.dev/bitblik}"
github="${NOSTR_RELEASE_GITHUB:-https://github.com/bit-blik}"
registry="${NOSTR_RELEASE_REGISTRY:-ghcr.io/bit-blik}"
gateway=ncontainer.io
read -ra blossom_servers <<< "${BLOSSOM_SERVERS:-https://relay.ngit.dev https://nostr.download https://blossom.primal.net}"
# Certificate that signs the released APKs.
apk_certificate=c83910578a7ba420432543f53590baab76405c57a2a9ac535fcdf01e35f94e88
declare -A app_ids=([bitblik]=app.bitblik [bitway]=me.bitway [bittwint]=app.bittwint [veksli]=li.veks)

dry_run=false
signer=(--signer "$npub")
args=()
while (($#)); do
  case "$1" in
    --dry-run) dry_run=true; shift ;;
    --nsec-file | --nbunksec-file) signer=("$1" "${2:?$1 needs a path}"); shift 2 ;;
    -h | --help) usage; exit 0 ;;
    -*) usage >&2; die "unknown option $1" ;;
    *) args+=("$1"); shift ;;
  esac
done
((${#args[@]} >= 2)) || { usage >&2; exit 2; }
target="${args[0]}"
version="${args[1]#v}"
flavors=("${args[@]:2}")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] || die "'$version' is not a version"

case "$target" in
  apps | web)
    tag="v$version"
    changelog=packages/app/CHANGELOG.md
    ((${#flavors[@]})) || flavors=(bitblik bitway bittwint veksli)
    for flavor in "${flavors[@]}"; do
      [[ -n "${app_ids[$flavor]:-}" ]] || die "unknown flavor '$flavor'"
    done
    ;;
  coordinator)
    tag="coordinator-v$version"
    changelog=packages/coordinator/CHANGELOG.md
    ((${#flavors[@]} == 0)) || die "the coordinator has no flavors"
    ;;
  *) usage >&2; die "unknown target '$target'" ;;
esac

channel=main
[[ "$version" != *-* ]] || channel=beta

cd "$(dirname "${BASH_SOURCE[0]}")/.."
for tool in git jq ngit; do
  command -v "$tool" >/dev/null || die "$tool is required"
done
commit="$(git rev-parse -q --verify "refs/tags/$tag^{commit}")" ||
  die "git tag $tag not found; run: git fetch origin tag $tag"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# The changelog as released. A pre-release uses the entry of its version.
git show "$commit:$changelog" | awk -v heading="## [${version%%-*}]" '
  index($0, "## [") == 1 { found = (index($0, heading) == 1); next }
  found
' > "$work/notes.md"
grep -q '[^[:space:]]' "$work/notes.md" || die "$changelog has no entry for ${version%%-*} at $tag"

# Prints what each relay and file server did. ngit is content with one of each.
summary() {
  jq -r '.result
    | ((.publication.relays // .relays // [])[]
        | "  \(.url): \(if .accepted == true or .status == "complete" then "ok" else "INCOMPLETE" end)"),
      ([(.blobs // [])[].servers[]] | group_by(.server // .url)[]
        | "  \(.[0].server // .[0].url): \(map(select(.status == "stored" or .status == "already_present")) | length) of \(length) files")' "$1"
}

run_ngit() { # RESULT_FILE ARG...
  local result="$1"
  shift
  if $dry_run; then
    printf 'Would run: ngit'; printf ' %q' "$@"; echo
    return
  fi
  if ! ngit --repo "$repo" "${signer[@]}" "$@" --json > "$result"; then
    if jq -e '.error.message? // "" | test("^release .* already exists")' "$result" >/dev/null 2>&1; then
      echo "  already on nostr, left as it is"
      return
    fi
    jq -r '"ngit: \(.error | .message? // .)"' "$result" >&2 || cat "$result" >&2
    return 1
  fi
  summary "$result"
}

publish_release() { # MANIFEST APP_ID
  echo "Publishing $2 $version ($channel)"
  if $dry_run; then jq . "$1"; fi
  run_ngit "$work/release-$2.json" release publish "$version" --app "$2" \
    --manifest "$1" --notes-file "$work/notes.md" --channel "$channel" \
    --commit "$commit"
}

prepare_app() { # FLAVOR
  local flavor="$1" id="${app_ids[$1]}" apk="$work/$1.apk"
  local url="$github/$flavor/releases/download/$tag/$flavor-app-android-arm64-v8a.apk"
  curl -fsSL --retry 3 -o "$apk" "$url" || die "could not download $url"
  zsp utils extract-apk "$apk" > "$work/$flavor.apk.json" || die "$url is not a valid APK"
  jq -e --arg id "$id" --arg version "$version" --arg certificate "$apk_certificate" \
    --arg url "$url" --arg npub "$npub" '.apk
    | if .package_id != $id then error("package is \(.package_id), not \($id)")
      elif .version_name != $version then error("APK version is \(.version_name), not \($version)")
      elif .certificate_hash != $certificate then error("signed with another certificate: \(.certificate_hash)")
      else {
        schema: 1, application: $id, pubkey: $npub,
        publication: {zapstore_relay: true},
        assets: [{
          source: $url,
          mime: "application/vnd.android.package-archive",
          platforms: [.architectures[] | "android-\(.)"],
          min_platform_version: "\(.min_sdk)",
          target_platform_version: "\(.target_sdk)",
          android: {version_code, certificate_sha256: [.certificate_hash]}
        }]
      } end' "$work/$flavor.apk.json" > "$work/$flavor.json" || die "$url was refused"
  rm "$apk"
  echo "  $flavor: ok"
}

apps() {
  command -v zsp >/dev/null || die "zsp is required: https://github.com/zapstore/zsp"
  echo "Downloading and checking APKs"
  local pids=() flavor pid
  for flavor in "${flavors[@]}"; do prepare_app "$flavor" & pids+=($!); done
  for pid in "${pids[@]}"; do wait "$pid" || die "nothing was published"; done
  for flavor in "${flavors[@]}"; do publish_release "$work/$flavor.json" "${app_ids[$flavor]}"; done
}

skopeo_copy() { # SOURCE TAG - into the layout $work/layout
  if command -v skopeo >/dev/null; then
    skopeo copy --quiet --all --preserve-digests "${1//@layout/$work/layout}" "oci:$work/layout:$2"
  else
    # In rootless Docker the container's root is this user already.
    local user=(--user "$(id -u):$(id -g)")
    [[ "$(docker info -f '{{.SecurityOptions}}')" != *rootless* ]] || user=()
    docker run --rm "${user[@]}" -e TMPDIR=/work -v "$work:/work" \
      quay.io/skopeo/stable:v1.25.1 copy --quiet --all --preserve-digests \
      "${1//@layout//work/layout}" "oci:/work/layout:$2"
  fi
}

# Adds an image to the layout under the given tags, and its platforms to
# assets.jsonl. VARIANT may be empty.
add_image() { # NAME SOURCE VARIANT TAG...
  local name="$1" source="$2" variant="$3" first="$4" tag index
  shift 4
  echo "Fetching $source"
  skopeo_copy "docker://$source" "$first" || die "could not copy $source"
  for tag in "$@"; do skopeo_copy "oci:@layout:$first" "$tag"; done
  index="$(jq -er --arg tag "$first" '.manifests[]
    | select(.annotations["org.opencontainers.image.ref.name"] == $tag) | .digest' "$work/layout/index.json")"
  # Skips the build attestations, whose platform is unknown.
  jq -c --arg name "$name-$first" --arg variant "$variant" --arg server "${blossom_servers[0]}" '
    {amd64: "linux-x86_64", arm64: "linux-aarch64"} as $platforms
    | .manifests[] | select(.platform.os == "linux" and $platforms[.platform.architecture])
    | {
        source: "\($server)/\(.digest | ltrimstr("sha256:"))",
        filename: "\($name)-linux-\(.platform.architecture).manifest.json",
        mime: "application/vnd.oci.image.manifest.v1+json",
        platforms: [$platforms[.platform.architecture]]
      } + if $variant == "" then {} else {variant: $variant} end' \
    "$work/layout/blobs/sha256/${index#sha256:}" >> "$work/assets.jsonl"
  [[ -s "$work/assets.jsonl" ]] || die "$source has no image for linux"
  printf '%s\n' "docker pull $gateway/$npub/$name:$first" >> "$work/pull"
}

# ngit creates the application itself only in a repository without any.
ensure_application() { # APP_ID NAME SUMMARY
  local view="$work/application.json" platforms=() platform
  if ngit --repo "$repo" release app view "$1" --json > "$view" 2>/dev/null; then return; fi
  jq -e '.error.message | test("was not found")' "$view" >/dev/null || die "could not look up $1 on nostr"
  while read -r platform; do platforms+=(--platform "$platform"); done \
    < <(jq -r '.platforms[]' "$work/assets.jsonl" | sort -u)
  echo "Creating application $1"
  run_ngit "$work/created.json" release app init --id "$1" --name "$2" --summary "$3" \
    --description "$3" --license MIT --website https://bitblik.app \
    --icon https://raw.githubusercontent.com/bit-blik/bitblik/main/packages/app/assets/logo.png \
    "${platforms[@]}"
}

publish_images() { # NAME APP_ID TITLE SUMMARY
  local servers=() server
  for server in "${blossom_servers[@]}"; do servers+=(--blossom-server "$server"); done
  echo "Publishing container $1"
  run_ngit "$work/container.json" container publish "$1" --layout "$work/layout" --no-manifest \
    --title "$3" --description "$4" --source https://github.com/bit-blik/bitblik "${servers[@]}"

  { printf '\n## Docker\n\n```\n'; cat "$work/pull"; printf '```\n'; } >> "$work/notes.md"
  jq -s --arg id "$2" --arg npub "$npub" '{
    schema: 1, application: $id, pubkey: $npub,
    publication: {add_application_platforms: true}, assets: .
  }' "$work/assets.jsonl" > "$work/images.json"
  ensure_application "$2" "$3" "$4"
  publish_release "$work/images.json" "$2"
}

case "$target" in
  apps) apps ;;
  web)
    for flavor in "${flavors[@]}"; do
      tags=("$version-$flavor")
      [[ $channel != main ]] || tags+=("$flavor")
      add_image app-web "$registry/app-web:$version-$flavor-release" "$flavor" "${tags[@]}"
    done
    publish_images app-web app.bitblik.web "BitBlik web app" \
      "Web app for BitBlik, BitWay, BitTwint and veks.li, as a Docker image"
    ;;
  coordinator)
    tags=("$version")
    [[ $channel != main ]] || tags+=(latest)
    add_image coordinator "$registry/coordinator:$version" "" "${tags[@]}"
    publish_images coordinator app.bitblik.coordinator "BitBlik coordinator" \
      "Server that runs BitBlik offers, as a Docker image"
    ;;
esac
if $dry_run; then echo "Dry run: nothing was published."; fi
