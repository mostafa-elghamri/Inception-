# Inception — README.md

*This project has been created as part of the 42 curriculum by moelgham.*

## Description

Inception is a 42 school project where you build a small web infrastructure using Docker. Instead of installing everything on one machine, you split each service into its own container. NGINX handles incoming traffic, WordPress runs the site, and MariaDB stores the data. They all talk to each other through a private Docker network, and the only way in from the outside is through NGINX on port 443.

Everything is built from scratch. No pulling pre-made images from Docker Hub except the base Alpine or Debian. You write your own Dockerfiles, configure each service yourself, and wire it all together with docker-compose. The whole thing runs inside a virtual machine, as the subject requires.

The point of the project is not just to get a website running. It is to understand what each layer of a modern web stack actually does. NGINX is not just a web server, it is a reverse proxy and a TLS terminator. WordPress is not just a PHP application, it is a PHP-FPM pool with specific requirements about sockets and permissions. MariaDB is not just a database, it is a stateful service that has to initialize, persist, and survive restarts. Building each of them by hand makes those roles visible.

## Design choices

### Virtual Machines vs Docker

A virtual machine is a full computer running inside your computer. It has its own kernel, its own operating system, its own everything. That level of isolation is useful when you actually need a different OS or when you need to simulate a completely separate machine.

Docker containers are different. They share the host kernel, but each container has its own filesystem, its own network namespace, and its own process tree. They start in milliseconds, they're a few megabytes, and they don't waste resources running an OS that you don't need. For a project like this one, where the goal is to isolate three services that all run on the same Linux kernel anyway, containers are the natural choice.

### Secrets vs Environment Variables

Environment variables are convenient but they have a real problem. Anyone who can run `docker inspect` on a container can see every environment variable in plain text. If your database password is in an environment variable, it's not really secret.

Docker secrets work differently. They're mounted as files inside the container at `/run/secrets/`, they exist only in memory, and they're never baked into the image. That means they don't show up in `docker inspect`, they don't show up in the image history, and they don't leak into logs.

So the rule in this project is simple. Non-sensitive configuration goes in `.env` (domain name, database name, usernames). Passwords and credentials go in `secrets/`. That's the pattern the subject asks for, and it's the pattern that makes sense.

### Docker Network vs Host Network

With host networking, a container shares the host's network stack directly. Every port it opens is immediately visible on the host, and there's no isolation between containers and the host network.

With a bridge network, which is what this project uses, containers live in their own private network. They can talk to each other using container names as hostnames, but nothing is exposed to the outside unless you explicitly publish a port. Only NGINX publishes a port (443), so it is the only way into the infrastructure. That means if you want to talk to MariaDB, you have to go through NGINX and WordPress first, and that is exactly the kind of constraint that makes the system secure by default.

### Docker Volumes vs Bind Mounts

A bind mount links a specific path on the host to a path inside the container. It's simple, but it's fragile. If the host path doesn't exist, or if you move the directory, the container breaks. Permissions are also tricky because the container and the host have to agree on user IDs and file ownership.

A named volume is managed by Docker. Docker knows where it lives, Docker knows how to back it up, and Docker handles the permissions in a consistent way. When you rebuild the containers, the volume stays exactly as it was, so the data persists without you having to think about it.

In this project, both volumes are stored under `/home/<login>/data/` on the host, one for WordPress files and one for MariaDB data. But they are still named volumes, not bind mounts, and that distinction matters for portability and for the way Docker handles them.

## Instructions

### Requirements

You need a Linux virtual machine, Docker, Docker Compose v2, make, and openssl. Everything runs inside the VM, not on your host machine, because the subject requires it and because container networking behaves differently on macOS and Windows.

### First-time setup

Clone the repository and go inside it. Copy the example environment file, then open `srcs/.env` and fill in your login, your domain (which should be `<your_login>.42.fr`), and your database and WordPress usernames.

Create the secrets files. There are three of them: the database password, the database root password, and the WordPress admin credentials. These files should never be committed to Git.

Generate a self-signed TLS certificate with openssl. The NGINX Dockerfile copies it into the image at build time, and the server uses it to terminate HTTPS connections.

Add your domain to `/etc/hosts` so that `https://<your_login>.42.fr` resolves to 127.0.0.1 on your VM. Create the two data directories under `/home/<your_login>/data/` because Docker will mount them as volumes and they need to exist before the containers start.

Then run `make`. The first build takes a few minutes depending on your internet connection, but after that, `make` and `make down` are quick.

### Running the project

```bash
make          # build and start everything
make down     # stop containers, keep data
make clean    # remove everything including volumes
make re       # clean rebuild from scratch
make logs     # follow logs from all containers
```

The site is available at `https://<your_login>.42.fr`. The admin panel is at `https://<your_login>.42.fr/wp-admin`, and you log in with the credentials from `secrets/credentials.txt`. Your browser will warn about the certificate because it is self-signed, which is expected.

### Testing

The quickest check that everything is running is `docker ps`, which should show three containers. If one is missing, `docker logs <container>` usually tells you why. To check that the site responds, `curl -k https://<your_login>.42.fr` should return HTML. To check that the database is alive, `docker exec -it mariadb mysqladmin -u root -p status` should print something like `Uptime: 3821 Threads: 1`.

The USER_DOC.md and DEV_DOC.md files at the root of the repository go into more detail about everyday usage and about the developer workflow.

## Project structure

```
.
├── Makefile
├── README.md
├── USER_DOC.md
├── DEV_DOC.md
├── secrets/
│   ├── credentials.txt
│   ├── db_password.txt
│   └── db_root_password.txt
└── srcs/
    ├── .env
    ├── docker-compose.yml
    └── requirements/
        ├── nginx/
        │   ├── Dockerfile
        │   ├── conf/
        │   └── tools/
        ├── wordpress/
        │   ├── Dockerfile
        │   ├── conf/
        │   └── tools/
        └── mariadb/
            ├── Dockerfile
            ├── conf/
            └── tools/
```

Each service has its own directory with a Dockerfile, a configuration folder, and a tools folder for the entrypoint script. The docker-compose.yml at the top of `srcs/` ties them together.

## What I learned

The first lesson was that PID 1 matters. My first entrypoint script was a shell script that started the service with a trailing `tail -f` to keep the container alive. The subject forbids this, and for good reason. The shell becomes PID 1, the real service becomes a child, and the signal handling breaks. The correct pattern is to use `exec` in the entrypoint so that the service replaces the shell and becomes PID 1 itself, receiving signals directly and shutting down cleanly.

The second lesson was about socket communication between PHP-FPM and NGINX. I spent hours trying to figure out why NGINX was returning 502 when both containers were running fine. The problem was that they disagreed about where the socket lived: NGINX was configured to look for a Unix socket at one path, and PHP-FPM was listening on a TCP socket at a different address. Once both sides agreed on the same endpoint, everything worked. It was a good reminder that in a multi-container setup, the network config is part of the contract.

The third lesson was about volumes and permissions. MariaDB needs to write to its data directory, and if the directory on the host has the wrong permissions, the container starts but the database initialization fails silently. Getting the permissions right between Docker's internal user, the host's user, and the mounted volume was fiddly, and the fix was to make the entrypoint script chown the data directory before starting the database. That kind of detail is exactly what Docker abstracts away in a simple setup and exactly what you have to handle when you're building the infrastructure yourself.

## Resources

The 42 Inception subject. The Docker documentation, especially the pages on Dockerfiles, volumes, and secrets. The docker-compose file reference, which is the most useful page when you forget a key name. The NGINX documentation, especially the section on reverse proxying and TLS. The MariaDB knowledge base, especially the pages on initialization and on configuration. The PHP-FPM manual, which explains the difference between Unix sockets and TCP sockets and when to use each. wp-cli, which is what I used to script the WordPress installation without having to click through the setup wizard. And the article about the PID 1 problem in containers, which changed how I write entrypoint scripts.

### How AI was used

I used AI as a learning and debugging assistant, not as a code generator. Every line in the Dockerfiles, the entrypoint scripts, the NGINX config, the PHP-FPM config, and the MariaDB config was written, tested, and can be explained by me.

I used it mainly for three things. First, to understand concepts that were new to me, like how PHP-FPM communicates with NGINX, how Docker secrets are actually stored, and what the PID 1 problem is. In each case I asked for an explanation, then verified the answer by reading the official documentation or by testing in a small container.

Second, to debug. When a container crashed on startup, when NGINX returned 502, or when WordPress could not connect to the database, I described the error and the setup, got possible causes, and tested each one in isolation. The socket mismatch between NGINX and PHP-FPM was found this way, and so was the permissions issue on the MariaDB data directory.

Third, to help me write this README and the two documentation files (USER_DOC.md and DEV_DOC.md). The technical content, the design decisions, and the descriptions of the code are mine.

I followed the 42 rules carefully. No AI generated code was committed. During the evaluation I can walk through every Dockerfile, explain why each service is set up the way it is, explain the difference between the four pairs of concepts the subject asks about (VMs vs Docker, secrets vs env vars, network vs host, volumes vs bind mounts), and make small modifications on request.
