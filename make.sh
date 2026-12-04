#!/bin/bash
# make.sh sources/NAME.sh
#
# Takes one of Apple's toolchains as Apple ships it (a source: sources/NAME.sh says where its
# archives are and what they must hash to), unpacks it whole, and splits it into parts: each a
# NAME-VERSION.tar.xz in out/SOURCE-VERSION/, with manifest.txt (part, bytes, SHA-256) beside
# them. Which file goes into which part is said by the source's rules (parts/SOURCE.txt).
#
# - Every file of the source goes into exactly one part: the first rule that matches it. A file
#   that no rule matches stops the script, and so does a rule that matches nothing: a new
#   version of Apple's can neither lose a file nor keep a rule that means nothing any more.
# - A part named NAME-{arch} is made twice, NAME-arm64 and NAME-x86_64: its universal files are
#   thinned to the one architecture (ditto --arch; each slice keeps its signature), the others
#   are in both.
# - The archives are the same on every run: the files in the order of their names, with one
#   time and one owner, no extended attributes, and xz with settings that are said here.
#
# What is downloaded is kept in work/downloads (named by its SHA-256) and what is unpacked in
# work/SOURCE-VERSION/tree: a second run splits again without either. Remove work/ to start over.
# Needs macOS (pkgutil, aa, hdiutil, ditto) and nothing that is not part of it.
set -euo pipefail
export LC_ALL=C
export COPYFILE_DISABLE=1

here="$(cd "$(dirname "$0")" && pwd)"
[ $# -eq 1 ] && [ -f "$1" ] || { echo "usage: make.sh sources/NAME.sh" >&2; exit 2; }

# A source says: NAME, VERSION, KIND (pkg: Apple's installer packages, their payloads laid over
# each other; asset: an encrypted asset that holds a disk image, with KEY and TAKE, the
# directory of the image that is the toolchain), ARCHIVES (a line each: URL SHA-256) and RULES.
KEY="" TAKE="" REVISION=""
. "$1"

work="$here/work/$NAME-$VERSION"
tree="$work/tree"
out="$here/out/$NAME-$VERSION"
downloads="$here/work/downloads"
mkdir -p "$work" "$downloads"

say() { printf '%s\n' "$*" >&2; }
fail() { say "make.sh: $*"; exit 1; }

sha256_of() { /usr/bin/shasum -a 256 "$1" | cut -d ' ' -f 1; }

# One time for every file, so that an archive does not say when it was made.
set_times() { find "$1" -exec touch -h -t 202001010000 {} +; }

# ---- Download ----------------------------------------------------------------------------------

archives=()
while read -r url sha; do
    [ -n "$url" ] || continue
    file="$downloads/$sha"
    if [ ! -f "$file" ]; then
        say "downloading $url"
        /usr/bin/curl -fL --progress-bar -o "$file.part" "$url"
        found="$(sha256_of "$file.part")"
        [ "$found" = "$sha" ] || fail "$url is not what it was: its SHA-256 is $found, and $sha is expected"
        mv "$file.part" "$file"
    fi
    archives+=("$file")
done <<EOF
$ARCHIVES
EOF
[ ${#archives[@]} -gt 0 ] || fail "$1 names no archive"

# ---- Unpack ------------------------------------------------------------------------------------

mount=""
detach() { [ -z "$mount" ] || /usr/bin/hdiutil detach -quiet -force "$mount" || true; }
trap detach EXIT

if [ ! -f "$work/tree.done" ]; then
    say "unpacking $NAME $VERSION"
    rm -rf "$tree" "$work/unpack"
    mkdir -p "$tree" "$work/unpack"
    case "$KIND" in
    pkg)
        # Expanded, not installed: a payload is the files as they would lie under /.
        for archive in "${archives[@]}"; do
            rm -rf "$work/unpack/package"
            /usr/sbin/pkgutil --expand-full "$archive" "$work/unpack/package"
            /usr/bin/ditto "$work/unpack/package/Payload" "$tree"
        done
        ;;
    asset)
        # The archive is encrypted and written as a patch of nothing; what it unpacks to is a
        # disk image, which is attached (that needs no sudo), copied from and detached.
        mkdir -p "$work/unpack/nothing" "$work/unpack/asset" "$work/unpack/mount"
        /usr/bin/aa patch -i "${archives[0]}" -key-value "base64:$KEY" -src "$work/unpack/nothing" -dst "$work/unpack/asset"
        image="$(find "$work/unpack/asset/AssetData/Restore" -name '*.dmg' | head -1)"
        [ -n "$image" ] || fail "the asset holds no disk image"
        mount="$work/unpack/mount"
        /usr/bin/hdiutil attach -quiet -readonly -nobrowse -noverify -mountpoint "$mount" "$image"
        /usr/bin/ditto "$mount/$TAKE" "$tree/$TAKE"
        detach
        mount=""
        ;;
    *)
        fail "KIND is \"$KIND\": pkg or asset"
        ;;
    esac
    rm -rf "$work/unpack"
    find "$tree" -name .DS_Store -delete
    set_times "$tree"
    touch "$work/tree.done"
fi

# ---- Which file goes into which part -----------------------------------------------------------

lists="$work/lists"
rm -rf "$lists"
mkdir -p "$lists"
(cd "$tree" && find . \( -type f -o -type l \) | sed 's|^\./||' | sort) > "$work/files"

# A rule is "PATTERN PART". A pattern is a path of the tree: * is any run of characters within
# a name, ** any run at all; it matches the file or directory of that path and all inside it.
awk -v dir="$lists" '
function regex(glob,    r) {
    r = glob
    if (r ~ /[][(){}^$|\\?]/) { printf "rules: %s has a character a pattern cannot have\n", glob > "/dev/stderr"; bad = 1 }
    gsub(/[.]/, "[.]", r)
    gsub(/[+]/, "[+]", r)
    gsub(/\*\*/, "\001", r)
    gsub(/\*/, "[^/]*", r)
    gsub(/\001/, ".*", r)
    return "^" r "(/.*)?$"
}
NR == FNR {
    sub(/#.*/, "")
    if (NF == 2) { n++; pattern[n] = $1; expression[n] = regex($1); part[n] = $2 }
    else if (NF) { printf "rules, line %d: PATTERN PART is expected\n", FNR > "/dev/stderr"; bad = 1 }
    next
}
{
    for (i = 1; i <= n; i++) {
        if ($0 ~ expression[i]) { used[i]++; print > (dir "/" part[i] ".list"); next }
    }
    print > (dir "/unmatched")
}
END {
    for (i = 1; i <= n; i++) if (!used[i]) print pattern[i] > (dir "/unused")
    exit bad
}' "$here/$RULES" "$work/files"

if [ -s "$lists/unmatched" ]; then
    say "files of $NAME $VERSION that no rule of $RULES matches ($(wc -l < "$lists/unmatched" | tr -d ' ')):"
    head -40 "$lists/unmatched" >&2
    exit 1
fi
if [ -s "$lists/unused" ]; then
    say "rules of $RULES that match nothing in $NAME $VERSION:"
    cat "$lists/unused" >&2
    exit 1
fi

# ---- The archives ------------------------------------------------------------------------------

# archive DIRECTORY LIST PART: the files of the list, as they lie in the directory.
archive() {
    local file="$out/$3-$VERSION.tar.xz"
    say "  $3"
    (cd "$1" && /usr/bin/tar -c -J --options 'xz:compression-level=9,xz:threads=8' --format gnutar \
        --no-mac-metadata --no-xattrs --no-acls --no-fflags --uid 0 --gid 0 --uname root --gname wheel \
        -n -T "$2" -f "$file")
    printf '%s %s %s\n' "$3" "$(stat -f %z "$file")" "$(sha256_of "$file")" >> "$out/manifest.txt"
}

rm -rf "$out" "$work/stage"
mkdir -p "$out"
say "making the parts of $NAME $VERSION"
for list in "$lists"/*.list; do
    part="$(basename "$list" .list)"
    case "$part" in
    *-\{arch\})
        base="${part%-\{arch\}}"
        stage="$work/stage/$base"
        mkdir -p "$stage/universal"
        (cd "$tree" && /usr/bin/tar -cf - -n -T "$list") | (cd "$stage/universal" && /usr/bin/tar -xf -)
        for arch in arm64 x86_64; do
            /usr/bin/ditto --arch "$arch" "$stage/universal" "$stage/$arch"
            set_times "$stage/$arch"
            archive "$stage/$arch" "$list" "$base-$arch"
        done
        rm -rf "$stage"
        ;;
    *)
        archive "$tree" "$list" "$part"
        ;;
    esac
done
rm -rf "$work/stage"
sort -o "$out/manifest.txt" "$out/manifest.txt"

say ""
awk '{ printf "%8.1f MB  %s\n", $2 / 1e6, $1; total += $2 } END { printf "%8.1f MB  all parts\n", total / 1e6 }' "$out/manifest.txt" >&2
say "in $out"
