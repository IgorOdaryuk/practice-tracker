#!/bin/zsh
# Usage: tool/bump_version.sh 1.0.7 16
# Writes the version into pubspec.yaml AND lib/data/analytics.dart together, then checks they agree.
set -e
[ $# -eq 2 ] || { echo "usage: $0 <version> <build>"; exit 1; }
V="$1"; B="$2"
cd "$(dirname "$0")/.."
sed -i '' -E "s/^version: .*/version: $V+$B/" pubspec.yaml
sed -i '' -E "s/(static const appVersion = ')[^']*(')/\1$V\2/; s/(static const appBuild = ')[^']*(')/\1$B\2/" lib/data/analytics.dart
grep -qx "version: $V+$B" pubspec.yaml || { echo "pubspec not updated"; exit 1; }
grep -q "appVersion = '$V'" lib/data/analytics.dart && grep -q "appBuild = '$B'" lib/data/analytics.dart || { echo "analytics not updated"; exit 1; }
echo "version $V+$B written to pubspec.yaml and analytics.dart"
