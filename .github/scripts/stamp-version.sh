#!/usr/bin/env bash
# Write a release version into the TOC and the addon's runtime version.
set -euo pipefail

version="${1:-}"
if [[ ! "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
    echo "Version must be a plain major.minor.patch tag without a 'v' prefix, got: '$version'" >&2
    exit 1
fi

cd "$(git rev-parse --show-toplevel)"

auctionator_toc="ActionHouse_Auctionator/ActionHouse_Auctionator.toc"
cheap_upgrades_toc="ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.toc"
deal_finder_toc="ActionHouse_DealFinder/ActionHouse_DealFinder.toc"
if [[ "$(grep -c '^## Version:' ActionHouse.toc)" -ne 1 ]]; then
    echo "Expected exactly one '## Version:' line in ActionHouse.toc" >&2
    exit 1
fi
if [[ "$(grep -c '^## Version:' "$auctionator_toc")" -ne 1 ]]; then
    echo "Expected exactly one '## Version:' line in $auctionator_toc" >&2
    exit 1
fi
if [[ "$(grep -c '^## Version:' "$cheap_upgrades_toc")" -ne 1 ]]; then
    echo "Expected exactly one '## Version:' line in $cheap_upgrades_toc" >&2
    exit 1
fi
if [[ "$(grep -c '^## Version:' "$deal_finder_toc")" -ne 1 ]]; then
    echo "Expected exactly one '## Version:' line in $deal_finder_toc" >&2
    exit 1
fi
if [[ "$(grep -c '^ns\.version = ' Core/Core.lua)" -ne 1 ]]; then
    echo "Expected exactly one 'ns.version =' assignment in Core/Core.lua" >&2
    exit 1
fi

sed -i -E "s/^## Version:.*/## Version: ${version}/" ActionHouse.toc "$auctionator_toc" "$cheap_upgrades_toc" "$deal_finder_toc"
sed -i -E "s/^ns\.version = .*/ns.version = \"${version}\"/" Core/Core.lua

grep -qx "## Version: ${version}" ActionHouse.toc
grep -qx "## Version: ${version}" "$auctionator_toc"
grep -qx "## Version: ${version}" "$cheap_upgrades_toc"
grep -qx "## Version: ${version}" "$deal_finder_toc"
grep -qx "ns.version = \"${version}\"" Core/Core.lua
echo "Stamped ActionHouse ${version} into ActionHouse.toc, $auctionator_toc, $cheap_upgrades_toc, $deal_finder_toc, and Core/Core.lua"
