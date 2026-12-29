---
status: vigente
authority: canonical
last_reviewed: "20261229_164954"
verified_against: "0.4.0-rc.1"
applies_to: ["VERSION", "Makefile", "Dockerfile", "docker-compose.yml", "scripts/", "config/", ".env.example", ".gitignore", "ssh_keys/", "workspace/"]
source_of_truth: "N/A"
---

# Sandbox para IA via DeepSeek Harness

Este repositorio levanta un sandbox local de [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness)
(`dsh`) usando Docker Compose. La versión del CLI está fijada a `0.4.0-rc.1` (dist-tag `latest`
de `@deepseek-ai/dsh` al verificar este documento; DSH publica versiones `-rc` incluso en el
canal estable) para que el entorno sea reproducible.

La versión del propio proyecto sigue [SemVer 2.0.0](https://semver.org/) y se declara en
[`VERSION`](VERSION) (`0.2.0`). `make version` la muestra y se propaga como etiqueta OCI
`org.opencontainers.image.version` de la imagen construida. Los cambios que implican una
nueva versión del proyecto deben actualizar `VERSION` y crear el tag anotado
correspondiente (`v<versión>`) al confirmar los cambios.

## Versiones

Componentes y versiones fijadas en este repositorio (verificadas sobre la imagen
`sandbox-dsh:0.4.0-rc.1`):

| Componente | Versión | Dónde se fija |
|---|---|---|
| Sandbox (`sandbox-dsh`) | `0.2.0` (SemVer) | [`VERSION`](VERSION), `SANDBOX_VERSION` |
| DeepSeek Harness (`@deepseek-ai/dsh`) | `0.4.0-rc.1` (dist-tag `latest`) | `DSH_VERSION` |
| Node.js / npm (imagen base `node:24-bookworm`) | `24.24.0` / `11.21.3` | `Dockerfile` (`FROM`) |
| pnpm | `10.34.10` | `Dockerfile` (`pnpm@10`) |
| Playwright | `1.65.1` | `PLAYWRIGHT_VERSION` |
| Chromium / headless shell (Playwright) | `159.0.8154.6` (build `1255`) | `playwright install --with-deps chromium` |
| Docker CLI (dentro del contenedor) | `29.10.2` | `DOCKER_CLI_VERSION` |
| Git / OpenSSH (imagen base) | `2.39.5` / `9.2p1` | `node:24-bookworm` |
| Docker Engine + Compose (host) | Engine `>= 24`, Compose v2 (probado con `29.10.2` / `v5.8.1`) | entorno del desarrollador |

> `@deepseek-ai/dsh` se encuentra en developer preview y publica versiones `-rc` en el
> canal `latest`. Antes de cambiar `DSH_VERSION`, comprobar compatibilidad de flags y del
> patch con `dsh --help` y `dsh --profile web --dump-config`.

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
4. Crea los directorios montados (incluido `ssh_keys/` con permisos `0700`), detecta el GID
   del socket de Docker para `.env` y construye la imagen Docker.

`make up` levanta el servicio con Docker Compose, imprime la dirección de la interfaz
(`http://localhost:<HOST_PORT>/`) y se queda siguiendo la salida del proceso. Para
detenerlo, pulsar `Ctrl+C` en la salida y ejecutar `make down`. Este target equivale a
`docker compose down --volumes --remove-orphans`: retira el contenedor, la red y los
volúmenes gestionados por Compose. `make clean` es un alias explícito del mismo target.
Los directorios montados desde el host (`runtime/dsh-data`, `ssh_keys` y `workspace`) no se borran.

Al abrir la interfaz ya no aparece el onboarding de credencial ni el selector de
workspace: se entra directamente al workspace montado. Para cambiar la clave API, borrar
`runtime/dsh-data/.credentials.yaml` y volver a ejecutar `make setup`, o editarla en
**Settings → Models**.

`make untracked` lista todos los archivos no versionados por Git, incluidos los
ignorados (`.env`, `runtime/`, `ssh_keys/`). No muestra el contenido de esos archivos.

`make rm-untracked` muestra esa misma lista, pide confirmación (`y`/`sí`) y solo entonces
borra los archivos. Si se responde otra cosa o la entrada no es interactiva, cancela sin
borrar nada. Útil para repetir el flujo desde cero: `make down`, `make rm-untracked`,
`make setup`, `make up`.

## En Windows (WSL2)

El sandbox requiere un entorno Linux: el entrypoint enlaza la IP concreta del contenedor
(`hostname -i`), los scripts son POSIX y el acceso a Docker usa `/var/run/docker.sock`. En
Windows la vía soportada es **WSL2**; ejecutar el flujo directamente desde PowerShell o
`cmd` no está soportado.

1. Instalar WSL2 con Ubuntu desde PowerShell como administrador (`wsl --install`) y
   reiniciar el equipo.
2. Instalar [Docker Desktop para Windows](https://www.docker.com/products/docker-desktop/)
   con backend WSL2 y habilitar la integración con la distro en
   *Settings → Resources → WSL Integration* (también sirve un Docker Engine instalado
   dentro de WSL2). Verificar `docker info` desde la terminal de Ubuntu.
3. Clonar el repositorio **dentro del sistema de archivos de WSL** (p. ej. `~/sandbox_dsh`),
   no en `C:\`: los bind mounts desde unidades Windows a WSL2 degradan el rendimiento y
   pueden alterar permisos y UID/GID.
4. Configurar Git para no convertir finales de línea a CRLF antes de clonar:
   `git config --global core.autocrlf input`. Si los scripts `.sh` ya quedaron con CRLF,
   convertirlos con `dos2unix scripts/*.sh`; de lo contrario `sh` falla con
   `$'\r': command not found`.
5. Instalar `make` en la distro si falta: `sudo apt-get update && sudo apt-get install -y make`.
6. En la terminal de Ubuntu, `cd ~/sandbox_dsh` y ejecutar `make setup` y `make up`.
   `setup.sh` toma `DSH_UID`/`DSH_GID` del usuario de WSL y detecta `DOCKER_GID` del
   socket, para que los directorios montados y el daemon de Docker queden accesibles.
7. Abrir `http://localhost:3080/` en el navegador de Windows. Si se usa Docker Engine
   dentro de WSL2 sin Docker Desktop y `localhost` no reenvía el puerto, usar la IP de WSL
   (`hostname -I`) en lugar de `localhost` (y ajustar `--trusted-host` en
   `scripts/entrypoint.sh` si la comprobación de Host/Origin lo requiere).

Las Deploy Keys creadas en `/ssh_keys` quedan visibles desde Windows en
`\\wsl$\<distro>\home\<usuario>\sandbox_dsh\ssh_keys`. Si al reiniciar Docker Desktop
cambia el GID del socket, ejecutar de nuevo `sh scripts/setup.sh` para actualizar
`DOCKER_GID` en `.env` y reiniciar el contenedor con `make down && make up`.

## Configuración previa

La imagen copia `config/profiles/web/cordis.patch.yml` a
`$DSH_HOME/profiles/web/cordis.patch.yml` sin sobrescribirlo. El patch:

- desactiva el onboarding de credencial (`ui-settings-models.credentialOnboarding: false`);
- marca reconocido el aviso de bienvenida (`ui-settings-general.welcomeNoticeVersion`);
- fija `workspace-controller.documentsDirectory: /workspace`.

El workspace durable se siembra en `$DSH_HOME/storages/workspace.json`. Si se borra ese
archivo, DSH vuelve al flujo de primer uso.

## Docker y Deploy Keys

El contenedor incluye el CLI de Docker (`29.10.2`) y usa el daemon del host a través de
`/var/run/docker.sock`, con `group_add` para el GID del grupo propietario del socket
(`DOCKER_GID`, detectado por `Makefile` y `setup.sh`). El usuario no root puede ejecutar `docker pull`,
`docker run`, etc.; las imágenes descargadas se guardan en el daemon del host. Al usar
`docker run -v`, las rutas se resuelven en el **host**, no dentro del contenedor de DSH.

> **Seguridad:** el acceso a `/var/run/docker.sock` equivale a privilegios de root en el
> host. Usar este sandbox solo con modelos, plugins y permisos de confianza.

El directorio local `ssh_keys/` se monta como `/ssh_keys` dentro del contenedor, con
permisos `0700` y excluido de Git salvo `ssh_keys/.gitkeep`. La imagen ya incluye `git` y
`ssh-keygen`, por lo que se pueden crear Deploy Keys que persisten en el host:

```sh
ssh-keygen -t ed25519 -f /ssh_keys/deploy_key -N "" -C "dsh-deploy"
cat /ssh_keys/deploy_key.pub
```

La clave pública (`deploy_key.pub`) se añade como Deploy Key en GitHub/GitLab; la clave
privada permanece únicamente en `ssh_keys/` del host. No versionarla ni compartirla.

### Solución de problemas de acceso a Docker

El GID del socket depende del daemon y del host (p. ej. `995`, `984` o `999`) y puede
cambiar al mover el repositorio de máquina o reiniciar Docker Desktop. Si dentro del
contenedor `docker ps` devuelve `permission denied while trying to connect to the docker
API at unix:///var/run/docker.sock`:

1. Comprobar en el host el GID real: `stat -c '%g' /var/run/docker.sock`.
2. Ejecutar `make down && make setup && make up`. `Makefile` y `setup.sh` detectan ese GID
   y actualizan `DOCKER_GID`, y `make up` recrea el contenedor con el grupo añadido.
3. Verificar dentro: `id` debe incluir ese GID y `docker ps` debe funcionar. Si falta, el
   entrypoint emite al arrancar un aviso con el GID del socket y los grupos del proceso.

Si el contenedor se lanza sin `make`, hay que pasar `--group-add <GID>` (o fijar
`DOCKER_GID=<GID>` antes de `docker compose up`). La ausencia de `sudo`, capabilities o
seccomp no es el problema: el acceso se resuelve únicamente por la pertenencia al grupo
del socket.

## Variables de ambiente

| Variable | Propósito |
|---|---|
| `SANDBOX_VERSION` | Versión SemVer del proyecto, exportada por `Makefile` desde `VERSION` y usada como etiqueta OCI de la imagen. |
| `DSH_VERSION` | Versión fijada de `@deepseek-ai/dsh` instalada en la imagen. Si existe `.env`, su valor tiene prioridad sobre el de `docker-compose.yml`. |
| `HOST_PORT` | Puerto publicado en la máquina host (por defecto `3080`). |
| `DOCKER_BIND_ADDRESS` | Dirección de escucha del mapeo de puerto (por defecto solo local). |
| `DSH_DATA_DIR` | Directorio host montado como datos de DSH (perfiles, sesiones, credenciales). |
| `WORKSPACE_DIR` | Directorio host montado como workspace del agente. |
| `DSH_UID`, `DSH_GID` | UID/GID del usuario no root del contenedor; `setup.sh` los rellena con los del host. |
| `DOCKER_GID` | GID añadido al contenedor para acceder a `/var/run/docker.sock`; `Makefile` y `setup.sh` lo detectan del socket del host en cada ejecución (por defecto `995`). Se puede forzar exportándolo en el entorno. |
| `SSH_KEYS_DIR` | Directorio host montado como `/ssh_keys` para Deploy Keys (por defecto `./ssh_keys`). |
| `TZ` | Zona horaria del contenedor. |

## Notas de implementación

- La imagen usa Node 24 (`node:24-bookworm`, v24.24.0) porque el paquete publicado declara
  `node ^24.22.3 || >= 26.13.1`.
- La imagen incluye Playwright `1.65.1` y Chromium/headless shell en
  `/opt/ms-playwright`, para poder inspeccionar la Web UI desde el propio contenedor.
- El CLI de Docker se instala como binario estático (`DOCKER_CLI_VERSION`, por defecto
  `29.10.2`) desde `download.docker.com`, seleccionando `x86_64`/`aarch64` según la
  arquitectura. `git` y `ssh-keygen` provienen de la imagen base `node:24-bookworm`.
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
