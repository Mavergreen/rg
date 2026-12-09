#!/bin/sh
# platform: host-agnostic -- shipyard's stage_product.sh, build_component_pkg.sh and set_install_floor.sh make the pkg
#   usage: package.sh     archives the gated rg, its man page and completions as
#          dist/rg-<version>-macos-x86_64.tar.gz, then derives dist/rg-<version>.pkg from it, with the updater
set -eu
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"; export REPO_ROOT
. "$REPO_ROOT/build/versions.sh"
# platform: without it, a Mac's cp carries AppleDouble ._ files into the payload
COPYFILE_DISABLE=1; export COPYFILE_DISABLE
OUT="$WORK/out"
[ -x "$OUT/bin/rg" ] || { echo "package: no $OUT/bin/rg -- run build/build.sh first" >&2; exit 1; }
sh "$REPO_ROOT/build/gate.sh" "$OUT/bin/rg"
if [ -s "$REPO_ROOT/VERSION" ]; then VER="$(tr -d "[:space:]" < "$REPO_ROOT/VERSION")"; else VER="$(sh "$SHIPYARD_SCRIPTS/release-version.sh" --root "$REPO_ROOT" --product rg --mode "$(sh "$SHIPYARD_SCRIPTS/release-mode.sh")")"; fi

pr="$WORK/pkgroot"; scr="$WORK/pkg-scripts"; comp="$WORK/$SHORT-component.pkg"
rm -rf "$pr" "$scr" "$comp"
mkdir -p "$pr" "$REPO_ROOT/dist"
rm -f "$REPO_ROOT"/dist/"$SHORT"-*.pkg "$REPO_ROOT"/dist/"$SHORT"-*-macos-x86_64.tar.gz
# spec: SKILL.md "Standalone archive" -- the archive first, from the gated tree alone; the pkg is derived from it
sa="$WORK/saroot"; rm -rf "$sa"
mkdir -p "$sa$PREFIX"
cp -R "$OUT/." "$sa$PREFIX"
find "$sa" -name '._*' -delete
archive="$REPO_ROOT/dist/$SHORT-$VER-macos-x86_64.tar.gz"
sh "$SHIPYARD_SCRIPTS/stage_standalone.sh" "$sa" "$SHORT" "$VER" x86_64 "$archive"
rm -rf "$sa"
sh "$SHIPYARD_SCRIPTS/stage_pkg_from_archive.sh" --repo "$REPO_ROOT" "$archive" \
  "$REPO_ROOT/packaging/$SHORT.standalone-bundled" "$pr"
app="$(sh "$REPO_ROOT/build/build-updater.sh" "$VER" "$WORK/updater")"
sh "$SHIPYARD_SCRIPTS/stage_product.sh" --stage "$pr" --product "$SHORT" --name "ripgrep for Mavericks" \
  --version "$VER" --scripts-out "$scr" --updater-app "$app"
sh "$SHIPYARD_SCRIPTS/build_component_pkg.sh" --root "$pr" --identifier "$IDENTIFIER" --version "$VER" \
  --install-location / --scripts "$scr" --out "$comp" >/dev/null
pkg="$REPO_ROOT/dist/$SHORT-$VER.pkg"
sh "$SHIPYARD_SCRIPTS/set_install_floor.sh" --identifier "$IDENTIFIER" --title "ripgrep for Mavericks $VER" \
  --component "$comp" --out "$pkg" --min-os 10.9.5 --host-arch x86_64 --require-scripts >/dev/null
rm -f "$comp"
sh "$SHIPYARD_SCRIPTS/assert_pkg_installs_in_place.sh" "$pkg"
sh "$SHIPYARD_SCRIPTS/build-info.sh" "$REPO_ROOT/dist/build-info-native.txt" \
  variant=native arch=x86_64 prefix="$PREFIX" pkg="$(basename "$pkg")" identifier="$IDENTIFIER" \
  ripgrep="$RG_VERSION" rust="$RUST_VERSION" target="$TARGET_TRIPLE"
echo ">> packaged $pkg"
