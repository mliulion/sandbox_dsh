---
status: vigente
authority: canonical
last_reviewed: "20261128_021444"
verified_against: "0.2.2-rc.5"
applies_to: ["Makefile", "Dockerfile", "docker-compose.yml", "scripts/", "config/", ".env.example", "workspace/"]
source_of_truth: "N/A"
---

# Sandbox para IA via DeepSeek Harness

Este repositorio levanta un sandbox local de [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness)
(`dsh`) usando Docker Compose. La versión del CLI está fijada para que el entorno sea reproducible.

## Requisitos

- Docker con el plugin Compose (`docker compose`).
- `make` y `sh`.
- Conexión a internet para descargar la imagen base y el paquete `@deepseek-ai/dsh`.

## Uso

```sh
make setup
make up
```

`make setup` hace lo siguiente:

1. Genera `.env` desde `.env.example` si no existe.
2. Pide la clave API de DeepSeek (o la toma de `DEEPSEEK_API_KEY` si está exportada) y la
   escribe en `runtime/dsh-data/.credentials.yaml` con permisos `0600`. Si se deja vacía,
   **no crea el archivo**: DSH rechaza una referencia vacía, pero arranca igualmente y la
   clave se puede introducir después en la UI. Si el archivo ya existe, lo conserva.
3. Crea `runtime/dsh-data/storages/workspace.json` con un único workspace apuntando a
   `/workspace`, de modo que la UI lo selecciona al abrir.
4. Crea los directorios montados y construye la imagen Docker.

`make up` levanta el servicio con Docker Compose, imprime la dirección de la interfaz
(`http://localhost:<HOST_PORT>/`) y se queda siguiendo la salida del proceso. Para
detenerlo, pulsar `Ctrl+C` en la salida y ejecutar `make down`. Este target equivale a
`docker compose down --volumes --remove-orphans`: retira el contenedor, la red y los
volúmenes gestionados por Compose. `make clean` es un alias explícito del mismo target.
Los directorios montados desde el host (`runtime/dsh-data` y `workspace`) no se borran.

Al abrir la interfaz ya no aparece el onboarding de credencial ni el selector de
workspace: se entra directamente al workspace montado. Para cambiar la clave API, borrar
`runtime/dsh-data/.credentials.yaml` y volver a ejecutar `make setup`, o editarla en
**Settings → Models**.

`make untracked` lista todos los archivos no versionados por Git, incluidos los
ignorados (`.env`, `runtime/`). No muestra el contenido de esos archivos.

`make rm-untracked` muestra esa misma lista, pide confirmación (`y`/`sí`) y solo entonces
borra los archivos. Si se responde otra cosa o la entrada no es interactiva, cancela sin
borrar nada. Útil para repetir el flujo desde cero: `make down`, `make rm-untracked`,
`make setup`, `make up`.

## Configuración previa

La imagen copia `config/profiles/web/cordis.patch.yml` a
`$DSH_HOME/profiles/web/cordis.patch.yml` sin sobrescribirlo. El patch:

- desactiva el onboarding de credencial (`ui-settings-models.credentialOnboarding: false`);
- marca reconocido el aviso de bienvenida (`ui-settings-general.welcomeNoticeVersion`);
- fija `workspace-controller.documentsDirectory: /workspace`.

El workspace durable se siembra en `$DSH_HOME/storages/workspace.json`. Si se borra ese
archivo, DSH vuelve al flujo de primer uso.

## Variables de ambiente

| Variable | Propósito |
|---|---|
| `DSH_VERSION` | Versión fijada de `@deepseek-ai/dsh` instalada en la imagen. |
| `HOST_PORT` | Puerto publicado en la máquina host (por defecto `3080`). |
| `DOCKER_BIND_ADDRESS` | Dirección de escucha del mapeo de puerto (por defecto solo local). |
| `DSH_DATA_DIR` | Directorio host montado como datos de DSH (perfiles, sesiones, credenciales). |
| `WORKSPACE_DIR` | Directorio host montado como workspace del agente. |
| `DSH_UID`, `DSH_GID` | UID/GID del usuario no root del contenedor; `setup.sh` los rellena con los del host. |
| `TZ` | Zona horaria del contenedor. |

## Notas de implementación

- La imagen usa Node 24 porque el paquete publicado declara `node >= 24.9.0`.
- La imagen incluye Playwright `1.65.1` y Chromium/headless shell en
  `/opt/ms-playwright`, para poder inspeccionar la Web UI desde el propio contenedor.
- El proceso `dsh` corre con el UID/GID del usuario que ejecutó `make setup`. Así, los
  archivos creados en los directorios montados pertenecen a ese usuario y no aparecen
  como `root:root` en el host. Si DSH llegara a necesitar privilegios, la imagen crea el
  usuario y lo usa explícitamente; no se ejecuta como root.
- `dsh` rechaza direcciones de enlace comodín: el entrypoint enlaza la IP concreta del
  contenedor y anuncia `http://localhost:<HOST_PORT>/` como URL pública, con
  `--trusted-host localhost` para la comprobación de Host/Origin del navegador.
- `--no-open` evita que el proceso intente abrir un navegador dentro del contenedor.
- El puerto publicado queda limitado a la interfaz local salvo que se cambie
  `DOCKER_BIND_ADDRESS`. No exponer la interfaz sin una capa de autenticación/TLS.
- La URL de inicio incluye un token de acceso: compartirla solo con usuarios autorizados.
- No versionar credenciales, variables de entorno secretas ni claves.
