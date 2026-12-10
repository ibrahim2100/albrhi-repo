#!/bin/bash
# Build and publish the suite from this Mac: the steps of .github/workflows/buildsuite.yml, for when
# GitHub's macOS queue is slow or refuses the job. Keep the two in step.
#
#   tools/publish-local.sh --dry-run   build everything and the index; nothing leaves this machine
#   tools/publish-local.sh             the same, then push main, release v<suite version>, update the source
#   LEAVE_CI=1 tools/publish-local.sh  the same, cancelling no GitHub run (a queued one runs later and rebuilds the index)
#
# Builds from a fresh worktree of HEAD, so what is published is what is committed.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
REPO=ibrahim2100/albrhi-repo
REPO_URL=https://ibrahim2100.github.io/albrhi-repo
ROOTLESS_THEOS=${ROOTLESS_THEOS:-$HOME/theos}
ROOTHIDE_THEOS=${ROOTHIDE_THEOS:-$HOME/theos-roothide}
export PATH="/opt/homebrew/opt/make/libexec/gnubin:$PATH"

DRY=0
[ "${1:-}" = "--dry-run" ] && DRY=1

die() { echo "publish-local: $*" >&2; exit 1; }
step() { echo; echo "==== $*"; }

cd "$ROOT"
[ -d "$ROOTLESS_THEOS/sdks" ] && [ -d "$ROOTHIDE_THEOS/sdks" ] || die "both Theos installs are needed"
[ -z "$(git status --porcelain)" ] || die "commit first: the tree has changes"
git fetch -q origin
SHA=$(git rev-parse HEAD)
git merge-base --is-ancestor origin/main HEAD || die "origin/main has commits this branch does not: rebase first"
VERSION=$(awk -F': *' '/^Version:/ {print $2; exit}' suite/control)
case "$VERSION" in *+*) die "$VERSION is a local build number" ;; esac
if git ls-remote --exit-code --tags origin "refs/tags/v$VERSION" >/dev/null 2>&1; then
    die "v$VERSION is already released"
fi

# A CI run that is already building would publish the same version; one still queued is cancelled.
cancel_queued_ci() {
    [ "${LEAVE_CI:-0}" = 1 ] && return 0   # publish without touching any GitHub run
    local busy
    busy=$(gh run list --repo "$REPO" --workflow buildsuite.yml --limit 10 --json status --jq '[.[]|select(.status=="in_progress")]|length')
    [ "$busy" = "0" ] || die "a GitHub run is building right now: wait for it, or cancel it first"
    for id in $(gh run list --repo "$REPO" --workflow buildsuite.yml --limit 10 --json databaseId,status \
                --jq '.[]|select(.status=="queued" or .status=="pending" or .status=="waiting")|.databaseId'); do
        gh run cancel "$id" --repo "$REPO" || true
    done
}
[ "$DRY" = 1 ] || cancel_queued_ci

WORK=$(mktemp -d)
trap 'cd "$ROOT"; git worktree remove --force "$WORK/main" >/dev/null 2>&1 || true; rm -rf "${WORK:?}"' EXIT
git worktree add -q --detach "$WORK/main" "$SHA"
git -C "$WORK/main" submodule update -q --init --recursive
cd "$WORK/main"

step "checks and host tests"
python3 tools/check.py > "$WORK/check.log" 2>&1 || { cat "$WORK/check.log"; die "source checks failed"; }
THEOS="$ROOTLESS_THEOS" bash tools/run-host-tests.sh > "$WORK/tests.log" 2>&1 || { tail -40 "$WORK/tests.log"; die "host tests failed"; }

quiet() { local log="$WORK/build.log"; "$@" > "$log" 2>&1 || { tail -40 "$log"; die "failed: $*"; }; }

step "suite, rootless and roothide"
quiet env THEOS="$ROOTLESS_THEOS" ./tools/make-suite.sh rootless
quiet env THEOS="$ROOTHIDE_THEOS" ./tools/make-suite.sh roothide
[ "$(ls packages/*.deb | wc -l | tr -d ' ')" = "2" ] || die "expected a rootless and a roothide .deb"
for deb in packages/*.deb; do
    dpkg-deb -c "$deb" > "$WORK/contents.txt"
    for f in Albrhi AlbrhiYT AlbrhiTW AlbrhiTT AlbrhiYTM; do
        grep -q "DynamicLibraries/$f.dylib" "$WORK/contents.txt" || die "$f.dylib missing from $deb"
        grep -q "DynamicLibraries/$f.plist" "$WORK/contents.txt" || die "$f.plist missing from $deb"
    done
    grep -q "PreferenceBundles/AlbrhiPanel.bundle/AlbrhiPanel" "$WORK/contents.txt" || die "panel missing from $deb"
    # The flavour is proved from the staged paths, not from the file name.
    case "$deb" in
        *roothide*) ! grep -q ' \./var/jb/' "$WORK/contents.txt" || die "$deb is staged rootless" ;;
        *) grep -q ' \./var/jb/' "$WORK/contents.txt" || die "$deb is not staged rootless" ;;
    esac
    echo "ok  $deb"
done

step "single-app packages"
mkdir -p apps
for tweak in instagram youtube twitter tiktok; do
    for flavour in rootless roothide; do
        theos="$ROOTLESS_THEOS"; [ "$flavour" = roothide ] && theos="$ROOTHIDE_THEOS"
        ( cd "tweaks/$tweak" && make clean THEOS="$theos" >/dev/null 2>&1 || true )
        quiet env THEOS="$theos" ./build.sh "$tweak" "$flavour"
        cp "tweaks/$tweak"/packages/*.deb apps/
        rm -f "tweaks/$tweak"/packages/*.deb
    done
done
[ "$(ls apps/*.deb | wc -l | tr -d ' ')" = "8" ] || die "expected eight single-app packages"

step "standalone dylibs"
for tweak in instagram youtube twitter tiktok; do
    ( cd "tweaks/$tweak" && make clean THEOS="$ROOTLESS_THEOS" >/dev/null 2>&1 || true; rm -rf .theos )
    ( cd "tweaks/$tweak" && quiet env THEOS="$ROOTLESS_THEOS" make SELFCONTAINED=1 FINALPACKAGE=1 )
    dylib=$(find "tweaks/$tweak/.theos/obj" -name '*.dylib' -type f | head -n1)
    [ -n "$dylib" ] || die "$tweak produced no standalone dylib"
    # Two lines skipped: the file name otool echoes, and the dylib's own install name.
    if otool -L "$dylib" | tail -n +3 | grep -qi substrate; then die "$tweak still links Substrate"; fi
    if nm -u "$dylib" | grep -qE '^_MS'; then die "$tweak still expects Substrate symbols"; fi
    if nm "$dylib" | grep -q SCILicense; then die "$tweak has licence code inside"; fi
    cp "$dylib" "apps/$(basename "$dylib" .dylib)_$(awk -F': *' '/^Version:/ {print $2; exit}' "tweaks/$tweak/control").dylib"
done
ls apps

step "the source index"
cd "$WORK"
GH_TOKEN=$(gh auth token) bash main/tools/fetch-published-debs.sh published "$REPO" 3 "main/packages main/apps" albrhi > "$WORK/gather.log" 2>&1 \
    || { tail -30 "$WORK/gather.log"; die "gathering the published packages failed"; }
git clone -q --depth 1 --branch gh-pages "$(git -C "$ROOT" remote get-url origin)" pages
grep '^Package:' pages/Packages | sort -u > "$WORK/names.before"

bash main/tools/make-repo.sh published pages "$REPO_URL" > "$WORK/repo.log" 2>&1 || { tail -30 "$WORK/repo.log"; die "make-repo failed"; }
cp main/tools/repo-index.html pages/index.html
mkdir -p pages/deb-edit pages/inject
cp main/tools/deb-edit.html pages/deb-edit/index.html
cp main/tools/ipa-inject.html pages/inject/index.html
( cd main/suite && python3 ../tools/make-depiction.py "$WORK/pages" "$VERSION" "$REPO_URL" albrhi >/dev/null )
python3 main/tools/make-logo.py pages/CydiaIcon.png 512 >/dev/null
touch pages/.nojekyll

# No product may fall out of the source because it was rebuilt here.
grep '^Package:' pages/Packages | sort -u > "$WORK/names.after"
lost=$(comm -23 "$WORK/names.before" "$WORK/names.after")
[ -z "$lost" ] || die "the new index would drop: $lost"
grep -A5 '^Package: com.albrhi$' pages/Packages | grep -q "^Version: $VERSION$" || die "the new index lacks $VERSION"
echo "ok  $(wc -l < "$WORK/names.after" | tr -d ' ') packages in the index, com.albrhi $VERSION among them"

if [ "$DRY" = 1 ]; then
    step "dry run: nothing was pushed or released"
    exit 0
fi

step "push main and release v$VERSION"
git -C "$ROOT" push -q origin "$SHA:main"
sleep 10
cancel_queued_ci
cd "$WORK/main"
python3 tools/release-notes.py suite/CHANGELOG.md suite/control > "$WORK/notes.md"
gh release create "v$VERSION" --repo "$REPO" --target "$SHA" --title "Albrhi $VERSION" \
    --notes-file "$WORK/notes.md" packages/*.deb apps/*.deb apps/*.dylib

cd "$WORK/pages"
git add -A
if ! git diff --cached --quiet; then
    git commit -q -m "Repo: Albrhi $VERSION"
    git push -q origin gh-pages
fi
gh api -X POST "repos/$REPO/pages/builds" --silent || echo "could not request a Pages build; the push starts one"

step "ask the live source"
for attempt in $(seq 1 20); do
    if curl -fsSL "$REPO_URL/Packages?t=$(date +%s)" 2>/dev/null | grep -A5 '^Package: com.albrhi$' | grep -q "^Version: $VERSION$"; then
        echo "ok  the source is serving $VERSION"
        exit 0
    fi
    sleep 15
done
die "released, but the source is not serving $VERSION yet: check Pages"
