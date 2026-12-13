#!/usr/bin/env python3
"""Inspect and validate an iOS .mobileprovision for CI App Store signing.

Used by tool/ios_ci_signing.sh on the macOS runner and by
tool/ios_ci_secrets.sh on a developer machine (Linux or macOS), so a bad
certificate/profile pair is caught before it reaches GitHub secrets.

Needs only the Python 3 standard library.
"""

import argparse
import datetime
import hashlib
import plistlib
import shlex
import sys


def fail(message):
    print(f"error: {message}", file=sys.stderr)
    sys.exit(1)


def load_profile(path):
    # A .mobileprovision is a CMS (PKCS#7) signed blob whose payload is a
    # plain XML plist; slicing it out avoids needing openssl or `security`.
    with open(path, "rb") as handle:
        data = handle.read()
    start = data.find(b"<?xml")
    end = data.find(b"</plist>")
    if start < 0 or end < 0:
        fail(f"{path}: no embedded plist, is this a provisioning profile?")
    return plistlib.loads(data[start : end + len(b"</plist>")])


def profile_kind(profile):
    entitlements = profile.get("Entitlements", {})
    if profile.get("ProvisionsAllDevices"):
        return "enterprise"
    if entitlements.get("get-task-allow"):
        return "development"
    if profile.get("ProvisionedDevices"):
        return "ad-hoc"
    return "app-store"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", help="path to the .mobileprovision file")
    parser.add_argument("--bundle-id", required=True, help="expected bundle id, e.g. app.bitblik")
    parser.add_argument(
        "--cert-sha1",
        help="SHA-1 of the signing certificate; must be one the profile embeds",
    )
    parser.add_argument(
        "--entitlements",
        help="app .entitlements plist; every key in it must be granted by the profile",
    )
    parser.add_argument(
        "--warn-days",
        type=int,
        default=30,
        help="warn when the profile expires within this many days",
    )
    parser.add_argument(
        "--env-out",
        help="write shell-sourceable PROFILE_* variables to this file",
    )
    parser.add_argument(
        "--export-options",
        help="write an xcodebuild ExportOptions.plist to this path",
    )
    parser.add_argument(
        "--signing-identity",
        help="certificate common name, for --export-options",
    )
    args = parser.parse_args()

    profile = load_profile(args.profile)
    entitlements = profile.get("Entitlements", {})

    name = profile.get("Name", "")
    uuid = profile.get("UUID", "")
    team_ids = profile.get("TeamIdentifier") or []
    team_id = team_ids[0] if team_ids else ""
    app_identifier = entitlements.get("application-identifier", "")
    prefix, _, bundle_id = app_identifier.partition(".")
    kind = profile_kind(profile)
    expires = profile.get("ExpirationDate")
    cert_sha1s = [
        hashlib.sha1(der).hexdigest().upper()
        for der in profile.get("DeveloperCertificates", [])
    ]

    print(f"profile:    {name} ({uuid})", file=sys.stderr)
    print(f"team:       {profile.get('TeamName', '?')} ({team_id})", file=sys.stderr)
    print(f"app id:     {app_identifier}", file=sys.stderr)
    print(f"type:       {kind}", file=sys.stderr)
    print(f"expires:    {expires}", file=sys.stderr)
    print(f"certs:      {', '.join(cert_sha1s) or 'none'}", file=sys.stderr)
    print(
        "grants:     " + ", ".join(sorted(k for k in entitlements if k.startswith("com.apple."))),
        file=sys.stderr,
    )

    errors = []
    if not name or not uuid or not team_id:
        errors.append("profile lacks Name, UUID or TeamIdentifier")
    if kind != "app-store":
        errors.append(
            f"profile type is {kind}; App Store uploads need an "
            "App Store (distribution) profile"
        )
    if bundle_id != args.bundle_id:
        errors.append(
            f"profile is for bundle id '{bundle_id}', expected '{args.bundle_id}'"
        )
    if prefix and team_id and prefix != team_id:
        # Legacy app id prefixes differ from the team id; xcodebuild copes.
        print(f"note: app id prefix {prefix} differs from team {team_id}", file=sys.stderr)

    if expires is not None:
        now = datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
        if expires.tzinfo is not None:
            expires = expires.astimezone(datetime.timezone.utc).replace(tzinfo=None)
        if expires <= now:
            errors.append(f"profile expired on {expires:%Y-%m-%d}")
        elif expires - now < datetime.timedelta(days=args.warn_days):
            print(
                f"warning: profile expires on {expires:%Y-%m-%d}, renew it soon",
                file=sys.stderr,
            )

    if args.cert_sha1:
        wanted = args.cert_sha1.replace(":", "").upper()
        if wanted not in cert_sha1s:
            errors.append(
                f"certificate {wanted} is not in this profile; the colleague "
                "must export the .p12 of a certificate the profile was "
                "generated with, or regenerate the profile including it"
            )

    if args.entitlements:
        with open(args.entitlements, "rb") as handle:
            required = plistlib.load(handle)
        missing = sorted(key for key in required if key not in entitlements)
        if missing:
            errors.append(
                "profile does not grant entitlements the app uses: "
                + ", ".join(missing)
                + " (enable those capabilities on the App ID, then regenerate the profile)"
            )

    if errors:
        for message in errors:
            print(f"error: {message}", file=sys.stderr)
        sys.exit(1)

    if args.env_out:
        values = {
            "PROFILE_NAME": name,
            "PROFILE_UUID": uuid,
            "PROFILE_TEAM_ID": team_id,
            "PROFILE_BUNDLE_ID": bundle_id,
        }
        with open(args.env_out, "w") as handle:
            for key, value in values.items():
                handle.write(f"{key}={shlex.quote(value)}\n")

    if args.export_options:
        if not args.signing_identity:
            fail("--export-options needs --signing-identity")
        options = {
            "method": "app-store-connect",
            "destination": "export",
            "signingStyle": "manual",
            "teamID": team_id,
            "signingCertificate": args.signing_identity,
            "provisioningProfiles": {bundle_id: name},
            "uploadSymbols": True,
            "manageAppVersionAndBuildNumber": False,
        }
        with open(args.export_options, "wb") as handle:
            plistlib.dump(options, handle)

    print("profile OK", file=sys.stderr)


if __name__ == "__main__":
    main()
