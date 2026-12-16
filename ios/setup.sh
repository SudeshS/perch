#!/bin/sh
# Generates Perch.xcodeproj from project.yml. Run once after cloning, and after adding files.
set -e
cd "$(dirname "$0")"
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "Installing XcodeGen with Homebrew…"
  brew install xcodegen
fi
xcodegen generate
open Perch.xcodeproj
