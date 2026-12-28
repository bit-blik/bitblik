# Release process

- increase app version in `pubspec.yaml` and matching CLI version in
  `../cli/pubspec.yaml` plus `../cli/lib/src/version.dart` (exclude app `+build`
  suffix from CLI version)
- update changelog.md with the new version and all changes since last release

## iOS

- pushing the version tag runs `build_ios` in `release.yml`
  (`.github/workflows/ios-build.yml`), which builds the signed IPA and uploads
  it to App Store Connect (what Transporter does). The IPA is also kept for 14
  days as the workflow artifact `ios-bitblik-ipa`; if the upload step fails,
  download it (`gh run download <run-id> -R bit-blik/bitblik -n
  ios-bitblik-ipa`) and send it with Transporter
- fallback without CI: in macos do `flutter build ipa -t lib/main_bitblik.dart`
  and submit using Transporter or Xcode

- submit new version for review in app store connect

- `curl -X GET  https://api.altstore.io/adps/<apd-id>` (get the APD id from app store connect -> iOS History)

- fetch the package from the json field `downloadURL`

- unzip it into bitblik.app web html root / ios/<version-number>

- make sure files in /ios/<version-number>/ are readable by everyone (chmod 644) and that directory is executable (chmod 755)!!!

- add version to https://bitblik.app/.well-known/sources/alt-store-source.json (not the one in git, but in the VPS /ios/...)

### iOS CI setup (one time)

CI signs manually with a distribution certificate and an App Store profile;
no App Store Connect API key needed. Until the secrets below exist,
`build_ios` is skipped with a warning and the other release jobs are
unaffected.

What to get from whoever administers the Apple Developer team:

1. **`.p12` of an Apple Distribution certificate, private key included**, and
   its password. In Keychain Access: expand the certificate, select it
   together with its key, Export. A Development certificate will not do.
2. **App Store provisioning profile for `app.bitblik`** (Distribution → App
   Store Connect), generated with that same certificate. The App ID must have
   the Associated Domains and NFC Tag Reading capabilities, matching
   `ios/Runner/Runner.entitlements`. Same again for `app.bittwint` if needed.

For the upload (the Transporter step): the Apple ID you sign in to App Store
Connect with (Developer role or higher on the team), plus an app-specific
password for it, made at https://account.apple.com (Sign-In and Security →
App-Specific Passwords), since CI cannot answer a two-factor prompt. Tag
releases upload when both are set; a manual `ios-build.yml` run uploads only
with `upload=true`. Revoking that app-specific password on account.apple.com
cuts CI off without touching your normal login.

Validate the files and store them as secrets in the `appstore` GitHub
environment (needs an authenticated `gh` with admin rights on the repository, e.g. `GH_TOKEN="$(gh auth token --user bit-blik)"` and `--repo bit-blik/bitblik`;
runs on Linux). Every mismatch is reported before anything is stored: wrong
password, missing key, development cert, wrong bundle id, a profile that does
not embed the certificate, missing capabilities, expiry.

```bash
cd packages/app
tool/ios_ci_secrets.sh --p12 dist.p12 --profile bitblik_AppStore.mobileprovision --check-only
tool/ios_ci_secrets.sh --p12 dist.p12 --profile bitblik_AppStore.mobileprovision
tool/ios_ci_secrets.sh --apple-id you@example.com      # upload credentials
# optional second flavor:
tool/ios_ci_secrets.sh --flavor bittwint --profile bittwint_AppStore.mobileprovision
```

Secrets it sets: `IOS_DIST_CERT_P12_BASE64`, `IOS_DIST_CERT_PASSWORD`,
`IOS_PROFILE_BITBLIK_BASE64` (`IOS_PROFILE_BITTWINT_BASE64`), and with
`--apple-id` also `APPLE_ID`, `APPLE_APP_SPECIFIC_PASSWORD`. Then, in Settings → Environments → `appstore`,
limit deployment branches and tags to `main` and `v*`, so other branches
cannot read the secrets. Do not add required reviewers: the workflow uses the
environment in two jobs, so each run would ask for approval twice.

Test without tagging (signs and builds, no upload unless `upload=true`;
runs only from `main` because of the environment rule):

```bash
gh workflow run ios-build.yml -R bit-blik/bitblik -f flavor=bitblik
```

If hosted arm64 macOS runners are stuck in the queue ("The job was not
acquired by Runner of type hosted"), run it on the Intel image instead; it is
slower and only a stopgap until App Store Connect needs an Xcode newer than
macOS 15 can run:

```bash
gh workflow run ios-build.yml -R bit-blik/bitblik -f flavor=bitblik -f runner=macos-15-intel -f upload=true
```

How the CI signing works: `tool/ios_ci_signing.sh` imports the `.p12` into a
temporary keychain, installs the profile, and writes the gitignored
`ios/Flutter/Signing.xcconfig`, which `Release.xcconfig` includes optionally.
Signing settings therefore reach only the Runner target, and local Xcode
builds, where the file is absent, keep automatic signing.

Upkeep: the certificate is valid for one year and the profile expires with it.
When either is renewed, or a capability is added to the App ID, rerun
`tool/ios_ci_secrets.sh` with the new files. Each upload needs a build number
(`+NNNN` in `pubspec.yaml`) that App Store Connect has not seen yet. If
`APPLE_ID` belongs to several App Store Connect teams and the upload asks for
a provider, set the repository variable `IOS_ASC_PROVIDER` to the team's
provider short name.

## Android

- push new tag to github with the version number
- wait for github action to build the apk and upload it to the releases page
- adjust github release changelog/what's new
- publish to Zapstore and the nostr repository, see [nostr releases](#nostr-releases)

## Web

- Docker image uses `packages/app/Dockerfile`; root-hosted deployments keep
  default `WEB_BASE_HREF=/`.

## nostr releases

`tool/nostr_release.sh`, in the repository root, publishes what a finished GitHub
release contains. It builds nothing.

| Command | Publishes |
| --- | --- |
| `tool/nostr_release.sh apps 0.12.0` | the Android apps of all four flavors, to Zapstore and the nostr repository |
| `tool/nostr_release.sh web 0.12.0` | the web app Docker images of all four flavors |
| `tool/nostr_release.sh coordinator 0.14.0` | the coordinator Docker image |

Add flavors to publish only those: `tool/nostr_release.sh apps 0.12.0 bitway veksli`.
Add `--dry-run` to download and check everything and see what would be published.

It needs [`ngit`](https://ngit.dev) 3.3 or newer, `jq` and `curl`, plus
[`zsp`](https://github.com/zapstore/zsp) for the apps and `skopeo` or Docker for
the images. Fetch the release tag first: `git fetch origin tag v0.12.0`.

**Signing.** By default ngit signs with the account it has saved for the project
key; add it once with `ngit account login`. Otherwise pass `--nsec-file` or
`--nbunksec-file` with a file only you can read. Any other key is refused.

**Apps.** Before anything is published, every APK must have the right package,
version and signing certificate. The release links to the APK on GitHub. Do not
also run `zsp publish` for the same version: the two would replace each other.

**Images.** The files go to the servers in `BLOSSOM_SERVERS` (space separated;
the default is in the script). Each server has its own size limit, and the
largest coordinator file is over 100 MB. The result says how many files each
server took; one full copy is enough. Users then run, for example:

```bash
docker pull ncontainer.io/npub1k3g092rlzvn7nftz3jte9pkx63zp705nh78r6hjpjm55fjg7r2cqx8stj3/coordinator:0.14.0
docker pull ncontainer.io/npub1k3g092rlzvn7nftz3jte9pkx63zp705nh78r6hjpjm55fjg7r2cqx8stj3/app-web:0.12.0-bitblik
```

`coordinator:latest` and `app-web:<flavor>` follow the newest published version.
A pre-release such as `0.15.0-rc1` does not move them and goes to the `beta`
channel.

If a run fails halfway, run the same command again. A release that is already on
nostr is left as it is.

Tests: `python3 -m unittest discover -s tool -p 'test_*.py'`

## nsite

Publish Flutter web build to existing nsite root under `/app/`. Script builds
same `packages/app/Dockerfile` artifact as web image, with `WEB_BASE_HREF=/app/`.

### One-time setup

1. Install [`nsyte`](https://nsite.run/), `nak`, `jq`, and `sha256sum`, and
   ensure the Docker daemon runs.
2. Create a restricted NIP-46 CI credential with `nsyte ci`.
3. Store resulting `nbunksec` in secret manager as `NSITE_SECRET`. Never
   commit an `nsec`, hex private key, or `nbunksec`.

### Preview release

Run from repository root. The script checks the signing identity before
building the Docker artifact. Dry run does not upload blobs or publish site
manifests (a remote signer may exchange NIP-46 messages).

```bash
packages/app/tool/publish_nsite.sh --flavor bitblik --dry-run --prompt-secret
```

### Publish release

```bash
NSITE_SECRET='nbunksec1...' \
  packages/app/tool/publish_nsite.sh --flavor bitblik
```

### Flavors and target site

Use `--flavor bitblik`, `bitway`, `bittwint`, or `veksli`. Script reads current
manifest to skip files whose SHA-256 hash is unchanged, then `nsyte put` updates
only changed `/app` paths. BitBlik and BitWay pubkeys come from app config.
For another target, set `NSITE_PUBKEY` or pass `--pubkey`. Use credential
belonging to target flavor's existing nsite identity.

`--flavor` selects the build and expected site identity; it cannot make a
BitBlik signing key publish to BitWay. The script now checks the credential's
resolved pubkey against the target before any build or upload, including in
dry-run mode. A mismatch aborts with the expected and actual public keys.
`--prompt-secret` reads the credential once and reuses it throughout the run.

To publish BitWay from `packages/app`, enter the credential for the BitWay
npub shown in `lib/src/config/build_flavor.dart`:

```bash
tool/publish_nsite.sh --flavor bitway --prompt-secret
```

If an older script was run with the wrong key, it may have uploaded that
flavor to the signing key's site while the intended site stayed unchanged.
Republish each affected flavor with its own matching credential.

### Root-site safety

Script calls `nsyte put` once per Docker artifact file under `/app/*`. Each
call updates only that existing root-manifest path; all other path tags remain
verbatim. Existing landing-page paths, including `/index.html`, `/404.html`,
`/ios/*`, and root assets, are never downloaded, staged, changed, or deleted.
Updates use strictly increasing timestamps so every sequential root manifest
replaces its predecessor deterministically.

Set `NSITE_RELAYS` or `NSITE_SERVERS` for comma-separated infrastructure
overrides. Default servers match current BitBlik root-manifest server hints;
do not narrow this list unless full-root download succeeds. See all options:

```bash
packages/app/tool/publish_nsite.sh --help
```

## post on Nostr
