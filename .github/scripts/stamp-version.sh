#!/usr/bin/env bash
# Write a release version into the TOC and the addon's runtime version.
set -euo pipefail

version="${1:-}"
if [[ ! "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
    echo "Version must be a plain major.minor.patch tag without a 'v' prefix, got: '$version'" >&2
    exit 1
fi

cd "$(git rev-parse --show-toplevel)"

if [[ "$(grep -c '^## Version:' ActionHouse.toc)" -ne 1 ]]; then
    echo "Expected exactly one '## Version:' line in ActionHouse.toc" >&2
    exit 1
fi
if [[ "$(grep -c '^ns\.version = ' Core.lua)" -ne 1 ]]; then
    echo "Expected exactly one 'ns.version =' assignment in Core.lua" >&2
    exit 1
fi

sed -i -E "s/^## Version:.*/## Version: ${version}/" ActionHouse.toc
sed -i -E "s/^ns\.version = .*/ns.version = \"${version}\"/" Core.lua

grep -qx "## Version: ${version}" ActionHouse.toc
grep -qx "ns.version = \"${version}\"" Core.lua
echo "Stamped ActionHouse ${version} into ActionHouse.toc and Core.lua"
