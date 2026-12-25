#!/usr/bin/env bash
# Install ActionHouse and its companion plugin addons from this checkout into
# the WoW Forever client. The file set mirrors what the release workflow
# packages: .pkgmeta's `ignore:` list is the single source of truth for what ships.
set -euo pipefail

src="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
default_root="/home/computing/Games/battlenet/pfx/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns"
root="${WOW_FOREVER_ADDONS:-$default_root}"
dst="$root/ActionHouse"
auctionator_src="$src/ActionHouse_Auctionator"
auctionator_dst="$root/ActionHouse_Auctionator"
cheap_upgrades_src="$src/ActionHouse_CheapUpgrades"
cheap_upgrades_dst="$root/ActionHouse_CheapUpgrades"
deal_finder_src="$src/ActionHouse_DealFinder"
deal_finder_dst="$root/ActionHouse_DealFinder"

# Build rsync excludes from .pkgmeta (fallback below if it is missing).
excludes=()
if [[ -f "$src/.pkgmeta" ]]; then
    while IFS= read -r item; do
        [[ -n "$item" ]] && excludes+=("--exclude=$item")
    done < <(awk '/^ignore:/{f=1;next} f&&/^[[:space:]]*-[[:space:]]/{print $2; next} f&&/^[^[:space:]]/{f=0}' "$src/.pkgmeta")
fi
if [[ ${#excludes[@]} -eq 0 ]]; then
    excludes=(--exclude=.git --exclude=.github --exclude=.gitignore --exclude=.pkgmeta
              --exclude=.selene.toml --exclude=stylua.toml --exclude=install.sh
              --exclude=release.sh --exclude=AGENTS.md --exclude=INPUT.md
              --exclude=tests --exclude=dist --exclude=.release
              --exclude=ActionHouse_Auctionator --exclude=ActionHouse_CheapUpgrades
              --exclude=ActionHouse_DealFinder)
fi
excludes+=(--exclude=.git --exclude=ActionHouse_Auctionator --exclude=ActionHouse_CheapUpgrades --exclude=ActionHouse_DealFinder)

if [[ "${1:-}" == "--link" ]]; then
    mkdir -p "$root"
    rm -rf "$dst" "$auctionator_dst" "$cheap_upgrades_dst" "$deal_finder_dst"
    ln -s "$src" "$dst"
    ln -s "$auctionator_src" "$auctionator_dst"
    ln -s "$cheap_upgrades_src" "$cheap_upgrades_dst"
    ln -s "$deal_finder_src" "$deal_finder_dst"
    echo "Linked $dst -> $src"
    echo "Linked $auctionator_dst -> $auctionator_src"
    echo "Linked $cheap_upgrades_dst -> $cheap_upgrades_src"
    echo "Linked $deal_finder_dst -> $deal_finder_src"
    echo "Note: --link exposes dev files (tests, .git) to the client; only the TOC is read."
else
    if [[ ! -d "$root" ]]; then
        echo "AddOns directory not found: $root" >&2
        echo "Set WOW_FOREVER_ADDONS to the _forever_/Interface/AddOns path." >&2
        exit 1
    fi
    rm -rf "$dst" "$auctionator_dst" "$cheap_upgrades_dst" "$deal_finder_dst"
    mkdir -p "$dst" "$auctionator_dst" "$cheap_upgrades_dst" "$deal_finder_dst"
    if command -v rsync >/dev/null 2>&1; then
        rsync -a "${excludes[@]}" "$src/" "$dst/"
        rsync -a "$auctionator_src/" "$auctionator_dst/"
        rsync -a "$cheap_upgrades_src/" "$cheap_upgrades_dst/"
        rsync -a "$deal_finder_src/" "$deal_finder_dst/"
    else
        tar -C "$src" -cf - "${excludes[@]/#/--exclude=}" . | tar -C "$dst" -xf -
        tar -C "$auctionator_src" -cf - . | tar -C "$auctionator_dst" -xf -
        tar -C "$cheap_upgrades_src" -cf - . | tar -C "$cheap_upgrades_dst" -xf -
        tar -C "$deal_finder_src" -cf - . | tar -C "$deal_finder_dst" -xf -
    fi
    echo "Installed to $dst, $auctionator_dst, $cheap_upgrades_dst, and $deal_finder_dst"
fi

echo "Then /reload (new folders are picked up by the UI reload) or restart the client, and enable ActionHouse and any optional companion addons you want in the AddOns list. ActionHouse: Deal Finder is disabled by default. Run /ahv status."
