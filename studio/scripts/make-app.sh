#!/bin/zsh
# Puts the built program into an app, signed for this Mac only. Opens nothing.
#   studio/scripts/make-app.sh FOLDER      after studio/scripts/build.sh; an app that is there already is left alone
#   AS_RELEASED=1 studio/scripts/make-app.sh FOLDER      as PHYZOME gives it away, under its own name. For PHYZOME itself: a changed
#                                                        version keeps a name of its own, see TRADEMARKS.md
set -eu
folder=${1:?"studio/scripts/make-app.sh FOLDER"}; folder=${folder:A}
source "${0:A:h}/common.sh"
[[ -x $build/studio ]] || { print -u2 "studio/scripts/build.sh first"; exit 1 }
of_brand() { sed -n "s/^pub const $1: str = \"\(.*\)\"\$/\1/p" core/brand/src/brand.blood }
name=$(of_brand APP); [[ ${AS_RELEASED:-} == 1 ]] || name+=" (own build)"
app="$folder/$name.app"
[[ ! -e $app ]] || { print -u2 "$app is there already"; exit 1 }
least=$(otool -l "$build/studio" | awk '/LC_BUILD_VERSION/ { found = 1 } found && $1 == "minos" { print $2; exit }')
inside=$app/Contents list=$app/Contents/Info.plist
mkdir -p "$inside/MacOS" "$inside/Resources/Licences"
cat "$build/studio" > "$inside/MacOS/$(of_brand NAME)"; chmod 755 "$inside/MacOS/$(of_brand NAME)"
cat "studio/app/icon/$(of_brand ICON)" > "$inside/Resources/PHYZOME.icns"
sed "s/@LEAST@/$least/" studio/app/Info.plist > "$list"
plutil -replace CFBundleExecutable -string "$(of_brand NAME)" "$list"
plutil -replace CFBundleName -string "$name" "$list"
plutil -replace CFBundleDisplayName -string "$name" "$list"
if [[ ${AS_RELEASED:-} != 1 ]]; then
    plutil -replace CFBundleIdentifier -string org.example.phyzome-studio "$list"
    plutil -replace LSEnvironment.PHYZOME_SONGS_FOLDER -string "PHYZOME own build" "$list"
    plutil -replace LSEnvironment.PHYZOME_CALLED -string "own build" "$list"
fi
plutil -lint -s "$list"
python3 -I studio/scripts/manual-pages.py studio/manual "$inside/Resources/manual" "$(of_brand NAME)" "$(sed -n 's/^const BETA: str = "\(.*\)"$/\1/p' studio/app/src/beta.blood)"
cp LICENSE NOTICE TRADEMARKS.md studio/THIRD-PARTY-NOTICES.md core/command/licences/* "$inside/Resources/Licences/"
codesign --force --sign - --options runtime --entitlements studio/app/PHYZOME.entitlements "$app"
codesign --verify --deep --strict "$app"
print "$app is ready"
