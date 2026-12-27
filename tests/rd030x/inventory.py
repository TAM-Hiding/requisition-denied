"""Ordered validation inventory. Entries are data, including case flags."""
from dataclasses import dataclass
from pathlib import Path
import os
import re
import shlex

ROOT = Path(__file__).resolve().parents[2]
CATEGORIES = ("core", "save", "mechanical", "world", "visual")
MARKER = "# RD validation commands\n"


def local_env():
    # Hooks can export another worktree, object database or index.
    return {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}


@dataclass(frozen=True)
class Case:
    name: str
    category: str
    command: list
    flags: dict
    producer: str = ""


def read_cases(root=ROOT):
    source = (root / "tests/validate.sh").read_text()
    if source.count(MARKER) != 1:
        raise ValueError("missing or ambiguous inventory marker")
    groups = {}
    for line in (root / "tests/rd030x/categories.txt").read_text().splitlines():
        fields = line.split()
        if not fields or fields[0].startswith("#"):
            continue
        category, *members = fields
        if category not in CATEGORIES or not members:
            raise ValueError("invalid category line: " + line)
        for member in members:
            if member in groups:
                raise ValueError("duplicate category: " + member)
            groups[member] = category
    cases = {}
    seen = set()
    for line in source.partition(MARKER)[2].splitlines():
        argv = shlex.split(line, comments=True)
        if not argv:
            continue
        flags = {}
        while argv and "=" in argv[0]:
            key, value = argv.pop(0).split("=", 1)
            if key not in ("OPPOSITE", "PARITY_STRICT") or value != "1" or key in flags:
                raise ValueError("unsupported case environment: " + line)
            flags[key] = value
        if len(argv) < 2 or argv[0] not in ("run_check", "python3", "bash"):
            raise ValueError("unrecognized registration: " + line)
        if argv[0] == "run_check":
            if "--script" in argv:
                path = argv[argv.index("--script") + 1]
            elif "--editor" in argv:
                path = "import"
            elif "--quit-after" in argv:
                path = "startup"
            else:
                raise ValueError("unnamed engine check: " + line)
        else:
            path = argv[1]
        if path not in ("startup", "import") and not (root / path).is_file():
            raise ValueError("missing fixture: " + path)
        base = re.sub(r"^(?:tests/(?:fixtures/|validate_)?|tools/)", "", str(Path(path).with_suffix("")))
        if base not in groups:
            raise ValueError(f"register {base} in tests/rd030x/categories.txt")
        seen.add(base)
        args = argv[argv.index("--") + 1:] if "--" in argv else []
        name = base + "".join("." + arg.removeprefix("--") for arg in args)
        name += "".join("." + key.lower() for key in sorted(flags))
        if name in cases or not re.fullmatch(r"[a-zA-Z0-9_./-]+", name) or ".." in name:
            raise ValueError("duplicate or unsafe ID: " + name)
        producer = base if "--restore" in args else ""
        if producer and (not cases or next(reversed(cases)) != producer):
            raise ValueError("restore must immediately follow its writer: " + name)
        cases[name] = Case(name, groups[base], argv, flags, producer)
    if set(groups) != seen or not cases or next(iter(cases)) != "import":
        raise ValueError(f"missing import or unregistered cases: {set(groups) - seen}")
    return cases


def select(cases, names, categories):
    unknown = set(names).difference(cases)
    if unknown:
        raise ValueError(f"unknown fixture {sorted(unknown)}; see --list")
    chosen = set(names) | {k for k, case in cases.items() if case.category in categories}
    if not names and not categories:
        chosen = set(cases)
    if not chosen:
        raise ValueError("empty selection")
    chosen.add("import")
    chosen.update(cases[name].producer for name in list(chosen) if cases[name].producer)
    return [case for key, case in cases.items() if key in chosen]
