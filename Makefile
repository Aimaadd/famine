NAME      := Famine

CC        := gcc
CFLAGS    := -Wall -Wextra -Werror -O2 -std=c11
CPPFLAGS  := -Iincludes -D_GNU_SOURCE

SRC_DIR   := srcs
OBJ_DIR   := build

SRCS      := $(SRC_DIR)/main.c $(SRC_DIR)/elf.c $(SRC_DIR)/inject.c \
             $(SRC_DIR)/bonus.c
OBJS      := $(SRCS:$(SRC_DIR)/%.c=$(OBJ_DIR)/%.o)
DEPS      := $(OBJS:.o=.d)

DOCKER_IMG := famine
DOCKER_PLATFORM := linux/amd64

.PHONY: all test bonus-test pack clean fclean re docker-build docker-test \
        docker-bonus-test docker-shell

all: $(NAME)

test: $(NAME)
	bash tests/run.sh

bonus-test: $(NAME)
	bash tests/run_bonus.sh

pack: $(NAME)
	@if command -v upx >/dev/null 2>&1; then \
		upx -9 -o $(NAME).packed $(NAME); \
	else \
		echo "upx not installed; install upx to build a packed binary" >&2; \
		exit 1; \
	fi

$(NAME): $(OBJS)
	$(CC) $(CFLAGS) $(OBJS) -o $@

$(OBJ_DIR)/%.o: $(SRC_DIR)/%.c | $(OBJ_DIR)
	$(CC) $(CFLAGS) $(CPPFLAGS) -MMD -MP -c $< -o $@

$(OBJ_DIR):
	mkdir -p $(OBJ_DIR)

clean:
	rm -rf $(OBJ_DIR)

fclean: clean
	rm -f $(NAME) $(NAME).packed

re: fclean all

docker-build:
	docker build --platform=$(DOCKER_PLATFORM) -t $(DOCKER_IMG) .

docker-test: docker-build
	docker run --rm --platform=$(DOCKER_PLATFORM) $(DOCKER_IMG)

docker-bonus-test: docker-build
	docker run --rm --platform=$(DOCKER_PLATFORM) $(DOCKER_IMG) bash tests/run_bonus.sh

docker-shell: docker-build
	docker run --rm -it --platform=$(DOCKER_PLATFORM) \
		-v "$(CURDIR)":/famine $(DOCKER_IMG) bash

-include $(DEPS)
