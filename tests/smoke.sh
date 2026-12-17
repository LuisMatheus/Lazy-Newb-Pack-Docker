#!/usr/bin/env bash
set -euo pipefail

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
work_dir=$(mktemp -d)
trap 'rm -rf -- "$work_dir"' EXIT

export CONTAINER_ENGINE=${CONTAINER_ENGINE:-docker}
export DF_IMAGE=${DF_IMAGE:-dwarf-fortress:0.47.05-r8}
export DF_SOFTWARE=1

# A clean checkout layout lets us exercise both default paths without touching
# the user's saves. The image has already been built with the selected engine.
checkout="$work_dir/checkout"
mkdir -- "$checkout"
cp -- "$project_dir/run.sh" "$project_dir/seccomp-dfhack.json" "$checkout/"
cd -- "$work_dir"

unset DF_DATA_DIR
"$checkout/run.sh" --version | grep -F 'PyLNP'
test -f "$checkout/data/pack/df_47_05_linux/libs/Dwarf_Fortress"
test "$(stat -c '%u:%g' "$checkout/data/pack")" = "$(id -u):$(id -g)"
touch "$checkout/data/pack/persistence-test"
mv "$checkout/data" "$checkout/dados"

"$checkout/run.sh" --version | grep -F 'PyLNP'
test -f "$checkout/dados/pack/persistence-test"
test ! -e "$checkout/data"

mkdir -- "$checkout/data"
if result=$("$checkout/run.sh" --version 2>&1); then
    echo 'Expected the launcher to reject ambiguous data directories.' >&2
    exit 1
fi
printf '%s\n' "$result" | grep -F 'Both data/ and dados/ exist.'

# A plain relative directory name used to be interpreted as a named volume.
DF_DATA_DIR=worlds "$checkout/run.sh" --version | grep -F 'PyLNP'
test -f "$work_dir/worlds/pack/launch.py"

mkdir -p -- 'incomplete pack/pack'
touch 'incomplete pack/pack/launch.py' 'incomplete pack/pack/persistence-test'
if result=$(DF_DATA_DIR='incomplete pack' "$checkout/run.sh" --version 2>&1); then
    echo 'Expected the launcher to reject an incomplete pack.' >&2
    exit 1
fi
printf '%s\n' "$result" | grep -F 'is incomplete'
test -f 'incomplete pack/pack/persistence-test'
test ! -e 'incomplete pack/pack/PyLNP.json'

# The substitutions in this block run inside the container.
# shellcheck disable=SC2016
"$CONTAINER_ENGINE" run --rm --pull=never \
    --security-opt "seccomp=$project_dir/seccomp-dfhack.json" --entrypoint sh "$DF_IMAGE" -eu -c '
        for tool in ps which xterm java setarch; do
            command -v "$tool"
        done
        python3 -c "import tkinter; from PIL import ImageTk"
        fc-match "DejaVu Sans Mono" | grep -F DejaVuSansMono
        setarch x86_64 -R true
        cd /opt/lnp/df_47_05_linux
        report=$(LD_LIBRARY_PATH=./hack/libs:./hack ldd libs/Dwarf_Fortress hack/libdfhack.so)
        if printf "%s\n" "$report" | grep -F "not found"; then
            exit 1
        fi
    '
