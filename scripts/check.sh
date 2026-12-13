#!/bin/sh
# Format and lint the files in the current folder. Used by the commit check and by CI.
set -e
swift format lint --strict --recursive Package.swift Sources Tests
swiftlint --strict --quiet
