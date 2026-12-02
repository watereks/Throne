# Headless Thronic: ghcr.io/throneproj/throne. https://throneproj.github.io/headless/ covers running it; compose.yaml is an example.
#
# The build context holds the bundled Linux builds as linux-amd64/ and linux-arm64/ (one is enough for a single platform):
#   - CI: each Thronic-<tag>-linux-<arch>.zip unzipped, its Thronic/ dir renamed to linux-<arch>/;
#   - locally: deployment/ after a build (Dockerfile.dockerignore sends only those dirs, without Thronic.debug).
# THRONE_API_REF is the throneproj/Throne-api commit thronectl is built from; CI passes build.yml's THRONE_API_REF.
#   docker build -f docker/Dockerfile --build-arg THRONE_API_REF=<commit> -t thronic deployment
#   docker buildx build --platform linux/amd64,linux/arm64 -f docker/Dockerfile --build-arg THRONE_API_REF=<commit> <context>

# build.yml passes its GO_VERSION; this default is for local builds.
ARG GO_VERSION=1.27.4

FROM --platform=$BUILDPLATFORM golang:${GO_VERSION} AS thronectl
ARG THRONE_API_REF
ARG TARGETOS
ARG TARGETARCH
WORKDIR /src
RUN set -e; \
    if [ -z "$THRONE_API_REF" ]; then echo "pass --build-arg THRONE_API_REF=<Throne-api commit>" >&2; exit 1; fi; \
    git init -q .; \
    git fetch -q --depth=1 https://github.com/throneproj/Throne-api "$THRONE_API_REF" \
        || { echo "Throne-api $THRONE_API_REF is not on GitHub" >&2; exit 1; }; \
    git checkout -q FETCH_HEAD
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -trimpath -o /out/thronectl ./cmd/thronectl

FROM ubuntu:24.04
ARG TARGETARCH
ARG DEBIAN_FRONTEND=noninteractive
LABEL org.opencontainers.image.title="Thronic" \
      org.opencontainers.image.description="Thronic proxy manager, headless; managed with thronectl" \
      org.opencontainers.image.source="https://github.com/throneproj/Throne" \
      org.opencontainers.image.licenses="GPL-3.0-or-later"
# --headless runs the desktop binary, so the libraries Qt's GUI modules link must load even though no window ever opens.
# No libssl: the bundled Qt's TLS plugin links OpenSSL statically, and ThronicCore and thronectl bring their own TLS.
# No machine-id in the image: each container then generates its own HWID into the data dir instead of every pull sharing one.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        ca-certificates tini \
        libegl1 libgl1 libopengl0 libglx0 libfontconfig1 libfreetype6 libxkbcommon0 libx11-6 libx11-xcb1 libxcb1 \
        libdbus-1-3 libglib2.0-0t64 \
 && rm -rf /var/lib/apt/lists/* /etc/machine-id /var/lib/dbus/machine-id \
 && install -d -m 0700 /var/lib/thronic
COPY linux-${TARGETARCH}/ /opt/Thronic/
COPY --from=thronectl /out/thronectl /usr/local/bin/thronectl
# A missing library fails the build here rather than in the first container's dynamic loader.
RUN missing=$(ldd /opt/Thronic/Thronic /opt/Thronic/ThronicCore 2>&1 | grep -F 'not found'); \
    if [ -n "$missing" ]; then echo "$missing" >&2; exit 1; fi
# With THRONIC_WEB_LISTEN set, thronectl web runs beside Thronic in this container, so it shares Thronic's network and
# restarts with it; it starts once --print-connection finds the API, and again whenever it exits.
RUN printf '%s\n' '#!/bin/sh' \
        'if [ -n "${THRONIC_WEB_LISTEN:-}" ]; then' \
        '    (' \
        '        while :; do' \
        '            if conn=$(/opt/Thronic/Thronic --print-connection 2>/dev/null); then' \
        '                (eval "$conn" && exec thronectl web)' \
        '            fi' \
        '            sleep 3' \
        '        done' \
        '    ) &' \
        'fi' \
        'exec /opt/Thronic/Thronic --headless "$@"' >/usr/local/bin/thronic-entrypoint \
 && chmod 0755 /usr/local/bin/thronic-entrypoint

# Change the data dir with THRONIC_DATA_DIR, not --data-dir: the health check finds the instance through it.
ENV THRONIC_DATA_DIR=/var/lib/thronic \
    THRONIC_RESTART_MODE=exit \
    THRONIC_WEB_STATE_DIR=/var/lib/thronic/web \
    HOME=/var/lib/thronic
VOLUME /var/lib/thronic
# --health exits 0 healthy, 1 unhealthy or starting, 2 no instance; Docker counts any non-zero as a failed probe.
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s CMD ["/opt/Thronic/Thronic", "--health"]
STOPSIGNAL SIGTERM
# tini without -g: SIGTERM reaches Thronic alone (the entrypoint execs it), which then stops the core and the kill switch
# in order.
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/thronic-entrypoint"]
