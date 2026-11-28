#!/bin/sh
# Siembra la configuración inicial y lanza DSH.
# DSH rechaza direcciones comodín: se enlaza la IP concreta del contenedor.
set -eu

mkdir -p "$DSH_HOME" /workspace

# Copia las plantillas sin sobrescribir archivos ya editados por el usuario.
# Se copia sin -p para que los archivos queden con el UID:GID del proceso.
cp -Rn /etc/dsh-seed/. "$DSH_HOME"/

set -- $(hostname -i)
bind_host="${DSH_BIND_HOST:-$1}"

exec dsh --profile web \
    --no-open \
    --host "$bind_host" \
    --port 3080 \
    --public-url "http://localhost:${HOST_PORT:-3080}/" \
    --trusted-host localhost
