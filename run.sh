#!/usr/bin/env bash
set -euo pipefail

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
default_image=dwarf-fortress:0.47.05-r8
image=${DF_IMAGE:-$default_image}
engine=${CONTAINER_ENGINE:-docker}

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

[[ $(uname -s) == Linux && $(uname -m) == x86_64 ]] ||
    fail 'This pack requires a Linux x86-64 host.'
command -v "$engine" >/dev/null || fail "Container engine not found: $engine"
command -v xauth >/dev/null || fail 'Install xauth on the host to use your X11 session.'
[[ ${DISPLAY:-} =~ ^(unix)?:([0-9]+)(\.[0-9]+)?$ ]] ||
    fail 'Start this script from a local X11 or XWayland session with DISPLAY set.'
[[ -S "/tmp/.X11-unix/X${BASH_REMATCH[2]}" ]] ||
    fail "No local X11 socket was found for DISPLAY=$DISPLAY."

data_dir=${DF_DATA_DIR:-"$project_dir/data"}
if [[ -z ${DF_DATA_DIR:-} && -d "$project_dir/dados" ]]; then
    [[ ! -e "$project_dir/data" ]] ||
        fail 'Both data/ and dados/ exist. Set DF_DATA_DIR to the directory you want to use.'
    data_dir="$project_dir/dados"
fi
mkdir -p -- "$data_dir" || fail "Could not create the data directory: $data_dir"
data_dir=$(cd -- "$data_dir" && pwd -P)
[[ -w "$data_dir" ]] || fail "The data directory is not writable: $data_dir"
[[ "$data_dir" != *:* ]] || fail 'DF_DATA_DIR cannot contain a colon.'

auth_dir=$(mktemp -d /tmp/dwarf-xauth.XXXXXXXX)
trap 'rm -f -- "$auth_dir/Xauthority"; rmdir -- "$auth_dir"' EXIT
auth_file="$auth_dir/Xauthority"
install -m 600 /dev/null "$auth_file"
if ! xauth nlist "$DISPLAY" | sed 's/^..../ffff/' | xauth -f "$auth_file" nmerge - || [[ ! -s "$auth_file" ]]; then
    fail 'Could not copy your X11 authorization. Check DISPLAY, XAUTHORITY and xauth.'
fi

container_user="$(id -u):$(id -g)"
userns=()
rootless_podman=false
podman_runtime=
if [[ ${engine##*/} == podman ]]; then
    podman_info=$("$engine" info --format '{{.Host.Security.Rootless}} {{.Host.OCIRuntime.Name}}') ||
        fail "Could not connect to $engine."
    read -r rootless_podman podman_runtime <<< "$podman_info"
    if [[ "$rootless_podman" == true ]]; then
        userns+=(--userns=keep-id)
    fi
else
    security_options=$("$engine" info --format '{{json .SecurityOptions}}') ||
        fail "Could not connect to $engine. Check that it is running and your user has access."
    if [[ "$security_options" == *name=rootless* ]]; then
        # Root inside rootless Docker maps to the desktop user on the host.
        container_user=0:0
    fi
fi

if ! "$engine" image inspect "$image" >/dev/null 2>&1; then
    [[ "$image" == "$default_image" ]] ||
        fail "Image $image is not available locally. Build or pull it before setting DF_IMAGE."
    printf 'Building %s. The first build downloads the game and its dependencies.\n' "$image"
    "$engine" build --tag "$image" "$project_dir"
fi

args=(run --rm --pull=never --security-opt "seccomp=$project_dir/seccomp-dfhack.json" \
    --user "$container_user" "${userns[@]}" -e "DISPLAY=$DISPLAY" -e XAUTHORITY=/tmp/dwarf.xauth \
    -v "$auth_file:/tmp/dwarf.xauth:ro" -v /tmp/.X11-unix:/tmp/.X11-unix:ro \
    -v "$data_dir:/data")

if command -v getenforce >/dev/null && [[ $(getenforce) == Enforcing ]]; then
    # X11 and audio sockets already belong to the desktop; do not relabel them.
    args+=(--security-opt label=disable)
fi
gpu_args=()
if [[ ${DF_SOFTWARE:-0} != 1 && ( "$rootless_podman" != true || "$podman_runtime" == crun ) ]]; then
    for device in /dev/dri/renderD*; do
        [[ -c "$device" && -r "$device" && -w "$device" ]] || continue
        gpu_args+=(--device "$device")
        if [[ "$rootless_podman" != true && "$container_user" != 0:0 ]]; then
            gpu_args+=(--group-add "$(stat -c '%g' "$device")")
        fi
    done
    if [[ "$rootless_podman" == true && ${#gpu_args[@]} -gt 0 ]]; then
        gpu_args+=(--group-add keep-groups)
    fi
fi
if [[ ${#gpu_args[@]} -eq 0 ]]; then
    args+=(-e LIBGL_ALWAYS_SOFTWARE=1)
else
    args+=("${gpu_args[@]}")
fi
runtime_dir=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
if [[ -S "$runtime_dir/pulse/native" ]]; then
    args+=(-v "$runtime_dir/pulse/native:/tmp/pulse-native:ro" -e PULSE_SERVER=unix:/tmp/pulse-native)
    cookie=${PULSE_COOKIE:-"$HOME/.config/pulse/cookie"}
    if [[ -r "$cookie" ]]; then
        args+=(-v "$cookie:/tmp/pulse-cookie:ro" -e PULSE_COOKIE=/tmp/pulse-cookie)
    fi
fi

"$engine" "${args[@]}" "$image" "$@"
