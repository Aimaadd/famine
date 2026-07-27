NAME      := Famine

CC        := gcc
CFLAGS    := -Wall -Wextra -Werror -O2 -std=c11
CPPFLAGS  := -Iincludes -D_GNU_SOURCE

SRC_DIR   := srcs
OBJ_DIR   := build

SRCS      := $(SRC_DIR)/main.c $(SRC_DIR)/elf.c $(SRC_DIR)/inject.c
OBJS      := $(SRCS:$(SRC_DIR)/%.c=$(OBJ_DIR)/%.o)
DEPS      := $(OBJS:.o=.d)

DOCKER_IMG := famine
DOCKER_PLATFORM := linux/amd64

.PHONY: all clean fclean re docker-build docker-test docker-shell

all: $(NAME)

$(NAME): $(OBJS)
	$(CC) $(CFLAGS) $(OBJS) -o $@

$(OBJ_DIR)/%.o: $(SRC_DIR)/%.c | $(OBJ_DIR)
	$(CC) $(CFLAGS) $(CPPFLAGS) -MMD -MP -c $< -o $@

$(OBJ_DIR):
	mkdir -p $(OBJ_DIR)

clean:
	rm -rf $(OBJ_DIR)

fclean: clean
	rm -f $(NAME)

re: fclean all

# --- Docker (build/run the project in a Linux x86_64 environment) ---
docker-build:
	docker build --platform=$(DOCKER_PLATFORM) -t $(DOCKER_IMG) .

docker-test: docker-build
	docker run --rm --platform=$(DOCKER_PLATFORM) $(DOCKER_IMG)

docker-shell: docker-build
	docker run --rm -it --platform=$(DOCKER_PLATFORM) \
		-v "$(CURDIR)":/famine $(DOCKER_IMG) bash

-include $(DEPS)
