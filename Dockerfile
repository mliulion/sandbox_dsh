ARG SANDBOX_VERSION=0.2.0
ARG DSH_VERSION=0.4.0-rc.1
ARG PLAYWRIGHT_VERSION=1.65.1
ARG DOCKER_CLI_VERSION=29.10.2
ARG USER_UID=1000
ARG USER_GID=1000

FROM node:24-bookworm

ARG SANDBOX_VERSION
ARG DSH_VERSION
ARG PLAYWRIGHT_VERSION
ARG DOCKER_CLI_VERSION
ARG USER_UID
ARG USER_GID

LABEL org.opencontainers.image.title="sandbox-dsh" \
      org.opencontainers.image.version="${SANDBOX_VERSION}"

ENV DSH_HOME=/data/dsh \
    DSH_VERSION=${DSH_VERSION} \
    HOME=/data/dsh \
    PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright \
    PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1 \
    TZ=UTC

# CLI de Docker para usar el daemon del host a través de /var/run/docker.sock.
# `git` y `ssh-keygen` ya están incluidos en la imagen base para crear Deploy Keys.
RUN set -eu; \
    case "$(dpkg --print-architecture)" in \
      amd64) docker_arch=x86_64 ;; \
      arm64) docker_arch=aarch64 ;; \
      *) printf 'Arquitectura no soportada: %s\n' "$(dpkg --print-architecture)" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://download.docker.com/linux/static/stable/${docker_arch}/docker-${DOCKER_CLI_VERSION}.tgz" \
      | tar -xz -C /usr/local/bin --strip-components=1 docker/docker; \
    docker --version

# El paquete oficial @deepseek-ai/dsh exige Node ^24.22.3 o >= 26.13.1.
# Se fija una versión para que el sandbox sea reproducible.
# Playwright se instala en la imagen para poder inspeccionar la Web UI.
RUN npm install -g pnpm@10 \
 && npm install -g \
      --allow-scripts=@deepseek-ai/dsh-subprocess-local,koffi,node-pty,protobufjs \
      "@deepseek-ai/dsh@${DSH_VERSION}" \
 && npm install -g "playwright@${PLAYWRIGHT_VERSION}" \
 && playwright install --with-deps chromium \
 && dsh --version \
 && playwright --version \
 && mkdir -p /data/dsh /workspace /etc/dsh-seed /ssh_keys \
 && if ! getent group "${USER_GID}" >/dev/null; then groupadd -g "${USER_GID}" dshuser; fi \
 && if ! getent passwd "${USER_UID}" >/dev/null; then \
      useradd --uid "${USER_UID}" --gid "${USER_GID}" --no-create-home --shell /bin/sh dshuser; \
    fi \
 && chown -R "${USER_UID}:${USER_GID}" /data/dsh /workspace /ssh_keys

COPY config/ /etc/dsh-seed/
COPY scripts/entrypoint.sh /usr/local/bin/dsh-entrypoint
RUN chmod +x /usr/local/bin/dsh-entrypoint

WORKDIR /workspace

EXPOSE 3080

USER ${USER_UID}:${USER_GID}

ENTRYPOINT ["/usr/local/bin/dsh-entrypoint"]
