#!/usr/bin/env python3
"""Print the slowest tests from `xcresulttool get test-results tests` JSON.

Usage: slowest-tests.py <tests.json> [count]
Emits a Markdown table for $GITHUB_STEP_SUMMARY. Tolerant of schema drift:
walks every node, keeps leaf test cases with a numeric duration.
"""
import json
import sys


def duration(node):
    for key in ("durationInSeconds", "duration"):
        value = node.get(key)
        if isinstance(value, (int, float)):
            return float(value)
        if isinstance(value, str):
            try:
                return float(value.rstrip("s"))
            except ValueError:
                pass
    return None


def walk(node, found):
    if isinstance(node, dict):
        children = node.get("children") or []
        dur = duration(node)
        name = node.get("name") or node.get("identifier") or ""
        if dur is not None and name and not children:
            found.append((dur, name))
        for child in children:
            walk(child, found)
        for value in node.values():
            if isinstance(value, (dict, list)) and value is not children:
                walk(value, found)
    elif isinstance(node, list):
        for item in node:
            walk(item, found)


def main():
    path = sys.argv[1]
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 25
    with open(path) as fh:
        data = json.load(fh)
    found = []
    walk(data, found)
    # Dedupe by name, keeping the longest (retries/clones report repeats).
    best = {}
    for dur, name in found:
        best[name] = max(dur, best.get(name, 0))
    ranked = sorted(best.items(), key=lambda kv: -kv[1])[:count]
    total = sum(best.values())
    print("### Slowest unit tests")
    print()
    print(f"{len(best)} tests, {total:.0f}s summed test time.")
    print()
    print("| Test | Seconds |")
    print("|---|---:|")
    for name, dur in ranked:
        print(f"| `{name}` | {dur:.1f} |")


if __name__ == "__main__":
    main()
