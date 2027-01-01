#!/usr/bin/env bash
# Verify that a packaged ActionHouse zip contains all addon folders and no dev files.
# Usage: verify-package.sh <zip> [expected-version]
set -euo pipefail

zipfile="${1:-}"
expected_version="${2:-}"
if [[ -z "$zipfile" || ! -f "$zipfile" ]]; then
    echo "Usage: $0 <zip> [expected-version]" >&2
    exit 1
fi

entries="$(unzip -Z1 "$zipfile")"

if grep -Eq '(^/|(^|/)\.\.(/|$))' <<< "$entries"; then
    echo "Package contains an absolute or parent-relative path" >&2
    exit 1
fi

top_levels="$(awk -F/ 'NF { print $1 }' <<< "$entries" | sort -u)"
expected_levels=$'ActionHouse\nActionHouse_Auctionator\nActionHouse_CheapUpgrades\nActionHouse_DealFinder'
if [[ "$top_levels" != "$expected_levels" ]]; then
    echo "Package must contain ActionHouse/, ActionHouse_Auctionator/, ActionHouse_CheapUpgrades/, and ActionHouse_DealFinder/ at the top level, got:" >&2
    printf '%s\n' "$top_levels" >&2
    exit 1
fi

for required in \
    ActionHouse/ActionHouse.toc \
    ActionHouse/Bindings.xml \
    ActionHouse/Core/Core.lua \
    ActionHouse_Auctionator/ActionHouse_Auctionator.toc \
    ActionHouse_Auctionator/Auctionator.lua \
    ActionHouse_Auctionator/Scan.lua \
    ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.toc \
    ActionHouse_CheapUpgrades/UpgradeModel.lua \
    ActionHouse_CheapUpgrades/UpgradePage.lua \
    ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.lua \
    ActionHouse_DealFinder/ActionHouse_DealFinder.toc \
    ActionHouse_DealFinder/Deals.lua \
    ActionHouse_DealFinder/Disenchant.lua \
    ActionHouse_DealFinder/ActionHouse_DealFinder.lua; do
    if ! grep -Fxq "$required" <<< "$entries"; then
        echo "Package is missing required file: $required" >&2
        exit 1
    fi
done

forbidden='(^|/)\.git(/|$)|(^|/)\.github(/|$)|(^|/)\.pkgmeta$|(^|/)\.gitignore$|(^|/)\.selene\.toml$|(^|/)stylua\.toml$|(^|/)install\.sh$|(^|/)release\.sh$|(^|/)AGENTS\.md$|(^|/)INPUT\.md$|(^|/)\.release-notes\.md$|(^|/)\.release-pkgmeta\.yaml$|^ActionHouse/(tests|dist|scripts)(/|$)|^ActionHouse/(ActionHouse_Auctionator|ActionHouse_CheapUpgrades|ActionHouse_DealFinder)(/|$)'
if grep -Eq "$forbidden" <<< "$entries"; then
    echo "Package contains files that must not ship:" >&2
    grep -E "$forbidden" <<< "$entries" >&2
    exit 1
fi

verify_toc() {
    local addon="$1"
    local toc_path="$addon/$addon.toc"
    local toc
    toc="$(unzip -p "$zipfile" "$toc_path" | tr -d '\r')"

    local toc_files=()
    local line
    while IFS= read -r line; do
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        [[ -z "$line" || "$line" == \#* ]] && continue
        if [[ "$line" == *" "* || "$line" == *$'\t'* ]]; then
            echo "Unsupported TOC entry with inline arguments in $toc_path: $line" >&2
            exit 1
        fi
        toc_files+=("$line")
        if ! grep -Fxq "$addon/$line" <<< "$entries"; then
            echo "TOC $toc_path lists a file missing from the package: $line" >&2
            exit 1
        fi
    done <<< "$toc"

    local toc_lua
    local zip_lua
    toc_lua="$(printf '%s\n' "${toc_files[@]}" | grep '\.lua$' | sort)"
    zip_lua="$(grep "^$addon/.*\.lua$" <<< "$entries" | sed "s#^$addon/##" | sort)"
    if [[ "$toc_lua" != "$zip_lua" ]]; then
        echo "Packaged Lua files and TOC entries do not match for $addon" >&2
        diff -u <(printf '%s\n' "$toc_lua") <(printf '%s\n' "$zip_lua") >&2 || true
        exit 1
    fi

    TOC_ENTRY_COUNT="${#toc_files[@]}"
}

verify_toc ActionHouse
actionhouse_entries="$TOC_ENTRY_COUNT"
verify_toc ActionHouse_Auctionator
auctionator_entries="$TOC_ENTRY_COUNT"
verify_toc ActionHouse_CheapUpgrades
cheap_upgrades_entries="$TOC_ENTRY_COUNT"
verify_toc ActionHouse_DealFinder
deal_finder_entries="$TOC_ENTRY_COUNT"

deal_finder_default_state="$(unzip -p "$zipfile" ActionHouse_DealFinder/ActionHouse_DealFinder.toc | tr -d '\r' | sed -n -E 's/^## DefaultState:[[:space:]]*//p')"
if [[ "$deal_finder_default_state" != "disabled" ]]; then
    echo "ActionHouse_DealFinder must be disabled by default (DefaultState: disabled), got: '$deal_finder_default_state'" >&2
    exit 1
fi

toc_version="$(unzip -p "$zipfile" ActionHouse/ActionHouse.toc | tr -d '\r' | sed -n -E 's/^## Version:[[:space:]]*//p')"
core_version="$(unzip -p "$zipfile" ActionHouse/Core/Core.lua | tr -d '\r' | sed -n -E 's/^ns\.version = "([^"]+)"$/\1/p')"
auctionator_version="$(unzip -p "$zipfile" ActionHouse_Auctionator/ActionHouse_Auctionator.toc | tr -d '\r' | sed -n -E 's/^## Version:[[:space:]]*//p')"
cheap_upgrades_version="$(unzip -p "$zipfile" ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.toc | tr -d '\r' | sed -n -E 's/^## Version:[[:space:]]*//p')"
deal_finder_version="$(unzip -p "$zipfile" ActionHouse_DealFinder/ActionHouse_DealFinder.toc | tr -d '\r' | sed -n -E 's/^## Version:[[:space:]]*//p')"
if [[ -z "$toc_version" || "$toc_version" != "$core_version" ]]; then
    echo "Version mismatch in ActionHouse: TOC='$toc_version', Core/Core.lua='$core_version'" >&2
    exit 1
fi
if [[ -z "$auctionator_version" || "$auctionator_version" != "$toc_version" ]]; then
    echo "Version mismatch between ActionHouse ('$toc_version') and ActionHouse_Auctionator ('$auctionator_version')" >&2
    exit 1
fi
if [[ -z "$cheap_upgrades_version" || "$cheap_upgrades_version" != "$toc_version" ]]; then
    echo "Version mismatch between ActionHouse ('$toc_version') and ActionHouse_CheapUpgrades ('$cheap_upgrades_version')" >&2
    exit 1
fi
if [[ -z "$deal_finder_version" || "$deal_finder_version" != "$toc_version" ]]; then
    echo "Version mismatch between ActionHouse ('$toc_version') and ActionHouse_DealFinder ('$deal_finder_version')" >&2
    exit 1
fi
if [[ -n "$expected_version" && "$toc_version" != "$expected_version" ]]; then
    echo "Packaged version '$toc_version' does not match expected '$expected_version'" >&2
    exit 1
fi

cf_project="$(unzip -p "$zipfile" ActionHouse/ActionHouse.toc | tr -d '\r' | sed -n -E 's/^## X-Curse-Project-ID:[[:space:]]*//p')"
if [[ "$cf_project" != "1827802" ]]; then
    echo "Unexpected CurseForge project ID in TOC: '$cf_project' (expected 1827802)" >&2
    exit 1
fi

echo "Verified $zipfile: ActionHouse + ActionHouse_Auctionator + ActionHouse_CheapUpgrades + ActionHouse_DealFinder ${toc_version}, $actionhouse_entries + $auctionator_entries + $cheap_upgrades_entries + $deal_finder_entries TOC entries, CurseForge project ${cf_project}"
