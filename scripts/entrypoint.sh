#!/bin/sh
# Siembra la configuración inicial y lanza DSH.
# DSH rechaza direcciones comodín: se enlaza la IP concreta del contenedor.
set -eu

mkdir -p "$DSH_HOME" /workspace

# Avisa si el GID del socket de Docker no está entre los grupos del proceso.
# En ese caso, DOCKER_GID del host está desactualizado: hace falta recrear el contenedor.
if [ -S /var/run/docker.sock ]; then
    sock_gid=$(stat -c '%g' /var/run/docker.sock)
    case " $(id -G) " in
        *" $sock_gid "*) ;;
        *) printf 'Aviso: /var/run/docker.sock tiene GID %s, ausente en los grupos del usuario (%s). Revisa DOCKER_GID y recrea el contenedor.\n' \
            "$sock_gid" "$(id -G)" >&2 ;;
    esac
fi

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
