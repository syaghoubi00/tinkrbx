NAME ?= tinkrbx
IMAGE ?= localhost/tinkrbx:latest
NETWORK ?= $(NAME)
VOLUME ?= $(NAME)-home
ENV_FILE ?= .env.$(NAME)
DOMAIN ?= test
SSH_HOST ?= $(NAME).$(DOMAIN)
CPUS ?=
MEMORY ?=
RUN_ARGS ?=

.DEFAULT_GOAL := help

.PHONY: help build rebuild network volume create start stop remove logs shell admin ssh list

help:
	@printf '%s\n' 'make build | rebuild | network | volume | create | start | stop | remove | logs | shell | admin | ssh | list' \
	    'Overrides: NAME, IMAGE, NETWORK, VOLUME, ENV_FILE, DOMAIN, SSH_HOST, CPUS, MEMORY, RUN_ARGS' \
	    'Example: make create NAME=work-tinkrbx'

build:
	container build -f Containerfile -t "$(IMAGE)" .

rebuild:
	container build --pull --no-cache -f Containerfile -t "$(IMAGE)" .

network:
	container network inspect "$(NETWORK)" >/dev/null 2>&1 || container network create "$(NETWORK)"

volume:
	container volume inspect "$(VOLUME)" >/dev/null 2>&1 || container volume create "$(VOLUME)"

create: network volume
	@test -f "$(ENV_FILE)" || echo "Warning: $(ENV_FILE) not found; skipping environment provisioning." >&2
	container run -d \
	    --name "$(NAME)" \
	    --network "$(NETWORK)" \
	    $(if $(wildcard $(ENV_FILE)),--env-file "$(ENV_FILE)") \
	    --volume "$(VOLUME):/home" \
	    $(if $(strip $(CPUS)),--cpus "$(CPUS)") \
	    $(if $(strip $(MEMORY)),--memory "$(MEMORY)") \
	    $(RUN_ARGS) \
	    "$(IMAGE)"

start:
	container start "$(NAME)"

stop:
	container stop "$(NAME)"

remove:
	container rm "$(NAME)"

logs:
	container logs "$(NAME)"

shell:
	container exec -it --user dev --workdir /home/dev "$(NAME)" env HOME=/home/dev bash -l

ssh:
	ssh "dev@$(SSH_HOST)"

admin:
	container exec -it --user root --workdir /root "$(NAME)" env HOME=/root bash -l

list:
	container ls -a
