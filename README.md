# Lazy Newb Pack Docker

Run classic Dwarf Fortress on a Linux desktop with the PyLNP launcher, DFHack,
Dwarf Therapist, tilesets, and other utilities from Linux Dwarf Pack
`0.47.05-r8`. The Docker build downloads and verifies the original pack archive.
Your saves and settings live in a directory on the host.

## Quick start

Install Docker Engine and `xauth`, then open a terminal in your desktop session.

```bash
git clone https://github.com/LuisMatheus/Lazy-Newb-Pack-Docker.git
cd Lazy-Newb-Pack-Docker
./run.sh
```

The first run builds the image and copies the pack to your data directory.
Allow a few minutes and a few gigabytes of free disk space for the image,
build cache, and unpacked files. Later runs reuse the local image and pack.

### Requirements

- Linux on x86-64 with a local X11 session or Wayland with XWayland.
  Run the script from a terminal in that session.
- [Docker Engine](https://docs.docker.com/engine/install/) or
  [Podman](https://podman.io/docs/installation), with permission to run
  containers as your desktop user. The data directory and desktop sockets must
  be accessible to the local engine.
- Install the host X11 authorization tool with `sudo apt install xauth` on
  Debian or Ubuntu, or `sudo dnf install xorg-x11-xauth` on Fedora or Nobara.

For Podman, run `CONTAINER_ENGINE=podman ./run.sh`. The script uses
[Podman’s keep-id mapping](https://docs.podman.io/en/latest/markdown/podman-run.1.html#userns-mode)
in rootless mode so the container can access your files as your desktop user.

### First launch

When PyLNP asks whether to import from an older pack, select **No** to start a
new game. To use the import dialog, put a copy of the old Dwarf Fortress folder
under the chosen data directory so PyLNP can see it inside `/data`.

Click **Play Dwarf Fortress!**. DFHack is enabled by default in a fresh pack.
You can close PyLNP after starting the game. The container stays up while any
game or utility processes started by the launcher are still running. Quit the
game normally to save your progress before stopping the container.

## Configuration

| Variable | Default | Purpose |
| --- | --- | --- |
| `CONTAINER_ENGINE` | `docker` | The local engine command. Set to `podman` for Podman. |
| `DF_DATA_DIR` | `data/` next to `run.sh` | Host directory for saves and settings. Relative paths start from your current directory. An existing `dados/` is recognized automatically. |
| `DF_IMAGE` | `dwarf-fortress:0.47.05-r8` | Image tag to launch. Build or pull a custom image locally before using its tag. |
| `DF_SOFTWARE` | `0` | Set to `1` to force software rendering. |

```bash
DF_DATA_DIR="$HOME/Games/Dwarf Fortress Classic" DF_SOFTWARE=1 ./run.sh
```

### Save games and backups

Saves live in `pack/df_47_05_linux/data/save/` under your chosen directory.
The rest of `pack/` contains the game and its settings. The `home/` directory
stores additional settings for bundled tools. Open these paths in your host
file manager.

Close the game and launcher before backing up. For the default directory,
run `cp -a data "$HOME/dwarf-fortress-backup"` with a new destination. Substitute
`dados` or your custom path as needed. To use a restored copy, point
`DF_DATA_DIR` at the directory containing the restored `pack/` and `home/`.

If both `data/` and `dados/` exist, use `DF_DATA_DIR` to select one explicitly.
A rebuild updates the image template. An existing pack keeps its saves,
settings, and bundled files. To try a clean pack, use a fresh data directory.

### Graphics and audio

The script shares usable DRM render nodes with the container when available.
On rootless Podman, hardware rendering uses `crun` to preserve supplementary
groups. For a black screen, GLX errors, or incompatible drivers, try
`DF_SOFTWARE=1 ./run.sh`.

Sound uses the local PulseAudio or PipeWire Pulse socket at
`${XDG_RUNTIME_DIR:-/run/user/$UID}/pulse/native` when available. A readable
PulseAudio cookie at `$HOME/.config/pulse/cookie` is forwarded automatically.
Set `PULSE_COOKIE` to select a different cookie file.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Engine connection fails | Run `docker info` or `podman info` as your desktop user. Fix engine access before retrying. |
| X11 authorization fails | Run from the desktop session. Check that `DISPLAY` points to a local X display, `xauth` is installed, and `XAUTHORITY` points to a readable file if set. |
| Game window fails after PyLNP opens | Try software rendering. If PyLNP prompts for a terminal, select **xterm**. Check `pack/df_47_05_linux/stderr.log` under your data directory. |
| DFHack reports a `setarch` error | Start with `./run.sh` so the DFHack seccomp profile is loaded. A host policy can still block the call. You can turn off DFHack in PyLNP to play the classic game alone. |
| Pack is incomplete or unwritable | Check directory ownership and back up the installation. Try `DF_DATA_DIR=./fresh-pack ./run.sh` to verify a new copy before attempting recovery. |
| No sound | Check that PulseAudio or PipeWire's Pulse server is running and that the session socket is present. |

## Security considerations

The script grants the game access to your X11 session and the selected data
directory. An X11 client with that access may see or interact with other
windows. An audio socket, when present, grants access to the desktop audio
server. Run the pack and utilities you trust from your desktop account.

DFHack 0.47 needs to disable address space randomization for its game process.
The bundled profile allows two specific calls for this purpose and replaces
the engine's default profile for this container. On systems with enforcing
SELinux, the script disables SELinux label separation for the container to
share existing desktop sockets without relabeling them. See the
[third-party notices](THIRD_PARTY_NOTICES.md) and
[Docker seccomp documentation](https://docs.docker.com/engine/security/seccomp/).

## Development and testing

To build manually, or rebuild after editing the Dockerfile, run:

```bash
docker build --tag dwarf-fortress:0.47.05-r8 .
```

Use `podman build` for the Podman image store. The Dockerfile pins the SHA-256
of the downloaded upstream archive. The hash was computed from the release
asset. If you change `PACK_URL`, verify the replacement and provide its
matching `PACK_SHA256` as a build argument. The archive must have the same
layout as the original release.

Run the smoke test from a local desktop session, or use
`xvfb-run -a ./tests/smoke.sh` with Xvfb installed. It uses fresh temporary
directories to test initialization, save location, file ownership, reuse,
and rejection of an incomplete pack. Set `CONTAINER_ENGINE=podman` to test
rootless Podman against its locally built image. GitHub Actions runs the
Docker checks on pushes and pull requests.

## Credits, references, and license

- [Lazy-Newb-Pack-Linux](https://github.com/Lazy-Newb-Pack/Lazy-Newb-Pack-Linux)
  inspired this project. The image uses the
  [Linux Dwarf Pack 0.47.05-r8 release](https://github.com/McArcady/lnp-forge/releases/tag/0.47.05-r8)
  built by [lnp-forge](https://github.com/McArcady/lnp-forge).
- [Dwarf Fortress](https://www.bay12games.com/dwarves/) is made by Bay 12 Games.
  See also [DFHack](https://github.com/DFHack/dfhack),
  [Dwarf Therapist](https://github.com/Dwarf-Therapist/Dwarf-Therapist), and the
  pack's [Bay 12 forum thread](https://www.bay12forums.com/smf/index.php?topic=157712).
- [Docker bind mounts](https://docs.docker.com/engine/storage/bind-mounts/) and
  [Podman run](https://docs.podman.io/en/latest/markdown/podman-run.1.html)
  document the desktop and data mounts used by this project.

LuisMatheus licenses the original project files under the [MIT License](LICENSE).
See [third-party notices](THIRD_PARTY_NOTICES.md) for the seccomp profile and
software used in the container.
