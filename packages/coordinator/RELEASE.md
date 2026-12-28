# Release process

The coordinator has its own version and its own releases, independent of the
app.

1. Increase the version in `pubspec.yaml`.
2. Add an entry for it to `CHANGELOG.md`. It becomes the text of the release.
3. Merge to `main`, then push a tag on that commit:

   ```bash
   git tag coordinator-v0.14.0
   git push origin coordinator-v0.14.0
   ```

`.github/workflows/coordinator-release.yml` then runs the tests, publishes the
Docker image and creates the GitHub release. It stops before publishing anything
if the tag does not match `pubspec.yaml`, the changelog has no entry, or a test
fails.

| Image tag of `ghcr.io/bit-blik/coordinator` | Points to |
| --- | --- |
| `0.14.0` | this release |
| `0.14` | the newest 0.14 release |
| `latest` | the newest release |
| `main` | the newest commit on `main`, not released |

For a pre-release, use a version such as `0.15.0-rc1` in `pubspec.yaml` and the
tag. It gets only its own image tag, and the changelog entry of `0.15.0`.

Image tags up to `0.10.1` carry the version of the app they were released with,
not of the coordinator.

To publish the image to nostr as well, run `tool/nostr_release.sh coordinator 0.14.0`
in the repository root once the GitHub release exists. See
[nostr releases](../app/RELEASE.md#nostr-releases).

App releases (`v0.12.0`) are described in [`../app/RELEASE.md`](../app/RELEASE.md).
