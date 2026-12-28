#!/usr/bin/env bash
# Tests and builds a tagged release on this computer, then publishes it to
# nostr. See packages/app/RELEASE.md.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: tool/release.sh TARGET VERSION [PART...] [options]

  app VERSION [apps] [cli] [web] [bot]        tag vVERSION
  coordinator VERSION [coordinator] [dashboard]  tag coordinator-vVERSION

Without PART, all parts of the target are built. Without --publish, nothing
leaves this computer. Finished parts are kept in dist/ and not built again.

  --publish             publish to nostr after building
  --skip-tests          do not run tool/ci.sh first
  -h, --help            show help

Other options are passed on, see tool/nostr_release.sh --help.

The apps need the Android signing key, either as the file named in
ANDROID_KEY_PROPERTIES (default ~/.config/bitblik/key.properties) or as the
KEYSTORE variables that packages/app/android/app/build.gradle.kts reads.
EOF
}

die() { echo "Error: $*" >&2; exit 1; }

flavors=(bitblik bitway bittwint veksli)
publish=false
tests=true
args=()
options=()
while (($#)); do
  case "$1" in
    --publish) publish=true; shift ;;
    --skip-tests) tests=false; shift ;;
    -h | --help) usage; exit 0 ;;
    --nsec-file | --nbunksec-file) options+=("$1" "$(realpath "${2:?$1 needs a path}")"); shift 2 ;;
    -*) options+=("$1"); shift ;;
    *) args+=("$1"); shift ;;
  esac
done
((${#args[@]} >= 2)) || { usage >&2; exit 2; }
target="${args[0]}"
version="${args[1]#v}"
parts=("${args[@]:2}")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] || die "'$version' is not a version"
case "$target" in
  app) tag="v$version"; all=(apps cli web bot) ;;
  coordinator) tag="coordinator-v$version"; all=(coordinator dashboard) ;;
  *) usage >&2; die "unknown target '$target'" ;;
esac
((${#parts[@]})) || parts=("${all[@]}")
for part in "${parts[@]}"; do
  [[ " ${all[*]} " == *" $part "* ]] || die "'$part' is not a part of $target"
done
needs() { [[ " ${parts[*]} " == *" $1 "* ]]; }

cd "$(dirname "${BASH_SOURCE[0]}")/.."
repo="$PWD"
commit="$(git rev-parse -q --verify "refs/tags/$tag^{commit}")" || die "git tag $tag not found"

pubspec_version() { git show "$commit:packages/$1/pubspec.yaml" | sed -nE 's/^version:[[:space:]]*([^+[:space:]]+).*/\1/p' | head -n1; }
if [[ $target == app ]]; then
  [[ "$(pubspec_version app)" == "$version" ]] || die "packages/app/pubspec.yaml has another version at $tag"
  [[ "$(pubspec_version cli)" == "$version" ]] || die "packages/cli/pubspec.yaml has another version at $tag"
  [[ "$(git show "$commit:packages/cli/lib/src/version.dart")" == *"const cliVersion = '$version';"* ]] ||
    die "packages/cli/lib/src/version.dart has another version at $tag"
else
  [[ "$(pubspec_version coordinator)" == "$version" ]] || die "packages/coordinator/pubspec.yaml has another version at $tag"
fi

for tool in flutter jq ngit; do
  command -v "$tool" >/dev/null || die "$tool is required"
done
key_properties="${ANDROID_KEY_PROPERTIES:-$HOME/.config/bitblik/key.properties}"
if needs apps && [[ -z "${KEYSTORE:-}" && ! -f "$key_properties" ]]; then
  die "no Android signing key: $key_properties does not exist and KEYSTORE is not set"
fi
if needs web || needs bot || [[ $target == coordinator ]]; then
  docker buildx version >/dev/null 2>&1 || die "Docker with buildx is required"
fi

dist="$repo/dist/$tag"
source="$dist/source"
files="$dist/files"
images="$dist/images"
mkdir -p "$files" "$images"
available=$(($(df --output=avail -k "$dist" | tail -n1) / 1024 / 1024))
((available >= 25)) || echo "Warning: only $available GB free; a full release can need 25 GB"

# A clean checkout, so that nothing uncommitted ends up in a release.
if [[ ! -d "$source" ]]; then
  git clone -q --shared --no-checkout "$repo" "$source.new"
  git -C "$source.new" checkout -q --detach "$commit"
  mv "$source.new" "$source"
fi
[[ "$(git -C "$source" rev-parse HEAD)" == "$commit" ]] || die "$tag has moved since $dist was built; delete that folder"

if $tests && [[ ! -f "$dist/tested" ]]; then
  "$repo/tool/ci.sh" "$source"
  touch "$dist/tested"
fi

build_apps() {
  local flavor abi apk missing
  for flavor in "${flavors[@]}"; do
    missing=false
    for abi in arm64-v8a armeabi-v7a x86_64; do
      [[ -f "$files/$flavor-app-android-$abi.apk" ]] || missing=true
    done
    $missing || continue
    echo "Building the $flavor app"
    if [[ -z "${KEYSTORE:-}" ]]; then ln -sfn "$(realpath "$key_properties")" "$source/packages/app/android/key.properties"; fi
    (
      cd "$source/packages/app"
      flutter pub get >/dev/null
      flutter build apk --split-per-abi --release --flavor "$flavor" -t "lib/main_$flavor.dart"
    )
    for abi in arm64-v8a armeabi-v7a x86_64; do
      # The folder differs between Flutter versions.
      apk="$(find "$source/packages/app/build/app/outputs" -name "app-$flavor-$abi-release.apk" -print -quit)"
      [[ -n "$apk" ]] || die "no $abi APK was built for $flavor"
      cp "$apk" "$files/$flavor-app-android-$abi.apk.new"
      mv "$files/$flavor-app-android-$abi.apk.new" "$files/$flavor-app-android-$abi.apk"
    done
  done
}

build_cli() {
  local flavor bundle deb archive package
  for flavor in "${flavors[@]}"; do
    archive="$files/$flavor-cli-linux-x64.tar.gz"
    package="$files/$flavor-cli-linux-x64.deb"
    [[ ! -f "$archive" || ! -f "$package" ]] || continue
    echo "Building the $flavor CLI"
    (
      cd "$source/packages/cli"
      flutter pub get >/dev/null
      dart build cli -t "bin/$flavor.dart" -o "build/cli-$flavor"
    )
    bundle="$source/packages/cli/build/cli-$flavor/bundle"
    # The standalone program looks for the flows beside itself.
    mkdir -p "$bundle/bin/flows"
    cp "$source"/packages/core/lib/flows/*.yml "$bundle/bin/flows/"
    tar -czf "$archive.new" --owner=0 --group=0 -C "$bundle" .
    mv "$archive.new" "$archive"

    deb="$source/packages/cli/build/deb-$flavor"
    rm -rf "$deb"
    mkdir -p "$deb/DEBIAN" "$deb/usr/lib/$flavor" "$deb/usr/bin"
    cp -R "$bundle/." "$deb/usr/lib/$flavor/"
    ln -s "../lib/$flavor/bin/$flavor" "$deb/usr/bin/$flavor"
    cat > "$deb/DEBIAN/control" <<EOF
Package: $flavor
Version: ${version/-/\~}
Section: utils
Priority: optional
Architecture: amd64
Maintainer: bitblik <noreply@github.com>
Depends: libc6 (>= 2.27)
Description: BitBlik $flavor command line interface
EOF
    dpkg-deb --root-owner-group --build "$deb" "$package.new" >/dev/null
    mv "$package.new" "$package"
  done
}

builder=bitblik-release
build_image() { # NAME PLATFORMS CONTEXT DOCKERFILE [BUILD_ARG...]
  local name="$1" platforms="$2" context="$3" dockerfile="$4" build_args=() arg
  shift 4
  [[ ! -d "$images/$name" ]] || return 0
  if ! docker buildx inspect "$builder" >/dev/null 2>&1; then
    # By default the cache is emptied while the disk is fairly full, and then
    # every image downloads the large Flutter image again.
    printf '[worker.oci]\n  gc = true\n  reservedSpace = "20GB"\n  maxUsedSpace = "20GB"\n  minFreeSpace = "5GB"\n' \
      > "$dist/buildkitd.toml"
    docker buildx create --name "$builder" --driver docker-container \
      --buildkitd-config "$dist/buildkitd.toml" >/dev/null
  fi
  for arg in "$@"; do build_args+=(--build-arg "$arg"); done
  echo "Building the image $name"
  rm -rf "$images/$name.new"
  docker buildx build --builder "$builder" --platform "$platforms" --provenance=false \
    --label "org.opencontainers.image.version=$version" \
    --label "org.opencontainers.image.revision=$commit" \
    "${build_args[@]}" -f "$dockerfile" --output "type=oci,tar=false,dest=$images/$name.new" "$context"
  mv "$images/$name.new" "$images/$name"
}

for part in "${parts[@]}"; do
  case "$part" in
    apps) build_apps ;;
    cli) build_cli ;;
    web)
      for flavor in "${flavors[@]}"; do
        build_image "app-web-$flavor" linux/amd64,linux/arm64 "$source" "$source/packages/app/Dockerfile" \
          "APP_FLAVOR=$flavor" "FLUTTER_TARGET=lib/main_$flavor.dart" BUILD_MODE=release
      done
      ;;
    bot) build_image telegram-bot linux/amd64 "$source" "$source/packages/telegram_bot/Dockerfile" ;;
    coordinator)
      build_image coordinator linux/amd64 "$source" "$source/packages/coordinator/Dockerfile" "APP_VERSION=$version"
      ;;
    dashboard)
      mkdir -p "$source/packages/coordinator/dashboard/flows"
      cp "$source"/packages/core/lib/flows/*.yml "$source/packages/coordinator/dashboard/flows/"
      build_image coordinator-dashboard linux/amd64 "$source/packages/coordinator/dashboard" \
        "$source/packages/coordinator/dashboard/Dockerfile"
      ;;
  esac
done

echo "Built in $dist"
$publish || options+=(--dry-run)
for part in "${parts[@]}"; do
  "$repo/tool/nostr_release.sh" "$part" "$version" "${options[@]}"
done
if ! $publish; then echo "Add --publish to publish it."; fi
