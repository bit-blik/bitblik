# Release process

The coordinator has its own version and its own releases, independent of the
app.

1. Increase the version in `pubspec.yaml`.
2. Add an entry for it to `CHANGELOG.md`. It becomes the text of the release.
3. Merge to `main`, tag that commit, then test, build and publish it:

   ```bash
   git tag coordinator-v0.14.0
   tool/release.sh coordinator 0.14.0             # shows what would be published
   tool/release.sh coordinator 0.14.0 --publish
   git push nostr coordinator-v0.14.0
   ```

This publishes one release with the images `coordinator` and
`coordinator-dashboard` to nostr, with the tags `0.14.0` and `latest`. Setup and
details are in [nostr releases](../app/RELEASE.md#nostr-releases).

## GitHub

Pushing the tag to GitHub as well still starts
`.github/workflows/coordinator-release.yml`, which runs the coordinator's tests,
publishes its image there and creates the GitHub release. It stops before
publishing anything if the tag does not match `pubspec.yaml`, the changelog has no
entry, or a test fails.

| Image tag of `ghcr.io/bit-blik/coordinator` | Points to |
| --- | --- |
| `0.14.0` | this release |
| `0.14` | the newest 0.14 release |
| `latest` | the newest release |
| `main` | the newest commit on `main`, not released |

## Versions

For a pre-release, use a version such as `0.15.0-rc1` in `pubspec.yaml` and the
tag. It gets only its own image tag, and the changelog entry of `0.15.0`.

Image tags up to `0.10.1` carry the version of the app they were released with,
not of the coordinator.

App releases (`v0.12.0`) are described in [`../app/RELEASE.md`](../app/RELEASE.md).
