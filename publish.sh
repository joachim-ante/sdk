#!/bin/bash
# publish.sh sources/NAME.sh
#
# Puts the parts make.sh made of a source into a release of this repository, SOURCE-VERSION
# (with -rREVISION where the source says one), each part an asset of it, and says the address
# and the SHA-256 of every part: what a program that downloads one is written with.
#
# An asset that is there is never replaced: whoever names it by its address has the SHA-256 it
# had. Parts that are split another way are another release: REVISION in the source.
# Needs gh, signed in to an account that may write to the repository.
set -euo pipefail
export LC_ALL=C

here="$(cd "$(dirname "$0")" && pwd)"
[ $# -eq 1 ] && [ -f "$1" ] || { echo "usage: publish.sh sources/NAME.sh" >&2; exit 2; }
REVISION=""
. "$1"

out="$here/out/$NAME-$VERSION"
tag="$NAME-$VERSION${REVISION:+-r$REVISION}"
[ -s "$out/manifest.txt" ] || { echo "publish.sh: $out has no manifest.txt: make.sh $1 makes it" >&2; exit 1; }
repository="$(cd "$here" && gh repo view --json nameWithOwner --jq .nameWithOwner)"

if ! gh release view "$tag" --repo "$repository" > /dev/null 2>&1; then
    gh release create "$tag" --repo "$repository" --title "$NAME $VERSION${REVISION:+ (revision $REVISION)}" \
        --notes "The parts of Apple's $NAME $VERSION, as make.sh splits them (parts/$NAME.txt at this tag)." > /dev/null
fi

# The assets the release has already are left as they are; the others are uploaded.
have="$(gh api "repos/$repository/releases/tags/$tag" --paginate --jq '.assets[].name')"
upload=()
while read -r part size sha; do
    file="$part-$VERSION.tar.xz"
    if printf '%s\n' "$have" | grep -q -x -F "$file"; then
        echo "$file is in the release already: left as it is" >&2
    else
        upload+=("$out/$file")
    fi
done < "$out/manifest.txt"
if [ ${#upload[@]} -gt 0 ]; then
    gh release upload "$tag" --repo "$repository" "${upload[@]}" >&2
fi

# Every part by the address it is downloaded from, its size and what it hashes to: the rows of
# a program's table of what it downloads.
names="$(gh api "repos/$repository/releases/tags/$tag" --paginate --jq '.assets[].name')"
echo "$tag"
while read -r part size sha; do
    file="$part-$VERSION.tar.xz"
    printf '%s\n' "$names" | grep -q -x -F "$file" || { echo "publish.sh: $file is not in the release" >&2; exit 1; }
    printf '%s\n    https://github.com/%s/releases/download/%s/%s\n    sha256 %s  (%.1f MB)\n' \
        "$file" "$repository" "$tag" "$file" "$sha" "$(echo "$size" | awk '{ print $1 / 1e6 }')"
done < "$out/manifest.txt"
