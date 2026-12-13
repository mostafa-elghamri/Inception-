NAME        = inception

COMPOSE     = srcs/docker-compose.yml
DATA_DIR    = /home/moelgham/data

all: setup
	docker compose -f $(COMPOSE) up -d --build

setup:
	@mkdir -p $(DATA_DIR)/mariadb
	@mkdir -p $(DATA_DIR)/wordpress

down:
	docker compose -f $(COMPOSE) down

stop:
	docker compose -f $(COMPOSE) stop

start:
	docker compose -f $(COMPOSE) start

restart:
	docker compose -f $(COMPOSE) restart

logs:
	docker compose -f $(COMPOSE) logs -f

ps:
	docker compose -f $(COMPOSE) ps

clean: down
	docker system prune -af

fclean: down
	docker system prune -af --volumes
	sudo rm -rf $(DATA_DIR)

re: fclean all

.PHONY: all setup down stop start restart logs ps clean fclean re