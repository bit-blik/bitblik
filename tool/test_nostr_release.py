"""Offline checks for nostr_release.sh, with stubs instead of ngit and friends.

Run with: python3 -m unittest discover -s tool -p 'test_*.py'
"""

import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).with_name("nostr_release.sh").resolve()
CERTIFICATE = "c83910578a7ba420432543f53590baab76405c57a2a9ac535fcdf01e35f94e88"
APPS = {"bitblik": "app.bitblik", "bitway": "me.bitway",
        "bittwint": "app.bittwint", "veksli": "li.veks"}

STUB = r'''#!/usr/bin/env python3
import json, os, pathlib, sys
name, args = pathlib.Path(sys.argv[0]).name, sys.argv[1:]
apps = json.loads(os.environ['TEST_APPS'])
def value(flag): return args[args.index(flag) + 1]
def fail(message):
    print(json.dumps({'error': {'message': message}})); sys.exit(1)
call = {'name': name, 'args': args}
if '--manifest' in args:
    call['manifest'] = json.load(open(value('--manifest')))
    call['notes'] = open(value('--notes-file')).read()
with open(os.environ['TEST_CALLS'], 'a') as log: log.write(json.dumps(call) + '\n')
if name == 'curl':
    flavor = args[-1].split('/')[-1].split('-')[0]
    pathlib.Path(value('-o')).write_text(flavor)
elif name == 'zsp':
    flavor = open(args[-1]).read()
    print(json.dumps({'apk': {'package_id': apps[flavor], 'version_name': '1.2.0',
        'version_code': 2000, 'min_sdk': 24, 'target_sdk': 36,
        'architectures': ['arm64-v8a'],
        'certificate_hash': 'ff' if flavor == os.environ.get('TEST_BAD_APK') else os.environ['TEST_CERTIFICATE']}}))
elif name == 'skopeo':
    layout, tag = args[-1].removeprefix('oci:').rsplit(':', 1)
    layout = pathlib.Path(layout); blobs = layout / 'blobs/sha256'
    blobs.mkdir(parents=True, exist_ok=True)
    (blobs / 'index').write_text(json.dumps({'manifests': [
        {'digest': 'sha256:' + arch, 'platform': {'os': system, 'architecture': arch}}
        for system, arch in (('linux', 'amd64'), ('linux', 'arm64'), ('unknown', 'unknown'))]}))
    index = layout / 'index.json'
    entries = json.loads(index.read_text())['manifests'] if index.exists() else []
    entries.append({'digest': 'sha256:index', 'annotations': {'org.opencontainers.image.ref.name': tag}})
    index.write_text(json.dumps({'manifests': entries}))
elif name == 'ngit':
    if 'view' in args and os.environ.get('TEST_VIEW_ERROR'): fail(os.environ['TEST_VIEW_ERROR'])
    if 'publish' in args and value('--app' if '--app' in args else 'publish') == os.environ.get('TEST_EXISTS'):
        fail('release "x@1.2.0" already exists; pass --edit to replace it')
    print(json.dumps({'result': {'relays': [{'url': 'wss://relay', 'accepted': True}]}}))
'''


class NostrReleaseTest(unittest.TestCase):
    def run_script(self, *args, **settings):
        with tempfile.TemporaryDirectory(prefix="nostr-release-test-") as directory:
            work = Path(directory)
            (work / "bin").mkdir()
            for name in ("ngit", "zsp", "curl", "skopeo"):
                (work / "bin" / name).write_text(STUB)
                (work / "bin" / name).chmod(0o755)
            repo = work / "repo"
            (repo / "tool").mkdir(parents=True)
            shutil.copy(SCRIPT, repo / "tool")
            for package in ("app", "coordinator"):
                (repo / "packages" / package).mkdir(parents=True)
                (repo / "packages" / package / "CHANGELOG.md").write_text(
                    "## [1.2.0] - 2026-01-02\n- new\n## [1.1.0] - 2026-01-01\n- old\n")
            git = ["git", "-c", "user.name=t", "-c", "user.email=t@example.com",
                   "-c", "commit.gpgsign=false", "-c", "tag.gpgsign=false"]
            for command in (["init", "-q"], ["add", "."], ["commit", "-qm", "x"],
                            ["tag", "v1.2.0"], ["tag", "v1.3.0"],
                            ["tag", "coordinator-v1.2.0"], ["tag", "coordinator-v1.2.0-rc1"]):
                subprocess.run(git + command, cwd=repo, check=True)
            calls = work / "calls"
            calls.touch()
            env = {k: v for k, v in os.environ.items()
                   if not k.startswith("NOSTR_RELEASE_") and k != "BLOSSOM_SERVERS"}
            env.update(PATH=f"{work / 'bin'}:{env['PATH']}", TEST_CALLS=str(calls),
                       TEST_APPS=json.dumps(APPS), TEST_CERTIFICATE=CERTIFICATE, **settings)
            result = subprocess.run([str(repo / "tool/nostr_release.sh"), *args], env=env,
                                    text=True, capture_output=True, timeout=30)
            calls = [json.loads(line) for line in calls.read_text().splitlines()]
            return result, calls

    def ngit(self, calls, *words):
        return [c for c in calls if c["name"] == "ngit" and " ".join(words) in " ".join(c["args"])]

    def test_publishes_every_app_with_the_project_key(self):
        result, calls = self.run_script("apps", "v1.2.0")
        self.assertEqual(result.returncode, 0, result.stderr)
        published = self.ngit(calls, "release publish 1.2.0")
        self.assertEqual([c["manifest"]["application"] for c in published], list(APPS.values()))
        for call in published:
            self.assertEqual(call["args"][call["args"].index("--signer") + 1], call["manifest"]["pubkey"])
            self.assertTrue(call["manifest"]["publication"]["zapstore_relay"])
            self.assertIn("- new", call["notes"])
            self.assertNotIn("- old", call["notes"])

    def test_one_bad_apk_stops_everything(self):
        result, calls = self.run_script("apps", "1.2.0", TEST_BAD_APK="veksli")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("another certificate", result.stderr)
        self.assertEqual(self.ngit(calls), [])

    def test_repeated_run_continues_with_the_missing_apps(self):
        result, calls = self.run_script("apps", "1.2.0", TEST_EXISTS="app.bitblik")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("already on nostr", result.stdout)
        self.assertEqual(len(self.ngit(calls, "release publish")), 4)

    def test_web_images_share_one_container(self):
        result, calls = self.run_script("web", "1.2.0", "bitblik", "bitway")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(self.ngit(calls, "container publish app-web")), 1)
        tags = [c["args"][-1].rsplit(":", 1)[1] for c in calls if c["name"] == "skopeo"]
        self.assertEqual(tags, ["1.2.0-bitblik", "bitblik", "1.2.0-bitway", "bitway"])
        release, = self.ngit(calls, "release publish")
        self.assertEqual([(a["variant"], a["platforms"]) for a in release["manifest"]["assets"]],
                         [(f, [p]) for f in ("bitblik", "bitway") for p in ("linux-x86_64", "linux-aarch64")])

    def test_prerelease_does_not_move_latest(self):
        for version, tags, channel in (("1.2.0", ["1.2.0", "latest"], "main"),
                                       ("1.2.0-rc1", ["1.2.0-rc1"], "beta")):
            result, calls = self.run_script("coordinator", version)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual([c["args"][-1].rsplit(":", 1)[1] for c in calls if c["name"] == "skopeo"], tags)
            release, = self.ngit(calls, "release publish")
            self.assertEqual(release["args"][release["args"].index("--channel") + 1], channel)
            self.assertIn("- new", release["notes"])

    def test_application_is_created_only_when_it_is_missing(self):
        _, calls = self.run_script("coordinator", "1.2.0")
        self.assertEqual(self.ngit(calls, "app init"), [])
        _, calls = self.run_script("coordinator", "1.2.0", TEST_VIEW_ERROR='application "x" was not found')
        self.assertEqual(len(self.ngit(calls, "app init")), 1)
        result, calls = self.run_script("coordinator", "1.2.0", TEST_VIEW_ERROR="relay timeout")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.ngit(calls, "app init") + self.ngit(calls, "release publish"), [])

    def test_dry_run_publishes_nothing(self):
        for target in ("apps", "web", "coordinator"):
            result, calls = self.run_script(target, "1.2.0", "--dry-run", TEST_VIEW_ERROR="was not found")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("nothing was published", result.stdout)
            self.assertEqual([c for c in self.ngit(calls) if "view" not in c["args"]], [])

    def test_bad_input_is_refused(self):
        for args in (["apps"], ["apps", "x"], ["apps", "9.9.9"], ["apps", "1.2.0", "other"],
                     ["coordinator", "1.2.0", "bitblik"], ["other", "1.2.0"],
                     ["apps", "1.3.0"]):  # tagged, but not in the changelog
            result, calls = self.run_script(*args)
            self.assertNotEqual(result.returncode, 0, args)
            self.assertEqual(calls, [], args)


if __name__ == "__main__":
    unittest.main()
