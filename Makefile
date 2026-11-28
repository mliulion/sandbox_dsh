COMPOSE ?= docker compose

# El archivo de ambiente puede no existir todavía (se crea con `make setup`).
-include .env

HOST_PORT ?= 3080

.PHONY: help setup build up down clean logs

help:
	@printf '%s\n' \
		'make setup  Genera la configuración de ambiente y construye la imagen Docker.' \
		'make up     Levanta el contenedor con docker compose, imprime la URL y sigue la salida.' \
		'make down   Detiene y retira el contenedor y sus volúmenes.' \
		'make clean  Igual que make down (alias explícito).' \
		'make logs   Sigue la salida del contenedor en ejecución.' \
		'make build  Reconstruye únicamente la imagen.'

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
