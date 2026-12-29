#!/usr/bin/env bash
# Publish the files that tool/release.sh built to nostr. See
# packages/app/RELEASE.md.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: tool/nostr_release.sh PART VERSION [FLAVOR...] [options]

  apps VERSION [FLAVOR...]   Android apps: repository releases and Zapstore
  cli VERSION                command line programs for Linux
  web VERSION [FLAVOR...]    web app Docker images
  bot VERSION                Telegram bot Docker image
  coordinator VERSION        coordinator Docker image
  dashboard VERSION          coordinator dashboard Docker image

FLAVOR is bitblik, bitway, bittwint or veksli; all four when omitted.
tool/release.sh builds the files and runs this script.

  --dry-run             check everything, publish nothing
  --all-abis            publish the apps for 32-bit ARM and x86_64 as well
  --nsec-file PATH      sign with the key in this file
  --nbunksec-file PATH  sign with the remote signer in this file
  -h, --help            show help

Without a key file, ngit signs with its saved account for the project key.
Environment: BLOSSOM_SERVERS, space separated, for the files.
EOF
}

die() { echo "Error: $*" >&2; exit 1; }

# Anything signed by another key is refused, by ngit too.
npub="${NOSTR_RELEASE_NPUB:-npub1k3g092rlzvn7nftz3jte9pkx63zp705nh78r6hjpjm55fjg7r2cqx8stj3}"
repo="${NOSTR_RELEASE_REPO:-nostr://$npub/relay.ngit.dev/bitblik}"
# Certificate that signs the released APKs.
apk_certificate="${NOSTR_RELEASE_CERTIFICATE:-c83910578a7ba420432543f53590baab76405c57a2a9ac535fcdf01e35f94e88}"
source_url=https://gitworkshop.dev/bitblik.app/relay.ngit.dev/bitblik
gateway=ncontainer.io
# The gateway behind "docker pull" does not read the relays of the repository.
container_relays=(--relay wss://relay.ditto.pub --relay wss://relay.primal.net --relay wss://nostr.mom)
declare -A app_ids=([bitblik]=app.bitblik [bitway]=me.bitway [bittwint]=app.bittwint [veksli]=li.veks)

dry_run=false
abis=(arm64-v8a)
signer=(--signer "$npub")
args=()
while (($#)); do
  case "$1" in
    --dry-run) dry_run=true; shift ;;
    --all-abis) abis=(arm64-v8a armeabi-v7a x86_64); shift ;;
    --nsec-file | --nbunksec-file) signer=("$1" "$(realpath "${2:?$1 needs a path}")"); shift 2 ;;
    -h | --help) usage; exit 0 ;;
    -*) usage >&2; die "unknown option $1" ;;
    *) args+=("$1"); shift ;;
  esac
done
((${#args[@]} >= 2)) || { usage >&2; exit 2; }
part="${args[0]}"
version="${args[1]#v}"
flavors=("${args[@]:2}")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] || die "'$version' is not a version"

tag="v$version"
changelog=packages/app/CHANGELOG.md
servers="https://nostr.download https://blossom.primal.net"
case "$part" in
  # Zapstore's own server already holds the earlier APKs.
  apps) servers="https://cdn.zapstore.dev https://blossom.primal.net" ;;
  cli | web | bot) ;;
  coordinator | dashboard) tag="coordinator-v$version"; changelog=packages/coordinator/CHANGELOG.md ;;
  *) usage >&2; die "unknown part '$part'" ;;
esac
case "$part" in
  apps | web)
    ((${#flavors[@]})) || flavors=(bitblik bitway bittwint veksli)
    for flavor in "${flavors[@]}"; do
      [[ -n "${app_ids[$flavor]:-}" ]] || die "unknown flavor '$flavor'"
    done
    ;;
  *) ((${#flavors[@]} == 0)) || die "$part has no flavors" ;;
esac
server_args=()
for server in ${BLOSSOM_SERVERS:-$servers}; do server_args+=(--blossom-server "$server"); done

channel=main
[[ "$version" != *-* ]] || channel=beta

cd "$(dirname "${BASH_SOURCE[0]}")/.."
for tool in git jq ngit curl; do
  command -v "$tool" >/dev/null || die "$tool is required"
done
commit="$(git rev-parse -q --verify "refs/tags/$tag^{commit}")" || die "git tag $tag not found"
# ngit takes only files named relative to the repository.
dist="dist/$tag"
[[ -d "$dist" ]] || die "$PWD/$dist does not exist; build it with tool/release.sh"

# Next to the built files, so that the images can be linked instead of copied.
work="$(mktemp -d -p "$dist" publish.XXXXXX)"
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
      ([(.blobs // .blossom.uploads // [])[] | (.servers // .operations // [])[]] | group_by(.server // .url)[]
        | "  \(.[0].server // .[0].url): \(map(select(.status == "stored" or .status == "already_present")) | length) of \(length) files")' "$1"
}

# Shortens ngit's progress, one JSON object per line, to uploads and problems.
progress() {
  jq -Rr --unbuffered '. as $line | (fromjson? // {level: "error", message: $line}) | .event as $event
    | if $event.kind? == "upload_batch_started"
      then "  uploading \($event.batch)/\($event.batches), \($event.bytes / $event.placements / 1e6 * 10 | ceil / 10) MB"
      elif $event.kind? == "placement_finished" and $event.status == "failed"
      then "  \($event.server) \($event.message // "failed")"
      elif .level? == "warning" or .level? == "error" then "  \(.message)"
      else empty end' >&2
}

run_ngit() { # RESULT_FILE ARG...
  local result="$1"
  shift
  if $dry_run; then
    printf 'Would run: ngit'; printf ' %q' "$@"; echo
    return
  fi
  if ! ngit --repo "$repo" "${signer[@]}" "$@" --json 2>&1 > "$result" | progress; then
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
    --commit "$commit" "${server_args[@]}"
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

# Publishes the files listed in assets.jsonl.
publish_assets() { # APP_ID NAME SUMMARY
  jq -s --arg id "$1" --arg npub "$npub" '{
    schema: 1, application: $id, pubkey: $npub,
    publication: {add_application_platforms: true}, assets: .
  }' "$work/assets.jsonl" > "$work/assets.json"
  ensure_application "$1" "$2" "$3"
  publish_release "$work/assets.json" "$1"
}

prepare_app() { # FLAVOR
  local flavor="$1" id="${app_ids[$1]}" abi apk
  for abi in "${abis[@]}"; do
    apk="$dist/files/$flavor-app-android-$abi.apk"
    [[ -f "$apk" ]] || die "$apk is missing; build it with tool/release.sh"
    zsp utils extract-apk "$apk" > "$work/apk.json" || die "$apk is not a valid, signed APK"
    # ngit reads version code, platforms and certificate from the APK itself.
    jq -e --arg id "$id" --arg version "$version" --arg certificate "$apk_certificate" \
      --arg apk "$apk" --arg abi "$abi" '.apk
      | if .package_id != $id then error("package is \(.package_id), not \($id)")
        elif .version_name != $version then error("APK version is \(.version_name), not \($version)")
        elif .architectures != [$abi] then error("APK is for \(.architectures), not \($abi)")
        elif .certificate_hash != $certificate then error("signed with another certificate: \(.certificate_hash)")
        else {file: $apk, mime: "application/vnd.android.package-archive"} end' \
      "$work/apk.json" >> "$work/$flavor.jsonl" || die "$apk was refused; nothing was published"
  done
  jq -s --arg id "$id" --arg npub "$npub" '{
    schema: 1, application: $id, pubkey: $npub,
    publication: {zapstore_relay: true, add_application_platforms: true}, assets: .
  }' "$work/$flavor.jsonl" > "$work/$flavor.json"
}

apps() {
  command -v zsp >/dev/null || die "zsp is required: https://github.com/zapstore/zsp"
  local flavor
  for flavor in "${flavors[@]}"; do prepare_app "$flavor"; done
  echo "Checked the APKs of: ${flavors[*]}"
  for flavor in "${flavors[@]}"; do publish_release "$work/$flavor.json" "${app_ids[$flavor]}"; done
}

cli() {
  local flavor file mime
  for flavor in bitblik bitway bittwint veksli; do
    for mime in application/gzip application/vnd.debian.binary-package; do
      file="$dist/files/$flavor-cli-linux-x64.tar.gz"
      [[ $mime == application/gzip ]] || file="${file%.tar.gz}.deb"
      [[ -f "$file" ]] || die "$file is missing; build it with tool/release.sh"
      jq -nc --arg file "$file" --arg mime "$mime" --arg variant "$flavor" \
        '{file: $file, mime: $mime, platforms: ["linux-x86_64"], variant: $variant}' >> "$work/assets.jsonl"
    done
  done
  publish_assets app.bitblik.cli "BitBlik CLI" \
    "Command line programs for BitBlik, BitWay, BitTwint and veks.li"
}

# Adds a built image to the container under the given tags, and its platforms
# to assets.jsonl. VARIANT may be empty.
add_image() { # CONTAINER IMAGE VARIANT TAG...
  local container="$1" image="$dist/images/$2" variant="$3" first="$4" root
  shift 3
  [[ -f "$image/index.json" ]] || die "$image is missing; build it with tool/release.sh"
  mkdir -p "$work/layout/blobs/sha256"
  cp "$image/oci-layout" "$work/layout/"
  cp -lf "$image"/blobs/sha256/* "$work/layout/blobs/sha256/"
  jq -c '.manifests[] as $image | $ARGS.positional[] as $tag
    | $image | {mediaType, digest, size, annotations: {"org.opencontainers.image.ref.name": $tag}}' \
    "$image/index.json" --args "$@" >> "$work/tags.jsonl"
  root="$(jq -er '.manifests | if length == 1 then .[0].digest else error("not one image") end' "$image/index.json")"
  root="$work/layout/blobs/sha256/${root#sha256:}"
  # An image for one platform has no list of platforms; its config names it.
  if ! jq -e .manifests "$root" >/dev/null; then
    jq -c --slurpfile config "$work/layout/blobs/sha256/$(jq -r '.config.digest | ltrimstr("sha256:")' "$root")" \
      --arg digest "sha256:$(basename "$root")" \
      '{manifests: [{digest: $digest, platform: ($config[0] | {os, architecture})}]}' "$root" > "$work/root.json"
    root="$work/root.json"
  fi
  jq -c --arg name "$container-$first" --arg variant "$variant" --arg blobs "$work/layout/blobs/sha256" '
    {amd64: "linux-x86_64", arm64: "linux-aarch64"} as $platforms
    | .manifests[] | select(.platform.os == "linux" and $platforms[.platform.architecture])
    | {
        file: "\($blobs)/\(.digest | ltrimstr("sha256:"))",
        filename: "\($name)-linux-\(.platform.architecture).manifest.json",
        mime: "application/vnd.oci.image.manifest.v1+json",
        platforms: [$platforms[.platform.architecture]]
      } + if $variant == "" then {} else {variant: $variant} end' "$root" >> "$work/assets.jsonl"
  [[ -s "$work/assets.jsonl" ]] || die "$image is not an image for linux"
  printf '%s\n' "docker pull $gateway/$npub/$container:$first" >> "$work/pull"
  jq -r --arg image "$container/manifests/$first" '"\($image) \(.manifests[0].digest)"' "$image/index.json" >> "$work/images"
}

# Asks the gateway for every published image, as Docker would.
check_images() {
  local image digest try
  while read -r image digest; do
    for try in 1 2 3 4; do
      if [[ "$(curl -fsSL --max-time 20 -H 'Accept: application/vnd.oci.image.index.v1+json' \
        -H 'Accept: application/vnd.oci.image.manifest.v1+json' \
        "https://$gateway/v2/$npub/$image" 2>/dev/null | sha256sum)" == "${digest#sha256:} "* ]]; then
        echo "  $gateway/$npub/${image/\/manifests\//:}: ok"
        continue 2
      fi
      ((try == 4)) || sleep "${NOSTR_RELEASE_RETRY_SECONDS:-5}"
    done
    echo "Warning: $gateway does not serve ${image/\/manifests\//:} as published; docker pull will fail" >&2
  done < "$work/images"
}

publish_container() { # NAME TITLE SUMMARY
  jq -s '{schemaVersion: 2, mediaType: "application/vnd.oci.image.index.v1+json", manifests: .}' \
    "$work/tags.jsonl" > "$work/layout/index.json"
  echo "Publishing container $1"
  run_ngit "$work/container.json" container publish "$1" --layout "$work/layout" --no-manifest \
    --title "$2" --description "$3" --source "$source_url" "${container_relays[@]}" "${server_args[@]}"
  $dry_run || check_images
  { printf '\n## Docker\n\n```\n'; cat "$work/pull"; printf '```\n'; } >> "$work/notes.md"
}

tags=("$version")
[[ $channel != main ]] || tags+=(latest)
case "$part" in
  apps) apps ;;
  cli) cli ;;
  web)
    text="Web app for BitBlik, BitWay, BitTwint and veks.li, as a Docker image"
    for flavor in "${flavors[@]}"; do
      tags=("$version-$flavor")
      [[ $channel != main ]] || tags+=("$flavor")
      add_image app-web "app-web-$flavor" "$flavor" "${tags[@]}"
    done
    publish_container app-web "BitBlik web app" "$text"
    publish_assets app.bitblik.web "BitBlik web app" "$text"
    ;;
  coordinator)
    text="Server that runs BitBlik offers, as a Docker image"
    add_image coordinator coordinator "" "${tags[@]}"
    publish_container coordinator "BitBlik coordinator" "$text"
    publish_assets app.bitblik.coordinator "BitBlik coordinator" "$text"
    ;;
  bot)
    add_image telegram-bot telegram-bot "" "${tags[@]}"
    publish_container telegram-bot "BitBlik Telegram bot" "Announces new BitBlik offers in Telegram"
    ;;
  dashboard)
    add_image coordinator-dashboard coordinator-dashboard "" "${tags[@]}"
    publish_container coordinator-dashboard "BitBlik coordinator dashboard" "Statistics of a BitBlik coordinator"
    ;;
esac
if $dry_run; then echo "Dry run: nothing was published."; fi
