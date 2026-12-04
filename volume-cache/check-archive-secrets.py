#!/usr/bin/env python3
"""Reject literal configured credential values before snapshot publication."""
import gzip
import os
import sys

names = ("READ_ID", "READ_SECRET", "WRITE_ID", "WRITE_SECRET", "SIGNING_KEY")
needles = {os.environ.get(name, "").encode() for name in names} - {b""}
overlap = max(map(len, needles), default=1) - 1
for path in sys.argv[1:]:
    tail = b""
    with gzip.open(path, "rb") as archive:
        while chunk := archive.read(1024 * 1024):
            data = tail + chunk
            if any(value in data for value in needles):
                print("CACHE_CREDENTIAL_PRESENT", file=sys.stderr)
                sys.exit(3)
            tail = data[-overlap:] if overlap else b""
print("CACHE_CREDENTIAL_SCAN_PASSED")
