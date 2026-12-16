#!/usr/bin/env bash
set -euo pipefail

profile=${1:?usage: tests/run.sh PROFILE [PACKAGE]}
checks=(native-mappings peek-definition autoformat tooling-info github)
snacks=0
case "$profile" in
minimal) ;;
basic) checks+=(web-tools gitsigns-unstage) ;;
standard | full | debug)
    snacks=1
    checks+=(web-tools gitsigns-unstage rustowl-attach profiler-json packaged-tools developer-tools)
    if [[ $profile != debug ]]; then checks+=(faster); fi
    ;;
*)
    echo "Unknown profile: $profile" >&2; exit 2
    ;;
esac

if [[ -n ${2:-} ]]; then
    package=$(realpath "$2")
else
    package=$(PROFILE="$profile" nix build --no-link --no-write-lock-file --print-out-paths --impure --expr '
    (builtins.getFlake (toString ./.)).lib.mkNixvimPackage {
      system = builtins.currentSystem;
      profile = builtins.getEnv "PROFILE";
    }')
fi

cache=${XDG_CACHE_HOME:-"$PWD/.planning"}
mkdir -p "$cache"
home=$(mktemp -d "$cache/khanelivim-tests.XXXXXXXX")
trap 'rm -rf -- "$home"' EXIT
mkdir "$home"/{work,tmp,cache}
ln -s "$PWD/tests" "$home/work/tests"
cd "$home/work"

for check in "${checks[@]}"; do
    echo "Testing $profile: $check"
    # A system installation must not hide a missing packaged executable.
    bin=$PATH
    if [[ $check == packaged-tools ]]; then bin=/no-host-tools; fi
    env -i HOME="$home" XDG_CACHE_HOME="$home/cache" TMPDIR="$home/tmp" CHECK_PROFILE="$profile" \
        PATH="$bin" SHELL="$(command -v bash)" TERM=xterm-256color LANG=C.UTF-8 CHECK_SNACKS="$snacks" \
        "$(command -v timeout)" -k 5 60 "$package/bin/nvim" --headless -i NONE -n -c "luafile tests/$check.lua" |
        tee "$home/output"
    # A mapping under test can quit the editor successfully before the assertions run.
    if ! grep -q '^PASS ' "$home/output"; then
        echo "$profile: $check exited without completing" >&2
        exit 1
    fi
done
