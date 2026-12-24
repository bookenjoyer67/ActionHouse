#!/usr/bin/env bash
# Write a release version into the TOC and the addon's runtime version.
set -euo pipefail

version="${1:-}"
if [[ ! "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
    echo "Version must be a plain major.minor.patch tag without a 'v' prefix, got: '$version'" >&2
    exit 1
fi

cd "$(git rev-parse --show-toplevel)"

plugin_toc="ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.toc"
if [[ "$(grep -c '^## Version:' ActionHouse.toc)" -ne 1 ]]; then
    echo "Expected exactly one '## Version:' line in ActionHouse.toc" >&2
    exit 1
fi
if [[ "$(grep -c '^## Version:' "$plugin_toc")" -ne 1 ]]; then
    echo "Expected exactly one '## Version:' line in $plugin_toc" >&2
    exit 1
fi
if [[ "$(grep -c '^ns\.version = ' Core.lua)" -ne 1 ]]; then
    echo "Expected exactly one 'ns.version =' assignment in Core.lua" >&2
    exit 1
fi

sed -i -E "s/^## Version:.*/## Version: ${version}/" ActionHouse.toc "$plugin_toc"
sed -i -E "s/^ns\.version = .*/ns.version = \"${version}\"/" Core.lua

grep -qx "## Version: ${version}" ActionHouse.toc
grep -qx "## Version: ${version}" "$plugin_toc"
grep -qx "ns.version = \"${version}\"" Core.lua
echo "Stamped ActionHouse ${version} into ActionHouse.toc, $plugin_toc, and Core.lua"
