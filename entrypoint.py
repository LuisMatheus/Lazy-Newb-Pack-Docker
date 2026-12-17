#!/usr/bin/env python3
"""Initialize a persistent pack and supervise its graphical processes."""
import ctypes
import errno
import os
import shutil
import signal
import subprocess
import sys
import tempfile
from pathlib import Path

DATA = Path('/data')
PACK = DATA / 'pack'
SOURCE = Path('/opt/lnp')
GAME_DIR = Path('df_47_05_linux')


def install_pack(source, destination):
    if destination.exists() or destination.is_symlink():
        return
    print('Installing Linux Dwarf Pack into the data directory...', flush=True)
    staging = Path(tempfile.mkdtemp(prefix='.pack-init-', dir=destination.parent))
    try:
        shutil.copytree(source, staging, dirs_exist_ok=True, symlinks=True)
        libc = ctypes.CDLL(None, use_errno=True)
        result = libc.renameat2(-100, os.fsencode(staging), -100,
                                os.fsencode(destination), 1)  # RENAME_NOREPLACE
        if result != 0:
            error = ctypes.get_errno()
            if error != errno.EEXIST:
                raise OSError(error, os.strerror(error), str(destination))
    finally:
        if staging.exists():
            shutil.rmtree(staging)


def validate_pack(pack):
    files = (Path('launch.py'), Path('PyLNP.json'), GAME_DIR / 'hack/libdfhack.so')
    programs = (GAME_DIR / 'df', GAME_DIR / 'dfhack', GAME_DIR / 'libs/Dwarf_Fortress')
    missing = [str(path) for path in files if not (pack / path).is_file()]
    missing.extend(str(path) for path in programs
                   if not (pack / path).is_file() or not os.access(pack / path, os.X_OK))
    if missing:
        raise RuntimeError(
            f'{pack} is incomplete. Missing or unusable: {", ".join(missing)}. '
            'Back up your data and try a new directory with DF_DATA_DIR. '
            'The existing pack has been left in place.'
        )


def main():
    DATA.mkdir(parents=True, exist_ok=True)
    Path(os.environ['HOME']).mkdir(parents=True, exist_ok=True)
    install_pack(SOURCE, PACK)
    validate_pack(PACK)

    os.chdir(PACK)
    child = subprocess.Popen([sys.executable, 'launch.py', *sys.argv[1:]], start_new_session=True)

    def forward(signum, _frame):
        try:
            os.killpg(child.pid, signum)
        except ProcessLookupError:
            pass

    signal.signal(signal.SIGTERM, forward)
    signal.signal(signal.SIGINT, forward)
    # PID 1 adopts programs started by the launcher. Keep the container alive
    # after PyLNP closes while Dwarf Fortress or its utilities are still open.
    status = None
    while True:
        try:
            pid, result = os.wait()
        except ChildProcessError:
            break
        except InterruptedError:
            continue
        if pid == child.pid:
            status = os.waitstatus_to_exitcode(result)
    if status is None:
        return 1
    return 128 - status if status < 0 else status


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, RuntimeError) as exc:
        print(f'Could not start Linux Dwarf Pack: {exc}', file=sys.stderr)
        sys.exit(1)
