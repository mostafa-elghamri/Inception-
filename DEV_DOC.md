# DEV_DOC — Setting up and working with the project

This covers everything a developer needs: how to set up the environment from scratch, how to build and run the project, useful commands for day-to-day work, and where the data actually lives.

---

## What you need installed

Before anything else, make sure your VM has:

- **Docker** (24.x or later) — check with `docker --version`
- **Docker Compose v2** (the plugin, not the old standalone) — check with `docker compose version`
- **make** — check with `make --version`
- **openssl** — for generating the TLS certificate

Everything needs to run inside a Virtual Machine. Running it directly on your host machine is against the project rules.

---

## How the repo is laid out

```
.
├── Makefile
├── secrets/                        # passwords go here, never committed
│   ├── credentials.txt
│   ├── db_password.txt
│   └── db_root_password.txt
└── srcs/
    ├── .env                        # config, not committed
    ├── docker-compose.yml
    └── requirements/
        ├── nginx/
        │   ├── Dockerfile
        │   ├── conf/               # nginx.conf and SSL certs
        │   └── tools/              # entrypoint script
        ├── wordpress/
        │   ├── Dockerfile
        │   ├── conf/               # php-fpm config
        │   └── tools/              # wordpress setup script
        └── mariadb/
            ├── Dockerfile
            ├── conf/               # mariadb config
            └── tools/              # db init script
```

---

## Setting up from scratch

### 1. Clone the repo

```bash
git clone <your-repo-url>
cd inception
```

### 2. Set up the `.env` file

```bash
cp srcs/.env.example srcs/.env
```

Edit `srcs/.env`. The minimum you need to fill in:

```env
DOMAIN_NAME=<your_login>.42.fr

MYSQL_DATABASE=wordpress
MYSQL_USER=wpuser

WP_ADMIN_USER=<anything except admin/administrator>
WP_ADMIN_EMAIL=you@example.com
```

Leave passwords out of `.env` — they come from secrets files.

### 3. Create the secrets files

```bash
mkdir -p secrets
echo "pick_a_strong_password" > secrets/db_password.txt
echo "another_strong_password" > secrets/db_root_password.txt
echo "wp_admin_password" > secrets/credentials.txt
```

These files are mounted inside containers at `/run/secrets/` at runtime. They're never baked into the image.

### 4. Generate a self-signed TLS certificate

```bash
mkdir -p srcs/requirements/nginx/conf/ssl

openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout srcs/requirements/nginx/conf/ssl/nginx.key \
  -out srcs/requirements/nginx/conf/ssl/nginx.crt \
  -subj "/CN=<your_login>.42.fr"
```

The NGINX Dockerfile copies these into the image at build time.

### 5. Add the domain to `/etc/hosts`

```bash
echo "127.0.0.1   <your_login>.42.fr" | sudo tee -a /etc/hosts
```

### 6. Create the host data directories

Docker volumes will store their data here:

```bash
mkdir -p /home/<your_login>/data/wordpress
mkdir -p /home/<your_login>/data/mariadb
```

If these don't exist when Docker tries to mount them, the containers fail to start.

---

## Building and running

### Start everything

```bash
make
```

This builds all three images from their Dockerfiles and starts the containers. First build takes a few minutes depending on your internet connection.

### Rebuild a single service after changes

```bash
docker compose -f srcs/docker-compose.yml build wordpress
docker compose -f srcs/docker-compose.yml up -d wordpress
```

### Full rebuild from scratch

```bash
make re
```

This stops everything, removes containers, images, and volumes, then rebuilds. Use this when you've changed a Dockerfile or want to reset the database.

---

## Day-to-day commands

**See what's running:**
```bash
docker ps
```

**Get a shell inside a container:**
```bash
docker exec -it nginx sh
docker exec -it wordpress sh
docker exec -it mariadb sh
```

**Follow logs:**
```bash
docker logs -f nginx
docker logs -f wordpress
docker logs -f mariadb
```

**Restart one container without rebuilding:**
```bash
docker restart wordpress
```

**Stop everything, keep the data:**
```bash
make down
```

**Stop everything and delete volumes too:**
```bash
make clean
```

**List volumes:**
```bash
docker volume ls
```

**Inspect a volume (see where it's stored on disk):**
```bash
docker volume inspect srcs_wordpress_data
```

---

## Where data is stored and how it persists

The two named volumes map to directories on the host:

```
/home/<your_login>/data/
├── wordpress/    ← wp-content, uploads, themes, plugins
└── mariadb/      ← actual database files
```

Docker manages these as named volumes, but the data physically sits in those directories. This means:

- `make down` stops the containers but leaves the data untouched
- `make` brings them back and WordPress finds everything exactly as it was
- `make clean` deletes the volumes, which deletes the data in those directories too
- If you manually delete `/home/<your_login>/data/`, you lose everything

The reason we use named volumes instead of bind mounts is that Docker manages the permissions and lifecycle. Bind mounts pointing directly to host paths are fragile — the path has to exist in the right place, with the right permissions, every time.

---

## Things that commonly go wrong

**Container exits immediately on startup** — you probably have `tail -f` or `sleep infinity` as your CMD. That's explicitly forbidden by the subject. Your service needs to run in the foreground as PID 1. Look into using `exec` in your entrypoint script to replace the shell with the actual process.

**MariaDB won't initialize** — usually a permissions issue on the data directory, or the init script ran before the socket was ready. Add a small loop in your entrypoint that waits for mysqld to be ready before running setup commands.

**WordPress shows "Error establishing database connection"** — the hostname in `wp-config.php` needs to match the MariaDB container name in docker-compose (e.g., `mariadb`). Docker's internal DNS resolves container names automatically, but only if they're on the same network.

**NGINX returns 502** — PHP-FPM isn't ready or the socket path doesn't match between the NGINX config and the PHP-FPM config. Both need to agree on whether they're using a TCP socket (`127.0.0.1:9000`) or a Unix socket (`/run/php/php-fpm.sock`).

**`docker compose` command not found** — you might have the old `docker-compose` (v1) installed. The project uses v2 syntax (`docker compose` with a space, not a hyphen).