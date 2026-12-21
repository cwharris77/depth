#!/usr/bin/env python3
"""Print the `-only-testing:` arguments for the UI tests a change added or modified.

A change inside a test method selects that method; any other code change in a test file
selects its whole class. Shared UI-test helpers select one end-to-end journey, since any
test could be affected. Deleted files select nothing.

Usage: scripts/select-ui-tests.py <base-ref>
"""

import re
import subprocess
import sys

TARGET = 'DepthUITests'
# Capture tooling rather than a correctness check.
EXCLUDED = {'AppStoreScreenshotsUITests'}
CANARY = f'{TARGET}/DepthUITests/testLaunchesIntoAChartThenSwitchesTeamAndOpensPlayerDetail'

CLASS = re.compile(r'^(?:final )?class (\w+)\s*:\s*XCTestCase')
TEST = re.compile(r'^    (?:@MainActor )?func (test\w+)\(')
HUNK = re.compile(r'^@@ [^+]*\+(\d+)(?:,(\d+))? @@', re.MULTILINE)


def changed_lines(diff):
    """New-side line numbers touched by a zero-context diff."""
    lines = set()
    for start, count in HUNK.findall(diff):
        start, count = int(start), int(count or 1)
        # A pure deletion has no new lines; attribute it to where it happened.
        lines.update(range(start, start + count) if count else [start])
    return lines


def select(source, lines):
    """Test identifiers in one file affected by the given changed line numbers."""
    classes, methods, outside = [], set(), False
    current_class = current_test = None
    for number, line in enumerate(source.splitlines(), 1):
        if match := CLASS.match(line):
            current_class = match[1]
            classes.append(current_class)
        if match := TEST.match(line):
            current_test = f'{current_class}/{match[1]}'
        if number in lines:
            text = line.strip()
            if current_test:
                methods.add(current_test)
            elif text and not text.startswith(('//', '@', 'import ')):
                outside = True
        if line == '    }':
            current_test = None
    selected = set(classes) if outside else methods
    return {f'{TARGET}/{name}' for name in selected if name.split('/')[0] not in EXCLUDED}


def git(*args):
    return subprocess.run(['git', *args], check=True, capture_output=True, text=True).stdout


def main(base):
    selected = set()
    changed = git('diff', '--name-only', '--diff-filter=d', base, 'HEAD', '--', TARGET)
    for path in changed.split():
        if not path.endswith('.swift'):
            continue
        if not path.endswith('UITests.swift'):
            selected.add(CANARY)
            continue
        diff = git('diff', '-U0', base, 'HEAD', '--', path)
        selected |= select(git('show', f'HEAD:{path}'), changed_lines(diff))
    # A selected class already runs each of its methods.
    selected = {s for s in selected if s.rsplit('/', 1)[0] not in selected}
    print(' '.join(f'-only-testing:{name}' for name in sorted(selected)))


if __name__ == '__main__':
    main(sys.argv[1])
