#!/usr/bin/env python3
"""Catch duplicate `let`/`var` declarations in the same Swift scope.

Why this exists: the Linux VM has no Swift compiler, so a redeclaration
like `let trafficChart` twice in one test function is invisible until CI
fails (PR #38: UICompositionRegression.swift:632 redeclared the binding
from line 175). This script is a brace-scope-aware scan that runs on the
VM before push. It is a heuristic, not a typechecker:

- It strips // comments, /* */ comments and string literals (including
  triple-quoted multiline strings) before scanning, so braces inside them
  do not affect scope tracking.
- Each `{` opens a new scope, each `}` closes one. A name declared twice
  in the SAME innermost scope is reported. Sibling closures/scopes that
  reuse a name are fine.
- It only looks at `let <name>` / `var <name>` bindings. It does not
  understand `if let`, `guard let`, shadowing in nested scopes, or
  `\\(interpolation)` inside strings (braces there are ignored along
  with the string). When it reports something, read the lines before
  deciding; when it reports nothing, the file may still have other
  Swift errors only CI can catch.

Usage:
    python3 scripts/check-swift-redeclarations.py [files...]
    # no args: scan all .swift files under Sources/ and Tests/
Exit status: 0 when clean, 1 when a redeclaration is found.
"""

import re
import sys
from pathlib import Path

DECL_RE = re.compile(r"\b(?:let|var)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?:=|:)")
CASE_RE = re.compile(r"^\s*(?:case\b|default\s*:)")
# A condition starts on a line like `if ...`, `guard ...`, `while ...`
# (possibly after `} else`), and continues over following lines while
# the previous line ends with a comma. Bindings on those lines
# (`if ..., let data = ...`, `guard ..., let code,`) are scoped to the
# branch or are legal shadowing of an outer optional, never plain
# redeclarations, so they are not recorded.
COND_START_RE = re.compile(r"^\s*(?:\}\s*)?(?:else\s+)?(?:if|guard|while)\b")


def strip_code(text: str) -> str:
    """Replace comments and string literals with spaces (keeping newlines
    and length, so line/column positions survive)."""
    out = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        two = text[i : i + 2]
        if two == "//":
            j = text.find("\n", i)
            j = n if j == -1 else j
            out.append(" " * (j - i))
            i = j
        elif two == "/*":
            j = text.find("*/", i + 2)
            j = n if j == -1 else j + 2
            seg = text[i:j]
            out.append("".join("\n" if ch == "\n" else " " for ch in seg))
            i = j
        elif two == '"""':
            j = text.find('"""', i + 3)
            j = n if j == -1 else j + 3
            seg = text[i:j]
            out.append("".join("\n" if ch == "\n" else " " for ch in seg))
            i = j
        elif c == '"':
            j = i + 1
            while j < n:
                if text[j] == "\\":
                    j += 2
                    continue
                if text[j] == '"':
                    j += 1
                    break
                if text[j] == "\n":
                    break
                j += 1
            seg = text[i:j]
            out.append("".join("\n" if ch == "\n" else " " for ch in seg))
            i = j
        else:
            out.append(c)
            i += 1
    return "".join(out)


def check_file(path: Path) -> list[str]:
    findings = []
    stripped = strip_code(path.read_text(encoding="utf-8"))
    # One scope dict per open brace level; the file body is the root scope.
    scopes: list[dict[str, int]] = [{}]
    in_condition = False
    prev_ends_comma = False
    for lineno, line in enumerate(stripped.splitlines(), start=1):
        # Each `case` / `default` is its own scope even without braces.
        if CASE_RE.match(line):
            scopes[-1] = {}
        # `#if` / `#else` / `#endif` branches are mutually exclusive at
        # compile time, so each branch gets a fresh scope.
        if line.strip().startswith(("#if", "#elseif", "#else", "#endif")):
            scopes[-1] = {}
        is_cond_line = bool(COND_START_RE.match(line)) or (
            in_condition and prev_ends_comma
        )
        if "{" in line:
            in_condition = False
        elif COND_START_RE.match(line):
            in_condition = True
        if not is_cond_line:
            for m in DECL_RE.finditer(line):
                name = m.group(1)
                if name in scopes[-1]:
                    findings.append(
                        f"{path}:{lineno}: redeclaration of '{name}' "
                        f"(first declared at line {scopes[-1][name]})"
                    )
                else:
                    scopes[-1][name] = lineno
        prev_ends_comma = line.rstrip().endswith(",")
        for ch in line:
            if ch == "{":
                scopes.append({})
            elif ch == "}":
                if len(scopes) > 1:
                    scopes.pop()
    return findings


def main(argv: list[str]) -> int:
    if argv:
        files = [Path(p) for p in argv]
    else:
        files = sorted(Path("Sources").rglob("*.swift")) + sorted(
            Path("Tests").rglob("*.swift")
        )
    all_findings: list[str] = []
    for f in files:
        if f.is_file():
            all_findings.extend(check_file(f))
    if all_findings:
        print("Redeclarations found:")
        for finding in all_findings:
            print(f"  {finding}")
        return 1
    print(f"OK: no redeclarations in {len(files)} Swift file(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
