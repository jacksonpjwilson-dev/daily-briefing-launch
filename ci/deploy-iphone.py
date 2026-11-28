#!/usr/bin/env python3
"""Validate, sign, update and launch Daily Briefing on the paired iPhone.

Run with --initial for an explicitly requested installation. Normal runs skip
unchanged sources and documentation-only changes. Exit 75 means deployment
is pending because the selected iPhone is unavailable. Evidence is kept under
native/artifacts/iphone-deployment; no application data is removed.
"""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
TEAM = "7HL7Y5SP24"
BUNDLE = "com.dailybriefing.7hl7y5sp24"
RESULTS = ROOT / "native/artifacts/iphone-deployment"
DERIVED = ROOT / "native/DerivedData/PhysicalDevice"


def run(args, log=None, timeout=120):
    print("+", " ".join(map(str, args)), flush=True)
    if log:
        with log.open("w") as output:
            subprocess.run(args, cwd=ROOT, stdout=output, stderr=subprocess.STDOUT,
                           check=True, timeout=timeout)
    else:
        subprocess.run(args, cwd=ROOT, check=True, timeout=timeout)


def device_command(args, name):
    path = RESULTS / (name + ".json")
    run(["xcrun", "devicectl", *args, "--timeout", "120", "--json-output", str(path)],
        log=RESULTS / (name + ".log"), timeout=135)
    return json.loads(path.read_text())["result"]


def app_path(path):
    return (path.startswith("native/DailyBriefing/") and
            "/Tests/" not in path and Path(path).suffix != ".md") or (
        path.startswith("native/DailyBriefing.xcodeproj/") and
        "xcuserdata" not in path) or path in {"native/generate_project.py", "native/Package.swift"}


def source_digest():
    paths = subprocess.check_output(
        ["git", "ls-files", "-c", "-o", "--exclude-standard", "-z"], cwd=ROOT
    ).decode().split("\0")
    digest = hashlib.sha256()
    for name in sorted(set(filter(app_path, filter(None, paths)))):
        digest.update(name.encode())
        path = ROOT / name
        digest.update(path.read_bytes() if path.is_file() else b"<deleted>")
    return digest.hexdigest()


def wait_for_xcode():
    # The shared lock coordinates projects adopting this convention. Also wait
    # for pre-existing Xcode jobs that started without it.
    started = time.monotonic()
    while True:
        processes = subprocess.check_output(["ps", "-axo", "pid=,args="], text=True)
        active = [line for line in processes.splitlines()
                  if len(line.split()) > 1 and line.split()[1].endswith("/xcodebuild")]
        if not active:
            return
        if time.monotonic() - started > 900:
            print("PENDING: another project is still using Xcode.")
            raise SystemExit(75)
        print("Waiting for another project's Xcode job to finish.", flush=True)
        time.sleep(15)


def deploy(initial):
    RESULTS.mkdir(parents=True, exist_ok=True)
    state_path = RESULTS / "last-success.json"
    fingerprint = source_digest()
    if not initial:
        if state_path.exists():
            if json.loads(state_path.read_text())["source_digest"] == fingerprint:
                print("SKIPPED: application sources are unchanged.")
                return
        else:
            changed = subprocess.check_output(
                ["git", "diff", "--name-only", "HEAD~1"], cwd=ROOT, text=True
            ).splitlines()
            changed += subprocess.check_output(
                ["git", "ls-files", "--others", "--exclude-standard"], cwd=ROOT, text=True
            ).splitlines()
            if not any(app_path(path) for path in changed):
                print("SKIPPED: documentation or tooling changes only.")
                return

    devices = device_command(["list", "devices"], "devices")["devices"]
    requested = os.environ.get("DAILY_BRIEFING_DEVICE_UDID")
    candidates = []
    for device in devices:
        properties = device.get("properties", {})
        hardware = properties.get("hardware", device.get("hardwareProperties", {}))
        connection = properties.get("connection", device.get("connectionProperties", {}))
        if hardware.get("reality") != "physical" or hardware.get("deviceType") != "iPhone":
            continue
        if requested:
            if requested not in (hardware.get("udid"), device["identifier"]):
                continue
        elif hardware.get("marketingName") != "iPhone 16 Plus":
            continue
        if connection.get("state", connection.get("tunnelState")) not in ("connected", "available"):
            continue
        # CoreDevice selects the transport for a paired device. Prefer a
        # wireless record when exposed, retaining the wired record as fallback.
        wireless = connection.get("transportType") in ("wireless", "network")
        candidates.append((not wireless, device, hardware, connection))
    if not candidates:
        (RESULTS / "pending.json").write_text(json.dumps({
            "status": "pending", "reason": "Selected iPhone unavailable",
            "source_digest": fingerprint
        }, indent=2) + "\n")
        print("PENDING: iPhone unavailable. Reconnect USB or make the paired phone reachable over Wi-Fi.")
        raise SystemExit(75)
    if len({item[1]["identifier"] for item in candidates}) > 1:
        raise RuntimeError("Several iPhone 16 Plus devices are available; select one with DAILY_BRIEFING_DEVICE_UDID.")
    _, device, hardware, connection = sorted(candidates, key=lambda item: item[0])[0]
    identifier = device["identifier"]
    print("Transport:", connection.get("transportType", "CoreDevice automatic"))

    wait_for_xcode()
    run(["python3", "native/validate_project.py"], RESULTS / "validation.log")
    run(["xcrun", "swift", "test", "--package-path", "native"],
        RESULTS / "tests.log", timeout=900)
    run(["xcodebuild", "-project", "native/DailyBriefing.xcodeproj",
         "-scheme", "DailyBriefing", "-configuration", "Debug",
         "-destination", "platform=iOS,id=" + hardware["udid"],
         "-derivedDataPath", str(DERIVED), "-allowProvisioningUpdates",
         "-allowProvisioningDeviceRegistration", "DEVELOPMENT_TEAM=" + TEAM,
         "CODE_SIGN_STYLE=Automatic", "-jobs", "2", "build"], RESULTS / "build.log", timeout=1800)
    if source_digest() != fingerprint:
        raise RuntimeError("Application sources changed during validation/build; rerun before installation.")
    app = DERIVED / "Build/Products/Debug-iphoneos/DailyBriefing.app"
    with (app / "Info.plist").open("rb") as source:
        assert plistlib.load(source)["CFBundleIdentifier"] == BUNDLE, "Unexpected app identifier"
    run(["codesign", "--verify", "--deep", "--strict", str(app)],
        RESULTS / "codesign.log")
    with (app / "Info.plist").open("rb") as source:
        info = plistlib.load(source)
    icons = info["CFBundleIcons"]["CFBundlePrimaryIcon"]
    if icons.get("CFBundleIconName") != "AppIcon" or not icons.get("CFBundleIconFiles"):
        raise RuntimeError("Compiled AppIcon is missing.")
    bundled_video = app / "Opening.mp4"
    if bundled_video.read_bytes() != (ROOT / "native/DailyBriefing/Resources/Opening.mp4").read_bytes():
        raise RuntimeError("Bundled opening video differs from the approved source.")
    if not (app / "LaunchScreen.storyboardc").exists():
        raise RuntimeError("Compiled native launch screen is missing.")
    # Installing over the same signed bundle retains its data and Keychain scope.
    device_command(["device", "install", "app", "--device", identifier, str(app)], "install")
    launch = device_command(["device", "process", "launch", "--device", identifier,
                             "--terminate-existing", BUNDLE], "launch")
    pid = launch["process"]["processIdentifier"]
    time.sleep(20)
    processes = device_command(["device", "info", "processes", "--device", identifier], "processes")
    if not any(p.get("processIdentifier") == pid for p in processes["runningProcesses"]):
        raise RuntimeError(f"App PID {pid} exited within 20 seconds. Inspect device crash logs.")
    if source_digest() != fingerprint:
        raise RuntimeError("Application sources changed during deployment; rerun for the current checkout.")
    summary = {
        "status": "installed-and-launched", "source_digest": fingerprint,
        "bundle_id": BUNDLE, "team": TEAM, "process_id": pid,
        "survival_seconds": 20, "device_model": hardware.get("marketingName"),
        "transport": connection.get("transportType"),
        "source_commit": subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
        "working_changes": subprocess.check_output(
            ["git", "status", "--porcelain"], cwd=ROOT, text=True)
    }
    state_path.write_text(json.dumps(summary, indent=2) + "\n")
    (RESULTS / "pending.json").unlink(missing_ok=True)
    print("PASS: signed app installed; launched process survived 20 seconds.")
    print("Evidence:", RESULTS)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--initial", action="store_true",
                        help="Explicitly deploy the current app even without a source delta.")
    args = parser.parse_args()
    lock_path = Path(tempfile.gettempdir()) / "daily-briefing-iphone-deployment.lock"
    shared_lock_path = Path(os.environ.get(
        "CODEX_XCODE_LOCK", "/tmp/codex-xcode-deployment.lock"))
    with lock_path.open("w") as lock, shared_lock_path.open("a") as shared_lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            sys.exit("A Daily Briefing deployment is already running.")
        try:
            started = time.monotonic()
            while True:
                try:
                    fcntl.flock(shared_lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    break
                except BlockingIOError:
                    if time.monotonic() - started > 900:
                        print("PENDING: shared Xcode lock is busy (retry later).")
                        raise SystemExit(75)
                    print("Waiting for the shared cross-project Xcode lock.", flush=True)
                    time.sleep(15)
            deploy(args.initial)
        except (subprocess.CalledProcessError, subprocess.TimeoutExpired, OSError,
                ValueError, KeyError, RuntimeError, AssertionError) as error:
            sys.exit(f"Deployment failed: {error}. Evidence: {RESULTS}")
