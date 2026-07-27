#!/usr/bin/env python3
"""Add a Swift file to the Pantry target of Pantry.xcodeproj.

Usage:  scripts/xcadd.py <new-file-name.swift> <anchor-file-name.swift>

The new file is inserted next to the anchor in the PBXBuildFile section, the
PBXFileReference section, the anchor's group children list, and every Sources
build phase the anchor belongs to. The file must already exist on disk in the
same directory as the anchor. Idempotent: adding a file that is already
present is a no-op.

Mirroring *every* target matters: the SwiftData models are compiled into
PantryWidgetsExtension as well as Pantry, and a model added to only one of
them breaks the other target's build.
"""
import re
import sys
import uuid
from pathlib import Path

PBXPROJ = Path("Pantry.xcodeproj/project.pbxproj")


def new_uuid() -> str:
    """A 24-char uppercase hex id, the shape Xcode uses."""
    return uuid.uuid4().hex[:24].upper()


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2

    new_name, anchor = sys.argv[1], sys.argv[2]
    text = PBXPROJ.read_text()

    if f"/* {new_name} */" in text:
        print(f"{new_name} already in project — nothing to do")
        return 0

    build_re = re.compile(
        r"^\t\t([0-9A-F]{24}) /\* " + re.escape(anchor)
        + r" in Sources \*/ = \{isa = PBXBuildFile; fileRef = ([0-9A-F]{24}) .*$",
        re.M,
    )
    build_matches = list(build_re.finditer(text))
    if not build_matches:
        print(f"anchor {anchor} not found in PBXBuildFile section")
        return 1

    anchor_file_id = build_matches[0].group(2)
    file_id = new_uuid()
    # One (anchor build id -> new build id) pair per target the anchor is in.
    pairs = [(m.group(1), new_uuid()) for m in build_matches]

    # 1. A PBXBuildFile entry per target, each after the anchor's own.
    for match, (_, build_id) in zip(build_matches, pairs):
        text = text.replace(
            match.group(0),
            match.group(0)
            + f"\n\t\t{build_id} /* {new_name} in Sources */ = "
            f"{{isa = PBXBuildFile; fileRef = {file_id} /* {new_name} */; }};",
            1,
        )

    # 2. PBXFileReference entry.
    ref_re = re.compile(
        r"^\t\t" + anchor_file_id + r" /\* " + re.escape(anchor) + r" \*/ = \{isa = PBXFileReference;.*$",
        re.M,
    )
    ref_match = ref_re.search(text)
    if not ref_match:
        print(f"anchor {anchor} not found in PBXFileReference section")
        return 1
    text = text.replace(
        ref_match.group(0),
        ref_match.group(0)
        + f"\n\t\t{file_id} /* {new_name} */ = {{isa = PBXFileReference; "
        f"lastKnownFileType = sourcecode.swift; path = {new_name}; sourceTree = \"<group>\"; }};",
        1,
    )

    # 3. Group children list.
    child = f"\t\t\t\t{anchor_file_id} /* {anchor} */,"
    if child not in text:
        print("anchor not found in any group children list")
        return 1
    text = text.replace(child, child + f"\n\t\t\t\t{file_id} /* {new_name} */,", 1)

    # 4. Every Sources build phase the anchor appears in.
    added_to = 0
    for anchor_build_id, build_id in pairs:
        source = f"\t\t\t\t{anchor_build_id} /* {anchor} in Sources */,"
        if source not in text:
            continue
        text = text.replace(source, source + f"\n\t\t\t\t{build_id} /* {new_name} in Sources */,", 1)
        added_to += 1

    if added_to == 0:
        print("anchor not found in any Sources build phase")
        return 1

    PBXPROJ.write_text(text)
    print(f"added {new_name} next to {anchor} in {added_to} target(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
