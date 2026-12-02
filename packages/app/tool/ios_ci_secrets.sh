#!/usr/bin/env bash
# Validate an Apple Distribution .p12 + App Store profile and store them as
# GitHub Actions secrets for .github/workflows/ios-build.yml.
#
# Runs on Linux or macOS; needs openssl, python3, base64 and an authenticated
# `gh` with admin rights on the repository.
#
#   tool/ios_ci_secrets.sh --p12 dist.p12 --profile bitblik_AppStore.mobileprovision
#   tool/ios_ci_secrets.sh --profile bittwint_AppStore.mobileprovision --flavor bittwint
#   tool/ios_ci_secrets.sh --apple-id you@example.com      # upload credentials only
#
# Options:
#   --p12 FILE         Apple Distribution certificate with private key
#   --profile FILE     App Store provisioning profile for --flavor
#   --flavor NAME      bitblik (default) or bittwint
#   --apple-id EMAIL   also store App Store Connect upload credentials; the
#                      app-specific password is prompted for
#   --env NAME         GitHub environment for the secrets (default: appstore)
#   --repo OWNER/NAME  target repository (default: current gh repo)
#   --check-only       validate, set nothing
#
# Secrets are read from stdin by `gh`, never passed on a command line.
set -euo pipefail

app_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
p12=""
profile=""
flavor="bitblik"
apple_id=""
environment="appstore"
repo=""
check_only=false

usage() { sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }
die() { echo "error: $*" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    --p12) p12="$2"; shift 2 ;;
    --profile) profile="$2"; shift 2 ;;
    --flavor) flavor="$2"; shift 2 ;;
    --apple-id) apple_id="$2"; shift 2 ;;
    --env) environment="$2"; shift 2 ;;
    --repo) repo="$2"; shift 2 ;;
    --check-only) check_only=true; shift ;;
    -h|--help) usage 0 ;;
    *) echo "unknown option: $1" >&2; usage 2 ;;
  esac
done

case "$flavor" in
  bitblik) bundle_id="app.bitblik"; profile_secret="IOS_PROFILE_BITBLIK_BASE64" ;;
  bittwint) bundle_id="app.bittwint"; profile_secret="IOS_PROFILE_BITTWINT_BASE64" ;;
  *) die "unknown flavor '$flavor' (bitblik or bittwint)" ;;
esac

[ -n "$p12$profile$apple_id" ] || usage 2
[ -z "$p12" ] || [ -f "$p12" ] || die "no such file: $p12"
[ -z "$profile" ] || [ -f "$profile" ] || die "no such file: $profile"

gh_repo=()
[ -z "$repo" ] || gh_repo=(--repo "$repo")

b64() { base64 < "$1" | tr -d '\n'; }

# OpenSSL 3 needs -legacy for .p12 files exported by Keychain Access (RC2/3DES).
pkcs12() {
  local out
  if out="$(openssl pkcs12 -in "$p12" -passin env:P12_PASSWORD "$@" 2>/dev/null)"; then
    printf '%s' "$out"
  else
    openssl pkcs12 -legacy -in "$p12" -passin env:P12_PASSWORD "$@" 2>/dev/null
  fi
}

cert_sha1=""
if [ -n "$p12" ]; then
  read -r -s -p "Password of $(basename "$p12") (empty if none): " P12_PASSWORD
  echo
  export P12_PASSWORD

  cert_pem="$(pkcs12 -nokeys -clcerts)" \
    || die "cannot open $p12: wrong password or not a PKCS#12 file"
  pkcs12 -nocerts -nodes | grep -q 'PRIVATE KEY' \
    || die "$p12 has no private key; ask for an export of the certificate *with* its key (Keychain Access: expand the certificate, select both, Export)"

  subject="$(openssl x509 -noout -subject -nameopt multiline <<< "$cert_pem" \
    | sed -n 's/^ *commonName *= *//p')"
  end_date="$(openssl x509 -noout -enddate <<< "$cert_pem" | cut -d= -f2)"
  cert_sha1="$(openssl x509 -noout -fingerprint -sha1 <<< "$cert_pem" \
    | cut -d= -f2 | tr -d ':')"
  echo "certificate: $subject"
  echo "expires:     $end_date"
  echo "sha1:        $cert_sha1"
  case "$subject" in
    "Apple Distribution"*|"iPhone Distribution"*) ;;
    *) die "'$subject' is not a distribution certificate; App Store builds need Apple Distribution" ;;
  esac
  openssl x509 -noout -checkend 0 <<< "$cert_pem" > /dev/null \
    || die "certificate has expired"
fi

if [ -n "$profile" ]; then
  check_args=(--bundle-id "$bundle_id" --entitlements "$app_dir/ios/Runner/Runner.entitlements")
  [ -z "$cert_sha1" ] || check_args+=(--cert-sha1 "$cert_sha1")
  python3 "$app_dir/tool/ios_profile_check.py" "$profile" "${check_args[@]}"
  [ -n "$cert_sha1" ] \
    || echo "note: pass --p12 too to verify the profile embeds that certificate"
fi

app_password=""
if [ -n "$apple_id" ]; then
  echo "Create an app-specific password at https://account.apple.com (Sign-In and Security)."
  read -r -s -p "App-specific password for $apple_id: " app_password
  echo
  [[ "$app_password" =~ ^[a-z]{4}-[a-z]{4}-[a-z]{4}-[a-z]{4}$ ]] \
    || echo "warning: app-specific passwords look like abcd-efgh-ijkl-mnop; continuing"
fi

if $check_only; then
  echo "check passed; nothing stored (--check-only)"
  exit 0
fi

command -v gh > /dev/null || die "gh CLI not found"
repo_name="${repo:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}"

# Environment secrets need the environment to exist; PUT is idempotent and
# leaves existing protection rules alone when sent without a body.
if ! gh api "repos/$repo_name/environments/$environment" > /dev/null 2>&1; then
  gh api -X PUT "repos/$repo_name/environments/$environment" > /dev/null
  echo "created environment '$environment' in $repo_name"
fi

set_secret() {
  gh secret set "$1" --env "$environment" "${gh_repo[@]}" > /dev/null
  echo "set $1 ($environment)"
}

if [ -n "$p12" ]; then
  b64 "$p12" | set_secret IOS_DIST_CERT_P12_BASE64
  printf '%s' "$P12_PASSWORD" | set_secret IOS_DIST_CERT_PASSWORD
fi
if [ -n "$profile" ]; then
  b64 "$profile" | set_secret "$profile_secret"
fi
if [ -n "$apple_id" ]; then
  printf '%s' "$apple_id" | set_secret APPLE_ID
  printf '%s' "$app_password" | set_secret APPLE_APP_SPECIFIC_PASSWORD
fi

echo
echo "Done. Test with: gh workflow run ios-build.yml -f flavor=$flavor"
