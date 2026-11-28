ARG DSH_VERSION=0.2.2-rc.5
ARG PLAYWRIGHT_VERSION=1.65.1
ARG USER_UID=1000
ARG USER_GID=1000

FROM node:24-bookworm

ARG DSH_VERSION
ARG PLAYWRIGHT_VERSION
ARG USER_UID
ARG USER_GID

ENV DSH_HOME=/data/dsh \
    DSH_VERSION=${DSH_VERSION} \
    HOME=/data/dsh \
    PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright \
    PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1 \
    TZ=UTC

# El paquete oficial @deepseek-ai/dsh exige Node >= 24.9.0.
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
 && mkdir -p /data/dsh /workspace /etc/dsh-seed \
 && if ! getent group "${USER_GID}" >/dev/null; then groupadd -g "${USER_GID}" dshuser; fi \
 && if ! getent passwd "${USER_UID}" >/dev/null; then \
      useradd --uid "${USER_UID}" --gid "${USER_GID}" --no-create-home --shell /bin/sh dshuser; \
    fi \
 && chown -R "${USER_UID}:${USER_GID}" /data/dsh /workspace

COPY config/ /etc/dsh-seed/
COPY scripts/entrypoint.sh /usr/local/bin/dsh-entrypoint
RUN chmod +x /usr/local/bin/dsh-entrypoint

WORKDIR /workspace

EXPOSE 3080

USER ${USER_UID}:${USER_GID}

ENTRYPOINT ["/usr/local/bin/dsh-entrypoint"]
