#!/bin/sh
# Genera la configuración de ambiente, la credencial y el workspace inicial.
set -eu

cd "$(dirname "$0")/.."

if [ ! -f .env ]; then
    cp .env.example .env
    printf '%s\n' 'Generada configuración de ambiente desde la plantilla.'
else
    printf '%s\n' 'La configuración de ambiente ya existe; se conserva.'
fi

# El contenedor debe escribir como el usuario que ejecuta este setup, para no
# dejar archivos root:root en los directorios montados desde el host.
host_uid=$(id -u)
host_gid=$(id -g)
if [ "$host_uid" -eq 0 ]; then
    printf '%s\n' 'Aviso: setup ejecutado como root; se usa UID/GID 1000 en el contenedor.' >&2
    host_uid=1000
    host_gid=1000
fi

ensure_env() {
    key=$1
    value=$2
    if ! grep -q "^${key}=" .env; then
        printf '%s=%s\n' "$key" "$value" >> .env
    fi
}

ensure_env DSH_UID "$host_uid"
ensure_env DSH_GID "$host_gid"

# El contenedor necesita el GID del grupo que puede escribir en el socket de Docker.
docker_socket=/var/run/docker.sock
if [ -S "$docker_socket" ]; then
    docker_gid=$(stat -c '%g' "$docker_socket" 2>/dev/null || printf '995')
else
    docker_gid=995
fi
# DOCKER_GID depende del daemon/host (p. ej. 995 u 984): se refresca siempre.
if grep -q '^DOCKER_GID=' .env; then
    sed -i "s/^DOCKER_GID=.*/DOCKER_GID=${docker_gid}/" .env
else
    printf 'DOCKER_GID=%s\n' "$docker_gid" >> .env
fi
ensure_env SSH_KEYS_DIR ./ssh_keys

# shellcheck disable=SC1091
. ./.env

data_dir="${DSH_DATA_DIR:-./runtime/dsh-data}"
workspace_dir="${WORKSPACE_DIR:-./workspace}"
ssh_keys_dir="${SSH_KEYS_DIR:-./ssh_keys}"

mkdir -p "$data_dir" "$workspace_dir" "$ssh_keys_dir" "$data_dir/storages"
chmod 700 "$ssh_keys_dir"

credentials="$data_dir/.credentials.yaml"
if [ -f "$credentials" ]; then
    printf '%s\n' 'La credencial de DeepSeek ya existe; se conserva.'
else
    api_key="${DEEPSEEK_API_KEY:-}"
    if [ -z "$api_key" ] && [ -t 0 ]; then
        printf '%s' 'Clave API de DeepSeek (vacío para configurarla después en la UI): '
        stty -echo 2>/dev/null || true
        IFS= read -r api_key || true
        stty echo 2>/dev/null || true
        printf '\n'
    fi

    if [ -z "$api_key" ]; then
        # DSH rechaza una referencia vacía: es mejor no crear el archivo.
        printf '%s\n' 'Aviso: sin clave API; se podrá introducir más tarde en Settings → Models.' >&2
    else
        umask 077
        cat > "$credentials" <<EOF
version: 1

refs:
  DEEPSEEK_API_KEY: '${api_key}'

records: {}
EOF
        chmod 600 "$credentials"
        printf 'Creada credencial de DeepSeek: %s\n' "$credentials"
    fi
fi

generate_uuid() {
    if [ -r /proc/sys/kernel/random/uuid ]; then
        cat /proc/sys/kernel/random/uuid
    elif command -v uuidgen >/dev/null 2>&1; then
        uuidgen
    else
        python3 -c 'import uuid; print(uuid.uuid4())'
    fi
}

workspace_file="$data_dir/storages/workspace.json"
if [ ! -f "$workspace_file" ]; then
    workspace_id=$(generate_uuid)
    now=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    cat > "$workspace_file" <<EOF
{
  "unit": { "name": "workspace", "version": 2 },
  "global": {
    "initialized": true,
    "defaultWorkspaceId": "${workspace_id}",
    "workspaceIds": ["${workspace_id}"],
    "archivedSessionIds": [],
    "pinnedSessionIds": []
  },
  "tables": {
    "workspaces": {
      "${workspace_id}": {
        "path": "/workspace",
        "title": "workspace",
        "sessionIds": [],
        "createdAt": "${now}",
        "updatedAt": "${now}"
      }
    }
  }
}
EOF
    printf 'Creado workspace inicial: %s\n' "$workspace_file"
else
    printf '%s\n' 'El workspace inicial ya existe; se conserva.'
fi

printf 'Directorio de datos DSH: %s\n' "$data_dir"
printf 'Directorio workspace:     %s\n' "$workspace_dir"
printf 'Directorio Deploy Keys:   %s\n' "$ssh_keys_dir"
printf 'GID del socket Docker:    %s\n' "$DOCKER_GID"
printf 'Usuario del contenedor:   %s:%s\n' "$DSH_UID" "$DSH_GID"
printf '%s\n' 'Setup completado. Ejecuta: make up'
