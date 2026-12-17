FROM debian:bookworm-slim

LABEL org.opencontainers.image.title="Lazy Newb Pack Docker" \
      org.opencontainers.image.description="Classic Dwarf Fortress with PyLNP and DFHack for Linux desktops" \
      org.opencontainers.image.version="0.47.05-r8" \
      org.opencontainers.image.source="https://github.com/LuisMatheus/Lazy-Newb-Pack-Docker"

ARG DEBIAN_FRONTEND=noninteractive
ARG PACK_URL=https://github.com/McArcady/lnp-forge/releases/download/0.47.05-r8/LinuxDwarfPack-0.47.05-r8.tar.bz2
ARG PACK_SHA256=10ff2c2bd185348b5324ae4d277f040c33816be7e031bee088181f367ce6ca4e

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl bzip2 python3 python3-tk python3-pil.imagetk python3-distutils \
    procps debianutils util-linux fontconfig fonts-dejavu-core \
    libsdl1.2debian libsdl-image1.2 libsdl-ttf2.0-0 libgtk2.0-0 \
    libglu1-mesa libgl1-mesa-dri libopenal1 libpulse0 libasound2 \
    libqt5widgets5 libqt5network5 libqt5svg5 libqt5opengl5 libqt5qml5 \
    libwebkit2gtk-4.0-37 \
    default-jre xterm xauth && \
    rm -rf /var/lib/apt/lists/*

RUN mkdir -p /opt/lnp && \
    curl --fail --location --retry 3 "$PACK_URL" -o /tmp/pack.tar.bz2 && \
    printf '%s  /tmp/pack.tar.bz2\n' "$PACK_SHA256" | sha256sum --check --strict && \
    tar -xjf /tmp/pack.tar.bz2 --strip-components=1 --no-same-owner -C /opt/lnp && \
    test -f /opt/lnp/launch.py && \
    test -x /opt/lnp/df_47_05_linux/libs/Dwarf_Fortress && \
    chmod -R u+rwX,a+rX /opt/lnp && \
    rm -f /tmp/pack.tar.bz2

# The run script supplies a seccomp profile permitting DFHack's setarch call.
# Existing user configuration is preserved in the persistent pack.
RUN printf '{"use_dfhack": true, "terminal_type": "xterm"}\n' > /opt/lnp/PyLNP.user

COPY --chmod=755 xterm-wrapper /usr/local/bin/xterm

COPY entrypoint.py /usr/local/bin/dwarf-entrypoint
ENV HOME=/data/home SDL_VIDEODRIVER=x11
WORKDIR /data
ENTRYPOINT ["python3", "/usr/local/bin/dwarf-entrypoint"]
