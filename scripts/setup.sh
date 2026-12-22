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

# shellcheck disable=SC1091
. ./.env

data_dir="${DSH_DATA_DIR:-./runtime/dsh-data}"
workspace_dir="${WORKSPACE_DIR:-./workspace}"

mkdir -p "$data_dir" "$workspace_dir" "$data_dir/storages"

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
printf 'Usuario del contenedor:   %s:%s\n' "$DSH_UID" "$DSH_GID"
printf '%s\n' 'Setup completado. Ejecuta: make up'
