#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Islet's build names itself Islet wherever the app shows Vorssaint's name to
# the person using it, as TRADEMARKS.md asks of an unofficial build. The
# sources stay as upstream wrote them, so its changes keep merging; build.sh
# compiles a copy of each file whose text changes, kept under build/.
#
#   Tools/islet-sources.py OUT_DIR FILE...   prints the paths to compile
#
# Only the text inside string literals changes, and only "Vorssaint" as a word
# of its own: identifiers that contain it (VorssaintMenuBarItem), dotted names
# (Vorssaint.Pasteboard.general), paths and app names (Vorssaint.app,
# Vorssaint Utils.app) and the copyright stay, so what the app stores, posts
# or looks for on the Mac does not change.
import os
import re
import sys

RAW = re.compile(r'#+(?=")')
# A word of its own, or with a language's ending (Slovak "Vorssaintu", German
# "Vorssaints"), never a longer identifier, a dotted name or a path.
NAME = re.compile(r"(?<![A-Za-z0-9_])Vorssaint(?=[a-z]{0,3}(?![A-Za-z0-9_]))(?!\.[A-Za-z])(?!/)")


def rename(text):
    if ".app" in text or "©" in text:
        return text
    return NAME.sub("Islet", text)


def transform(source):
    """Renames inside string literals, leaving code and comments alone."""
    out = []
    i, n = 0, len(source)
    # A stack of what we are inside: "code" (with its parenthesis depth for an
    # interpolation), or a string with its delimiter.
    stack = [["code", 0]]
    segment_start = None

    def flush_string(end):
        nonlocal segment_start
        if segment_start is not None:
            out.append(rename(source[segment_start:end]))
            segment_start = None

    while i < n:
        state = stack[-1]
        if state[0] == "code":
            if source.startswith("//", i):
                j = source.find("\n", i)
                j = n if j == -1 else j
                out.append(source[i:j])
                i = j
                continue
            if source.startswith("/*", i):
                depth, j = 1, i + 2
                while j < n and depth:
                    if source.startswith("/*", j):
                        depth += 1
                        j += 2
                    elif source.startswith("*/", j):
                        depth -= 1
                        j += 2
                    else:
                        j += 1
                out.append(source[i:j])
                i = j
                continue
            raw = RAW.match(source, i)
            hashes = raw.group(0) if raw else ""
            k = i + len(hashes)
            if source.startswith('"""', k):
                out.append(source[i:k + 3])
                i = k + 3
                stack.append(["string", '"""' + hashes, hashes])
                segment_start = i
                continue
            if source.startswith('"', k):
                out.append(source[i:k + 1])
                i = k + 1
                stack.append(["string", '"' + hashes, hashes])
                segment_start = i
                continue
            ch = source[i]
            if ch == "(":
                state[1] += 1
            elif ch == ")":
                if state[1] == 0 and len(stack) > 1:
                    # The end of an interpolation: back into its string.
                    stack.pop()
                    out.append(ch)
                    i += 1
                    segment_start = i
                    continue
                state[1] -= 1
            out.append(ch)
            i += 1
            continue
        # Inside a string.
        _, closing, hashes = state
        if source.startswith("\\" + hashes + "(", i):
            flush_string(i)
            opener = "\\" + hashes + "("
            out.append(opener)
            i += len(opener)
            stack.append(["code", 0])
            continue
        if source.startswith("\\" + hashes, i) and hashes == "" and i + 1 < n:
            i += 2
            continue
        if source.startswith(closing, i):
            flush_string(i)
            out.append(closing)
            i += len(closing)
            stack.pop()
            continue
        if source[i] == "\n" and not closing.startswith('"""'):
            # An unterminated single-line literal: give up on it safely.
            flush_string(i)
            stack.pop()
            continue
        i += 1
    flush_string(n)
    return "".join(out)


def main():
    out_dir, files = sys.argv[1], sys.argv[2:]
    for path in files:
        with open(path, encoding="utf-8") as handle:
            source = handle.read()
        if "Vorssaint" not in source:
            print(path)
            continue
        renamed = transform(source)
        if renamed == source:
            print(path)
            continue
        target = os.path.join(out_dir, path)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        # Unchanged copies keep their time, so the build stays incremental.
        current = None
        if os.path.exists(target):
            with open(target, encoding="utf-8") as handle:
                current = handle.read()
        if current != renamed:
            with open(target, "w", encoding="utf-8") as handle:
                handle.write(renamed)
        print(target)


if __name__ == "__main__":
    main()
