#!/bin/zsh
# Build a 3D scan from photos with Apple Object Capture (RealityKit PhotogrammetrySession).
#   ./build_scan.sh <photo_folder> <output.usdz | output_folder> [full|raw|medium|reduced|preview] [masks]
# Needs the Xcode licence accepted once (sudo xcodebuild -license accept) so the Swift tool can be compiled.
set -e
HERE=${0:A:h}
BIN=$HERE/.build/BuildScan
if [[ ! -x $BIN || $HERE/main.swift -nt $BIN ]]; then
  mkdir -p $HERE/.build
  xcrun swiftc -O -o $BIN $HERE/main.swift -framework RealityKit
fi
exec $BIN "$@"
