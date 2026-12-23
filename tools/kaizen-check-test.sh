#!/bin/sh
# tools/kaizen-check-test.sh - deterministic unit tests for tools/kaizen-check (Hemomix).
#
#   sh tools/kaizen-check-test.sh
#
# Each case runs tools/kaizen-check in a throwaway git repo. POSIX sh and git only.
set -eu
LC_ALL=C; export LC_ALL
unset KAIZEN_PRIVATE_LEAKS BASE_REF
here=$(cd "$(dirname "$0")" && pwd)
tool=$here/kaizen-check
work=$(mktemp -d "${TMPDIR:-/tmp}/kaizen-check-test.XXXXXX")
trap 'rm -rf "$work"' EXIT HUP INT TERM
pass=0
fail=0
out=$work/out
idx=0

ok() { pass=$((pass + 1)); printf 'ok    %s\n' "$1"; }
no() {
    fail=$((fail + 1))
    printf 'FAIL  %s\n' "$1"
    [ ! -s "$out" ] || sed 's/^/        /' "$out"
}

new_repo() {
    idx=$((idx + 1))
    repo=$work/r$idx
    mkdir -p "$repo"
    git -C "$repo" init -q
    git -C "$repo" config user.name "Test"
    git -C "$repo" config user.email "test@example.com"
}

expect_ok() { # name [extra-args...]
    _name=$1; shift
    if (cd "$repo" && sh "$tool" "$@" >"$out" 2>&1); then
        ok "$_name"
    else
        no "$_name (expected exit 0)"
    fi
}

expect_ok_grep() { # name needle [extra-args...]
    _name=$1; _needle=$2; shift 2
    if (cd "$repo" && sh "$tool" "$@" >"$out" 2>&1) && grep -qF "$_needle" "$out"; then
        ok "$_name"
    else
        no "$_name (expected exit 0 containing '$_needle')"
    fi
}

expect_fail_grep() { # name needle [extra-args...]
    _name=$1; _needle=$2; shift 2
    if (cd "$repo" && sh "$tool" "$@" >"$out" 2>&1); then
        no "$_name (expected failure, got exit 0)"
    elif grep -qF "$_needle" "$out"; then
        ok "$_name"
    else
        no "$_name (failed without '$_needle')"
    fi
}

# 1. Clean empty repo passes.
new_repo
expect_ok_grep "empty repo passes" "ok   no private host/path leaks" --strict

# 2. Private path leak fails.
new_repo
printf 'path=/Users/test/file\n' > "$repo/leak.txt"
git -C "$repo" add leak.txt
expect_fail_grep "private /Users/ leak fails" "private host/path leak"

# 3. GitHub token pattern fails.
new_repo
printf 'ghp_abcdefghijklmnopqrstuvwxyz1234567890AB\n' > "$repo/token.txt"
git -C "$repo" add token.txt
expect_fail_grep "ghp_ token leak fails" "private host/path leak"

# 4. unsafe in .blood fails.
new_repo
printf 'fn bad() { unsafe { }\n' > "$repo/bad.blood"
git -C "$repo" add bad.blood
expect_fail_grep "unsafe in .blood fails" "unsafe / retired .copy()"

# 5. Zero-arg .copy() in .blood fails.
new_repo
printf 'fn bad() { x.copy() }\n' > "$repo/bad.blood"
git -C "$repo" add bad.blood
expect_fail_grep "zero-arg .copy() fails" "unsafe / retired .copy()"

# 6. String literal with unsafe is ignored.
new_repo
printf 'let s = "unsafe not code"\n' > "$repo/ok.blood"
git -C "$repo" add ok.blood
expect_ok "unsafe inside string passes"

# 7. Tracked AppleDouble fails.
new_repo
mkdir -p "$repo/pkg"
printf 'x\n' > "$repo/pkg/._junk"
git -C "$repo" add pkg/._junk
expect_fail_grep "tracked ._* fails" "AppleDouble/scratch files tracked"

# 8. Tracked scratch/ fails.
new_repo
mkdir -p "$repo/scratch"
printf 'tmp\n' > "$repo/scratch/x.txt"
git -C "$repo" add scratch/x.txt
expect_fail_grep "tracked scratch/ fails" "AppleDouble/scratch files tracked"

# 9. @deprecated in prod .blood fails; test file allowed.
new_repo
mkdir -p "$repo"
printf '/// @deprecated("old")\nfn x() {}\n' > "$repo/prod.blood"
printf '/// @deprecated\n' > "$repo/prod_tests.blood"
git -C "$repo" add prod.blood prod_tests.blood
expect_fail_grep "@deprecated in prod fails" "@deprecated in prod .blood"

# 10. vendor/ @deprecated does not fail Hemomix gate.
new_repo
mkdir -p "$repo/vendor/pkg"
printf '/// @deprecated\n' > "$repo/vendor/pkg/old.blood"
git -C "$repo" add vendor/pkg/old.blood
expect_ok "vendor @deprecated ignored"

# 11. Typographic em dash in markdown fails.
new_repo
printf 'Hello \342\200\224 world\n' > "$repo/doc.md"
git -C "$repo" add doc.md
expect_fail_grep "em dash in .md fails" "typographic dash in prose"

# 11b. Dash scan handles tracked filenames containing spaces.
new_repo
printf 'bad \342\200\224 dash\n' > "$repo/my file.md"
git -C "$repo" add -- "my file.md"
if (cd "$repo" && sh "$tool" >"$out" 2>&1); then
    no "spaced filename with em dash fails (expected failure)"
elif grep -qF "my file.md:" "$out"; then
    ok "spaced filename scanned for typographic dashes"
else
    no "spaced filename dash scan output mismatch"
fi

# 12. Tracked .py notes without --strict pass; --strict fails.
new_repo
printf 'x = 1\n' > "$repo/tool.py"
git -C "$repo" add tool.py
expect_ok "tracked .py without --strict passes"
expect_fail_grep "tracked .py with --strict fails" "tracked .py files" --strict

# 13. --private-leaks-only stops after leak scan.
new_repo
printf 'path=/home/alice/secret\n' > "$repo/x.txt"
git -C "$repo" add x.txt
expect_fail_grep "--private-leaks-only still catches leaks" "private host/path leak" --private-leaks-only
new_repo
printf 'fn bad() { x.copy() }\n' > "$repo/bad.blood"
git -C "$repo" add bad.blood
(cd "$repo" && sh "$tool" --private-leaks-only >"$out" 2>&1) && ok "--private-leaks-only skips .copy() gate" \
    || no "--private-leaks-only should pass clean leak scan even with .copy()"

# 14. --warn-only exits 0 despite hard failure.
new_repo
printf 'path=/Users/x\n' > "$repo/leak.txt"
git -C "$repo" add leak.txt
if (cd "$repo" && sh "$tool" --warn-only >"$out" 2>&1); then
    grep -qF "warn-only, exit 0" "$out" && ok "--warn-only exits 0 on leak" || no "--warn-only missing banner"
else
    no "--warn-only expected exit 0"
fi

printf '\n%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]