#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Resolve the fixed local Manager validation bundle identifier."""

import argparse
import os


VALIDATION_BUNDLE_ID = "org.exhibitos.manager.validation"


def require_validation_bundle_id(actual, *, error=ValueError):
    if actual != VALIDATION_BUNDLE_ID:
        displayed = "<missing>" if actual is None else repr(actual)
        raise error(f"Validation bundle identifier: expected {VALIDATION_BUNDLE_ID!r}, actual {displayed}")
    return VALIDATION_BUNDLE_ID


def resolve_validation_bundle_id(override=None):
    return require_validation_bundle_id(VALIDATION_BUNDLE_ID if override is None else override)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--validation-bundle-id")
    parser.add_argument("command", nargs=argparse.REMAINDER,
                        help="After --, run the validation build command once identity is resolved.")
    args = parser.parse_args()
    try:
        identity = resolve_validation_bundle_id(args.validation_bundle_id)
        if not args.command:
            print(identity)
            return
        if args.command[0] != "--" or len(args.command) < 2:
            parser.error("Pass the build command after --")
        command = args.command[1:]
        os.execvp(command[0], command)
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
