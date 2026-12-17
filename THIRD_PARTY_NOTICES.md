# Third-party notices

## Moby seccomp profile

[seccomp-dfhack.json](seccomp-dfhack.json) derives from the Apache-2.0-licensed
[Moby seccomp v0.3.0 default profile](https://github.com/moby/profiles/blob/seccomp/v0.3.0/seccomp/default.json).
This project reformats the JSON and adds two rules for the DFHack launcher's
`personality` calls with the `ADDR_NO_RANDOMIZE` flag. The
[Apache License 2.0](LICENSES/Apache-2.0.txt) applies to this profile.

## Linux Dwarf Pack and Debian

The Docker build downloads [Linux Dwarf Pack 0.47.05-r8](https://github.com/McArcady/lnp-forge/releases/tag/0.47.05-r8)
from McArcady's lnp-forge release. Dwarf Fortress, PyLNP, DFHack, the bundled
utilities and tilesets retain their respective terms. See the documentation
and license notices included with the pack. Debian and installed packages
retain their respective licenses. Package notices are available in the image
under `/usr/share/doc/`.
