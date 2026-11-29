#!/usr/bin/env python3
"""Checks that every public declaration in Sources has an English `///` comment.

Covers `public` and `open` declarations, cases of public enums and requirements of
public protocols. Exits with code 1 and lists the offending lines otherwise.
"""

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / 'Sources'
CYRILLIC = re.compile(r'[Ѐ-ӿ]')
PUBLIC_DECL = re.compile(r'^\s*(public|open)\s')
PUBLIC_EXTENSION = re.compile(r'^\s*(public|open)\s+extension\s')
PUBLIC_TYPE = re.compile(
    r'^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:public|open)\s+'
    r'(?:final\s+|indirect\s+)*(enum|protocol|struct|class|actor)\s'
)
REQUIREMENT = re.compile(r'^\s*(?:static\s+)?(func|var|init|subscript|associatedtype)\b')
CASE = re.compile(r'^\s*case\s')
STRING = re.compile(r'"(?:[^"\\]|\\.)*"')


def code_part(line):
    """Returns the line without string literals and trailing comments."""
    line = STRING.sub('""', line)
    index = line.find('//')
    return line if index < 0 else line[:index]


def doc_lines(lines, index):
    """Returns the `///` lines right above the declaration, skipping attributes."""
    cursor = index - 1
    while cursor >= 0 and lines[cursor].strip().startswith('@'):
        cursor -= 1
    docs = []
    while cursor >= 0 and lines[cursor].strip().startswith('///'):
        docs.append(lines[cursor])
        cursor -= 1
    return docs


def problems_in(path):
    """Yields `(line number, reason)` for declarations without a proper comment."""
    lines = path.read_text(encoding='utf-8').split('\n')
    depth = 0
    scopes = []  # (kind, body depth) of public enums and protocols

    for index, line in enumerate(lines):
        stripped = line.strip()
        code = code_part(line)
        scope = scopes[-1] if scopes and scopes[-1][1] == depth else None

        needs_doc = False
        if PUBLIC_DECL.match(line) and not PUBLIC_EXTENSION.match(line):
            needs_doc = True
        elif scope and scope[0] == 'enum' and CASE.match(line):
            needs_doc = True
        elif scope and scope[0] == 'protocol' and REQUIREMENT.match(line):
            needs_doc = True

        if needs_doc and not stripped.startswith('//'):
            docs = doc_lines(lines, index)
            if not docs:
                yield index + 1, 'missing ///'
            elif any(CYRILLIC.search(doc) for doc in docs):
                yield index + 1, 'non-English ///'

        match = PUBLIC_TYPE.match(line)
        opens = code.count('{')
        closes = code.count('}')
        if match and match.group(1) in ('enum', 'protocol') and opens > closes:
            scopes.append((match.group(1), depth + 1))
        depth += opens - closes
        while scopes and scopes[-1][1] > depth:
            scopes.pop()


def main():
    failures = []
    for path in sorted(ROOT.rglob('*.swift')):
        for number, reason in problems_in(path):
            failures.append(f'{path.relative_to(ROOT.parent)}:{number}: {reason}')

    for failure in failures:
        print(failure)

    if failures:
        print(f'{len(failures)} public declarations need an English /// comment')
        return 1

    print('All public declarations have English /// comments')
    return 0


if __name__ == '__main__':
    sys.exit(main())
