#!/usr/bin/env python3
"""Validate trusted volume snapshots before root extraction."""
import posixpath
import sys
import tarfile

def validate(path):
    seen = {}
    ancestors = set()
    with tarfile.open(path, "r|gz") as archive:
        for member in archive:
            name = member.name
            parts = name.split("/")
            if name.startswith("/") or ".." in parts:
                raise ValueError(f"unsafe member path: {name!r}")
            name = posixpath.normpath(name)
            if name in seen:
                raise ValueError(f"duplicate member: {name!r}")
            parent = posixpath.dirname(name)
            while parent not in ("", "."):
                ancestors.add(parent)
                if parent in seen and seen[parent] != "directory":
                    raise ValueError(f"non-directory ancestor: {parent!r}")
                parent = posixpath.dirname(parent)
            if member.isdir():
                kind = "directory"
            elif member.isfile():
                kind = "file"
            elif member.issym():
                # Nix store links can legitimately be absolute; never allow
                # archive members to descend through such links.
                kind = "symlink"
            elif member.islnk():
                target = posixpath.normpath(member.linkname)
                if member.linkname.startswith("/") or ".." in member.linkname.split("/") or seen.get(target) not in ("file", "hardlink"):
                    raise ValueError(f"unsafe hardlink: {name!r}")
                kind = "hardlink"
            else:
                raise ValueError(f"unsupported member: {name!r}")
            if kind != "directory" and name in ancestors:
                raise ValueError(f"member replaces ancestor: {name!r}")
            seen[name] = kind

if __name__ == "__main__":
    try:
        for path in sys.argv[1:]:
            validate(path)
    except (ValueError, OSError, tarfile.TarError) as error:
        print(f"CACHE_MEMBER: {error}", file=sys.stderr)
        sys.exit(3)
