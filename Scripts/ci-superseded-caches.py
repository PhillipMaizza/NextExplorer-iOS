#!/usr/bin/env python3
"""Print the ids of the caches a newer one of the same family replaced.

Every push to main saves about 6 GB. Two generations pass the 10 GB a repository may keep, and
GitHub then evicts the entry unused for longest, which was the SwiftPM checkouts: without them
every dependency compiles again.

  gh cache list --ref refs/heads/main --limit 100 --json id,key,createdAt | python3 Scripts/ci-superseded-caches.py
"""
import json
import re
import sys


def family(key):
    return re.split(r"-xcode|-[0-9a-f]{40,}$", key)[0]


def superseded(caches):
    newest = {}
    for cache in sorted(caches, key=lambda cache: cache["createdAt"]):
        newest[family(cache["key"])] = cache["id"]
    return [cache["id"] for cache in caches if cache["id"] not in newest.values()]


if __name__ == "__main__":
    for cache_id in superseded(json.load(sys.stdin)):
        print(cache_id)
