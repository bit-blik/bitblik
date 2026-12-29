"""Offline checks for release.sh and nostr_release.sh, with stubs instead of
Flutter, Docker and ngit.

Run with: python3 -m unittest discover -s tool -p 'test_*.py'
"""

import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

TOOL = Path(__file__).resolve().parent
CERTIFICATE = "c83910578a7ba420432543f53590baab76405c57a2a9ac535fcdf01e35f94e88"
APPS = {"bitblik": "app.bitblik", "bitway": "me.bitway",
        "bittwint": "app.bittwint", "veksli": "li.veks"}
GIT = ["git", "-c", "user.name=t", "-c", "user.email=t@example.com",
       "-c", "commit.gpgsign=false", "-c", "tag.gpgsign=false"]

STUB = r'''#!/usr/bin/env -S python3 -IS
import hashlib, json, os, pathlib, sys
name, args = pathlib.Path(sys.argv[0]).name, sys.argv[1:]
def value(flag): return args[args.index(flag) + 1]
def fail(message):
    print(json.dumps({'error': {'message': message}})); sys.exit(1)
call = {'name': name, 'args': args, 'cwd': os.getcwd()}
if '--manifest' in args:
    call['manifest'] = json.load(open(value('--manifest')))
    call['notes'] = open(value('--notes-file')).read()
    for asset in call['manifest']['assets']:
        if os.path.isabs(asset['file']) or not os.path.exists(asset['file']): fail('path must be repository-relative')
if '--layout' in args:
    layout = pathlib.Path(value('--layout'))
    call['tags'] = [m['annotations']['org.opencontainers.image.ref.name']
                    for m in json.loads((layout / 'index.json').read_text())['manifests']]
with open(os.environ['TEST_CALLS'], 'a') as log: log.write(json.dumps(call) + '\n')
if name == 'flutter' and args[0] == 'build':
    flavor = value('--flavor')
    out = pathlib.Path('build/app/outputs/flutter-apk'); out.mkdir(parents=True, exist_ok=True)
    for abi in ('arm64-v8a', 'armeabi-v7a', 'x86_64'):
        (out / f'app-{flavor}-{abi}-release.apk').write_text(f'{flavor} {abi}')
elif name == 'dart' and args[0] == 'build':
    out = pathlib.Path(value('-o')) / 'bundle/bin'; out.mkdir(parents=True, exist_ok=True)
    (out / pathlib.Path(value('-t')).stem).write_text('program')
elif name == 'docker' and args[:2] == ['buildx', 'build']:
    out = pathlib.Path(value('--output').split('dest=')[1]); blobs = out / 'blobs/sha256'
    blobs.mkdir(parents=True)
    platforms = [p.split('/') for p in value('--platform').split(',')]
    tag = str(abs(hash(str(args))))
    def blob(name, content):
        text = json.dumps({**content, 'name': name}); digest = hashlib.sha256(text.encode()).hexdigest()
        (blobs / digest).write_text(text); return 'sha256:' + digest
    manifests = [{'digest': blob(tag + arch, {'config': {'digest': blob(tag + arch + 'c', {'os': system, 'architecture': arch})}}),
                  'platform': {'os': system, 'architecture': arch}} for system, arch in platforms]
    root = manifests[0]['digest'] if len(manifests) == 1 else blob(tag, {'manifests': manifests})
    (out / 'oci-layout').write_text('{}')
    (out / 'index.json').write_text(json.dumps({'manifests': [{'mediaType': 'm', 'digest': root, 'size': 1}]}))
elif name == 'curl':
    container, _, tag = args[-1].split('/')[-3:]
    image = container + ('-' + tag.split('-')[-1] if container == 'app-web' else '')
    layout, = pathlib.Path(os.environ['TEST_REPO']).glob(f'dist/*/images/{image}')
    digest = json.loads((layout / 'index.json').read_text())['manifests'][0]['digest'].split(':')[1]
    if os.environ.get('TEST_GATEWAY') == 'missing': sys.exit(22)
    print((layout / 'blobs/sha256' / digest).read_text(), end='')
elif name == 'zsp':
    flavor, abi = open(args[-1]).read().split()
    print(json.dumps({'apk': {'package_id': json.loads(os.environ['TEST_APPS'])[flavor], 'version_name': '1.2.0',
        'architectures': [abi],
        'certificate_hash': 'ff' if flavor == os.environ.get('TEST_BAD_APK') else os.environ['TEST_CERTIFICATE']}}))
elif name == 'ngit':
    if 'view' in args and os.environ.get('TEST_VIEW_ERROR'): fail(os.environ['TEST_VIEW_ERROR'])
    if 'publish' in args and '--app' in args and value('--app') == os.environ.get('TEST_EXISTS'):
        fail('release "x@1.2.0" already exists; pass --edit to replace it')
    if 'publish' in args:
        for event in ({'type': 'diagnostic', 'level': 'info', 'message': 'noise'},
                      {'event': {'kind': 'upload_batch_started', 'batch': 1, 'batches': 1, 'bytes': 3e6, 'placements': 2}},
                      {'event': {'kind': 'placement_finished', 'status': 'failed', 'server': 'https://files/', 'message': 'HTTP 403'}}):
            print(json.dumps(event), file=sys.stderr)
        print('not JSON', file=sys.stderr)
    print(json.dumps({'result': {'relays': [{'url': 'wss://relay', 'accepted': True}]}}))
'''


class ReleaseTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory(prefix="release-test-")
        self.addCleanup(directory.cleanup)
        self.work = Path(directory.name)
        binaries = self.work / "bin"
        binaries.mkdir()
        for name in ("ngit", "zsp", "flutter", "dart", "docker", "curl"):
            (binaries / name).write_text(STUB)
            (binaries / name).chmod(0o755)
        self.repo = self.work / "repo"
        (self.repo / "tool").mkdir(parents=True)
        for script in ("release.sh", "nostr_release.sh"):
            shutil.copy(TOOL / script, self.repo / "tool")
        ci = self.repo / "tool/ci.sh"
        ci.write_text('#!/bin/sh\necho "{\\"name\\": \\"ci\\", \\"args\\": [\\"$1\\"]}" >> "$TEST_CALLS"\nexit "${TEST_CI_EXIT:-0}"\n')
        ci.chmod(0o755)
        for package, version in (("app", "1.2.0+7"), ("cli", "1.2.0"), ("coordinator", "1.2.0")):
            folder = self.repo / "packages" / package
            folder.mkdir(parents=True)
            (folder / "pubspec.yaml").write_text(f"name: x\nversion: {version}\n")
            (folder / "CHANGELOG.md").write_text(
                "## [1.2.0] - 2026-01-02\n- new\n## [1.1.0] - 2026-01-01\n- old\n")
        for path, text in {
            "packages/cli/lib/src/version.dart": "const cliVersion = '1.2.0';\n",
            "packages/core/lib/flows/blik.yml": "flow\n",
            "packages/app/android/build.gradle": "\n",
            "packages/coordinator/dashboard/server.js": "\n",
            ".gitignore": "/dist/\n",
        }.items():
            (self.repo / path).parent.mkdir(parents=True, exist_ok=True)
            (self.repo / path).write_text(text)
        self.git("init", "-q")
        self.git("add", ".")
        self.git("commit", "-qm", "x")
        for tag in ("v1.2.0", "v1.3.0", "coordinator-v1.2.0"):
            self.git("tag", tag)
        self.key = self.work / "key.properties"
        self.key.write_text("secret\n")
        self.log = self.work / "calls"

    def git(self, *args):
        subprocess.run(GIT + list(args), cwd=self.repo, check=True, stdout=subprocess.DEVNULL)

    def run_script(self, script, *args, **settings):
        self.log.write_text("")
        env = {k: v for k, v in os.environ.items()
               if not k.startswith(("NOSTR_RELEASE_", "KEYSTORE")) and k != "BLOSSOM_SERVERS"}
        env.update(TEST_REPO=str(self.repo), NOSTR_RELEASE_RETRY_SECONDS="0", PATH=f"{self.work / 'bin'}:{env['PATH']}", TEST_CALLS=str(self.log),
                   TEST_APPS=json.dumps(APPS), TEST_CERTIFICATE=CERTIFICATE,
                   ANDROID_KEY_PROPERTIES=str(self.key), **settings)
        result = subprocess.run([str(self.repo / "tool" / script), *args], env=env,
                                text=True, capture_output=True, timeout=60)
        return result, [json.loads(line) for line in self.log.read_text().splitlines()]

    def release(self, *args, **settings):
        result, calls = self.run_script("release.sh", *args, **settings)
        self.assertEqual(result.returncode, 0, result.stderr)
        return result, calls

    @staticmethod
    def ngit(calls, words=""):
        return [c for c in calls if c["name"] == "ngit" and words in " ".join(c["args"])]

    @staticmethod
    def builds(calls):
        return [c for c in calls if c["name"] in ("flutter", "dart", "docker")
                and "build" in c["args"][:2]]

    def test_builds_the_tag_and_publishes_nothing_by_default(self):
        (self.repo / "packages/core/lib/flows/blik.yml").write_text("uncommitted\n")
        result, calls = self.release("app", "1.2.0")
        self.assertIn("nothing was published", result.stdout)
        self.assertEqual([c for c in self.ngit(calls) if "view" not in c["args"]], [])
        self.assertEqual(len(self.builds(calls)), 4 + 4 + 4 + 1)
        checks = next(i for i, c in enumerate(calls) if c["name"] == "ci")
        self.assertLess(checks, calls.index(self.builds(calls)[0]))
        dist = self.repo / "dist/v1.2.0"
        self.assertEqual(len(list((dist / "files").iterdir())), 4 * 3 + 4 * 2)
        self.assertEqual((dist / "source/packages/core/lib/flows/blik.yml").read_text(), "flow\n")
        listing = subprocess.run(["dpkg-deb", "-c", dist / "files/bitway-cli-linux-x64.deb"],
                                 text=True, capture_output=True, check=True).stdout
        self.assertIn("./usr/lib/bitway/bin/flows/blik.yml", listing)
        self.assertIn("./usr/bin/bitway -> ../lib/bitway/bin/bitway", listing)

    def test_second_run_publishes_the_same_files(self):
        self.release("app", "1.2.0")
        _, calls = self.release("app", "1.2.0", "--publish")
        self.assertEqual(self.builds(calls), [])
        self.assertEqual([c for c in calls if c["name"] == "ci"], [])
        released = [c["manifest"]["application"] for c in self.ngit(calls, "release publish 1.2.0")]
        self.assertEqual(released, [*APPS.values(), "app.bitblik.cli", "app.bitblik.web"])
        self.assertEqual(list((self.repo / "dist/v1.2.0").glob("publish.*")), [])

    def test_failed_checks_stop_the_release(self):
        result, calls = self.run_script("release.sh", "app", "1.2.0", TEST_CI_EXIT="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.builds(calls) + self.ngit(calls), [])

    def test_bad_input_is_refused(self):
        for args in (["app"], ["app", "x"], ["app", "9.9.9"], ["app", "1.2.0", "dashboard"],
                     ["other", "1.2.0"], ["app", "1.3.0"]):  # tagged, but with version 1.2.0
            result, calls = self.run_script("release.sh", *args)
            self.assertNotEqual(result.returncode, 0, args)
            self.assertEqual(calls, [], args)

    def test_apps_need_the_signing_key(self):
        self.key.unlink()
        result, calls = self.run_script("release.sh", "app", "1.2.0", "apps")
        self.assertIn("no Android signing key", result.stderr)
        self.assertEqual(calls, [])
        self.release("app", "1.2.0", "cli")

    def test_apps_are_signed_by_the_project_key(self):
        _, calls = self.release("app", "1.2.0", "apps", "--publish")
        for call in self.ngit(calls, "release publish"):
            args = call["args"]
            self.assertEqual(args[args.index("--signer") + 1], call["manifest"]["pubkey"])
            self.assertTrue(call["manifest"]["publication"]["zapstore_relay"])
            self.assertEqual([Path(a["file"]).name.split("android-")[1] for a in call["manifest"]["assets"]],
                             ["arm64-v8a.apk"])
            self.assertIn("- new", call["notes"])
            self.assertNotIn("- old", call["notes"])
        _, calls = self.release("app", "1.2.0", "apps", "--publish", "--all-abis")
        self.assertEqual([len(c["manifest"]["assets"]) for c in self.ngit(calls, "release publish")], [3] * 4)

    def test_one_bad_apk_stops_everything(self):
        result, calls = self.run_script("release.sh", "app", "1.2.0", "apps", "--publish", TEST_BAD_APK="veksli")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("another certificate", result.stderr)
        self.assertEqual(self.ngit(calls), [])

    def test_repeated_run_continues_with_the_missing_apps(self):
        result, calls = self.release("app", "1.2.0", "apps", "--publish", TEST_EXISTS="app.bitblik")
        self.assertIn("already on nostr", result.stdout)
        self.assertEqual(len(self.ngit(calls, "release publish")), 4)

    def test_web_images_share_one_container(self):
        _, calls = self.release("app", "1.2.0", "web", "--publish")
        container, = self.ngit(calls, "container publish app-web")
        self.assertEqual(container["tags"], [t for f in APPS for t in (f"1.2.0-{f}", f)])
        release, = self.ngit(calls, "release publish")
        self.assertEqual([(a["variant"], a["platforms"]) for a in release["manifest"]["assets"]],
                         [(f, [p]) for f in APPS for p in ("linux-x86_64", "linux-aarch64")])

    def test_coordinator_has_its_own_tag(self):
        _, calls = self.release("coordinator", "1.2.0", "--publish")
        self.assertEqual({c["args"][c["args"].index("publish") + 1]: c["tags"]
                          for c in self.ngit(calls, "container publish")},
                         {"coordinator": ["1.2.0", "latest"], "coordinator-dashboard": ["1.2.0", "latest"]})
        release, = self.ngit(calls, "release publish")
        self.assertEqual([(a["filename"], a.get("variant"), a["platforms"]) for a in release["manifest"]["assets"]],
                         [("coordinator-1.2.0-linux-amd64.manifest.json", None, ["linux-x86_64"]),
                          ("coordinator-dashboard-1.2.0-linux-amd64.manifest.json", "dashboard", ["linux-x86_64"])])
        self.assertIn("/coordinator-dashboard:1.2.0", release["notes"])
        self.assertIn("/coordinator:1.2.0", release["notes"])
        # Notes name both images, so both have to be there first.
        self.assertEqual([c for c in calls if "publish" in c["args"]][-1], release)

    def test_docker_can_pull_what_was_published(self):
        result, calls = self.release("coordinator", "1.2.0", "--publish")
        for name in ("coordinator", "coordinator-dashboard"):
            self.assertIn(f"/{name}:1.2.0: ok", result.stdout)
        self.assertNotIn("Warning: ncontainer.io", result.stderr)
        for call in self.ngit(calls, "container publish"):
            self.assertIn("--relay wss://relay.ditto.pub", " ".join(call["args"]))
        result, _ = self.release("app", "1.2.0", "web", "--publish")
        self.assertEqual(result.stdout.count(": ok\n"), 4 + 2)
        result, _ = self.release("coordinator", "1.2.0", "--publish", TEST_GATEWAY="missing")
        self.assertIn("does not serve", result.stderr)

    def test_output_is_short(self):
        result, _ = self.release("coordinator", "1.2.0", "coordinator", "--publish")
        self.assertIn("  uploading 1/1, 1.5 MB\n  https://files/ HTTP 403\n  not JSON\n", result.stderr)
        self.assertNotIn("noise", result.stderr)

    def test_prerelease_does_not_move_latest(self):
        pubspec = self.repo / "packages/coordinator/pubspec.yaml"
        pubspec.write_text("name: x\nversion: 1.2.0-rc1\n")
        self.git("commit", "-qam", "rc")
        self.git("tag", "coordinator-v1.2.0-rc1")
        _, calls = self.release("coordinator", "1.2.0-rc1", "coordinator", "--publish")
        self.assertEqual(self.ngit(calls, "container publish")[0]["tags"], ["1.2.0-rc1"])
        release, = self.ngit(calls, "release publish")
        self.assertEqual(release["args"][release["args"].index("--channel") + 1], "beta")
        self.assertIn("- new", release["notes"])

    def test_application_is_created_only_when_it_is_missing(self):
        _, calls = self.release("app", "1.2.0", "cli", "--publish")
        self.assertEqual(self.ngit(calls, "app init"), [])
        _, calls = self.release("app", "1.2.0", "cli", "--publish", TEST_VIEW_ERROR='application "x" was not found')
        self.assertEqual(len(self.ngit(calls, "app init")), 1)
        result, calls = self.run_script("release.sh", "app", "1.2.0", "cli", "--publish", TEST_VIEW_ERROR="timeout")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.ngit(calls, "app init") + self.ngit(calls, "release publish"), [])

    def test_moved_tag_is_refused(self):
        self.release("app", "1.2.0", "cli")
        self.git("commit", "-q", "--allow-empty", "-m", "y")
        self.git("tag", "-f", "v1.2.0")
        result, _ = self.run_script("release.sh", "app", "1.2.0", "cli")
        self.assertIn("has moved", result.stderr)


if __name__ == "__main__":
    unittest.main()
