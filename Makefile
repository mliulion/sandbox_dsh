COMPOSE ?= docker compose

# Capturar antes de importar .env si DOCKER_GID fue forzado por entorno o CLI.
DOCKER_GID_ORIGIN := $(origin DOCKER_GID)
DOCKER_GID_FORCED := $(DOCKER_GID)

# El archivo de ambiente puede no existir todavía (se crea con `make setup`).
-include .env

HOST_PORT ?= 3080

# Versión semántica del proyecto (SemVer 2.0.0), fuente: VERSION.
VERSION := $(strip $(shell cat VERSION))
export SANDBOX_VERSION := $(VERSION)

# GID del socket de Docker del host. Se detecta en cada invocación para no depender
# de un .env copiado de otra máquina; se puede forzar exportando DOCKER_GID=<gid>.
# `override` evita que un DOCKER_GID obsoleto en .env gane al valor detectado.
ifeq ($(filter environment command line,$(DOCKER_GID_ORIGIN)),)
DOCKER_SOCKET ?= /var/run/docker.sock
ifeq ($(wildcard $(DOCKER_SOCKET)),$(DOCKER_SOCKET))
override DOCKER_GID := $(shell stat -c '%g' "$(DOCKER_SOCKET)" 2>/dev/null || printf '995')
else
override DOCKER_GID := 995
endif
else
override DOCKER_GID := $(DOCKER_GID_FORCED)
endif
export DOCKER_GID

# Archivos no versionados por Git, incluidos los ignorados.
UNTRACKED_FILES = $$({ git ls-files --others --exclude-standard; \
                      git ls-files --others --ignored --exclude-standard; \
                    } | sort -u)

.PHONY: help version setup build up down clean logs untracked rm-untracked

help:
	@printf '%s\n' \
		'make version      Muestra la versión semántica del proyecto (VERSION).' \
		'make setup        Genera la configuración de ambiente y construye la imagen Docker.' \
		'make up           Levanta el contenedor, imprime la URL y sigue la salida.' \
		'make down         Detiene y retira el contenedor y sus volúmenes.' \
		'make clean        Igual que make down (alias explícito).' \
		'make logs         Sigue la salida del contenedor en ejecución.' \
		'make build        Reconstruye únicamente la imagen.' \
		'make untracked    Lista archivos no versionados, incluidos los ignorados.' \
		'make rm-untracked Borra esos archivos tras pedir confirmación.'

version:
	@printf '%s\n' "$(VERSION)"

setup:
	@sh scripts/setup.sh
	$(COMPOSE) build

build:
	$(COMPOSE) build

up:
	@test -f .env || { printf '%s\n' 'Falta la configuración de ambiente: ejecuta make setup.' >&2; exit 1; }
	$(COMPOSE) up -d
	@printf '\nDeepSeek Harness disponible en: http://localhost:%s/\n\n' "$(HOST_PORT)"
	@-$(COMPOSE) logs -f

down:
	$(COMPOSE) down --volumes --remove-orphans

clean: down

logs:
	$(COMPOSE) logs -f

untracked:
	@files="$(UNTRACKED_FILES)"; \
	if [ -z "$$files" ]; then \
		printf '%s\n' 'No hay archivos sin versionar.'; \
	else \
		printf '%s\n' "$$files"; \
	fi

rm-untracked:
	@files="$(UNTRACKED_FILES)"; \
	if [ -z "$$files" ]; then \
		printf '%s\n' 'No hay archivos sin versionar.'; \
		exit 0; \
	fi; \
	printf '%s\n' 'Archivos que se borrarán:'; \
	printf '%s\n' "$$files"; \
	count=$$(printf '%s\n' "$$files" | awk 'END { print NR }'); \
	printf '¿Borrar %s archivos? [y/N] ' "$$count"; \
	IFS= read -r answer || answer=''; \
	case "$$answer" in \
		y|Y|yes|YES|si|SI|sí|SÍ) \
			printf '%s\n' "$$files" | while IFS= read -r file; do \
				[ -f "$$file" ] || [ -L "$$file" ] || continue; \
				rm -f -- "$$file" || exit 1; \
			done; \
			printf '%s\n' "Borrados $$count archivos." \
			;; \
		*) \
			printf '%s\n' 'Cancelado.' \
			;; \
	esac
