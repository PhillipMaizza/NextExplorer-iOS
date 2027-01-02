#!/usr/bin/env python3
"""Print the id of the simulator with exactly this name on the newest iOS runtime.

A plain name filter also matches "iPhone 17e", and one device can exist on several runtimes.

  xcrun simctl list devices available -j | python3 Scripts/ci-simulator-id.py "iPhone 17"
"""
import json
import re
import sys


def version(runtime):
    return [int(number) for number in re.findall(r"\d+", runtime.rsplit(".", 1)[-1])]


def simulator_id(devices, name):
    for runtime in sorted((r for r in devices if ".iOS-" in r), key=version, reverse=True):
        for device in devices[runtime]:
            if device["name"] == name:
                return device["udid"]
    return None


def main():
    name = sys.argv[1]
    udid = simulator_id(json.load(sys.stdin)["devices"], name)
    if udid is None:
        sys.exit(f"No available '{name}' simulator on this runner")
    print(udid)


if __name__ == "__main__":
    main()
