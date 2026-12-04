#!/usr/bin/env python3
"""Check a help text, read from standard input, against the layout of
systemctl --help.

    tests/help_layout.py TOOL COMMAND... -- OPTION...
    tests/help_layout.py --phrases

The first form prints each way the help breaks the layout, one a line, and
exits 1 if there is one: the first four lines, the last two, a block without
a heading, an entry whose description is not at column 31, a line over 79
columns, ending in a space or not ASCII, a COMMAND not starting exactly one
entry, an OPTION not in exactly one Options entry.  The second prints each
command entry as its words, a tab, and its description.
"""
from __future__ import annotations

import re
import sys

COLUMN, WIDTH = 31, 79
HEADING = re.compile(r"^[A-Z][a-z]+( [A-Z][a-z]+)* Commands:$|^Arguments:$|^Options:$")


def problems(text: str, tool: str, commands: list[str], options: list[str]) -> list[str]:
    lines = text.split("\n")[:-1]
    last = f"See the {tool}(1) man page for details."
    if len(lines) < 8 or lines[:2] != [f"{tool} [OPTION...] COMMAND ...", ""] or not re.match(
            r"^[A-Z].*\.$", lines[2]) or lines[3] != "" or lines[-2:] != ["", last]:
        return [f"not the first four or the last two lines:\n{text}"]
    out: list[str] = []
    heading, entries, listed = "", [], []
    for number, line in enumerate(lines[4:-2], 5):
        at = f"line {number}: {line!r}"
        if len(line) > WIDTH or line.endswith(" ") or not line.isascii() or "\t" in line:
            out.append(f"{at} is over {WIDTH} columns, ends in a space or is not plain ASCII")
        elif not line:
            heading = ""
        elif not heading:
            if HEADING.match(line):
                heading = line
            else:
                out.append(f"{at} is not a heading")
        else:
            left, right = line[:COLUMN], line[COLUMN:]
            indent = len(left) - len(left.lstrip())
            entry = indent == 2 or indent == 5 and heading == "Options:"
            if not (entry or indent == 4 or not left.strip()) or right and not (
                    left.endswith("  ") and not right.startswith(" ")):
                out.append(f"{at} is not an entry with its text at column {COLUMN}")
            elif entry and heading == "Options:":
                listed += [word for word in left.split() if word.startswith("-")]
            elif entry and heading.endswith(" Commands:"):
                entries.append(left.split())
    # an entry is the command its longest leading words name
    names = [max((c for c in commands if words[:len(c.split())] == c.split()), key=len, default=None)
             for words in entries]
    for command in commands:
        if names.count(command) != 1:
            out.append(f"command {command!r} starts {names.count(command)} entries")
    for words, name in zip(entries, names):
        if name is None:
            out.append(f"entry {' '.join(words)!r} is no command of the source")
    for option in options:
        if listed.count(option) != 1:
            out.append(f"option {option!r} is listed {listed.count(option)} times")
    for option in sorted(set(listed) - set(options)):
        out.append(f"option {option!r} is listed but not parsed")
    return out


def phrases(text: str) -> list[tuple[str, str]]:
    out: list[tuple[str, str]] = []
    heading = ""
    for line in text.splitlines():
        heading = line if not line.startswith(" ") else heading
        if not heading.endswith(" Commands:") or not line.startswith("  "):
            continue
        if line[2] != " ":
            words = []
            for word in line[:COLUMN].split():
                if not re.match(r"^[a-z][a-z-]*$", word):
                    break
                words.append(word)
            out.append((" ".join(words), line[COLUMN:]))
        elif line[COLUMN:]:
            out[-1] = (out[-1][0], f"{out[-1][1]} {line[COLUMN:]}")
    return out


def main(argv: list[str]) -> int:
    text = sys.stdin.read()
    if argv == ["--phrases"]:
        for words, description in phrases(text):
            print(f"{words}\t{description}")
        return 0
    tool, rest = argv[0], argv[1:]
    split = rest.index("--")
    found = problems(text, tool, rest[:split], rest[split + 1:])
    for problem in found:
        print(problem)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
