# USER_DOC — How to use this project

This is for anyone who wants to run the stack, access the site, or check that things are working — without needing to understand how it's built.

---

## What's running

Three things are running under the hood:

**NGINX** is the only thing exposed to the internet. It receives your HTTPS request and forwards it to WordPress. You never talk to the other services directly.

**WordPress** is the actual website. It handles everything you see in the browser — pages, posts, the admin panel.

**MariaDB** is the database. WordPress stores all its content there. You don't interact with it directly unless something breaks and you need to debug.

---

## Starting and stopping

To start everything:
```bash
make
```

Wait about 10–15 seconds the first time. MariaDB and WordPress need a moment to initialize.

To stop without losing data:
```bash
make down
```

Your database and files stay intact. Next time you run `make`, everything picks up where it left off.

To wipe everything and start fresh:
```bash
make clean
```

This deletes the containers, images, and all stored data. Use it when you want a clean slate, not when you just want to restart.

---

## Accessing the site

Open your browser and go to:
```
https://<your_login>.42.fr
```

If it's the first time, your browser will show a warning about the certificate. That's because it's self-signed — click "Advanced" then "Proceed" (or whatever your browser says). It's safe, just not verified by a certificate authority.

### Admin panel

```
https://<your_login>.42.fr/wp-admin
```

Log in with the admin credentials from `secrets/credentials.txt`.

---

## Where credentials are stored

Everything sensitive is in the `secrets/` folder at the root of the project:

- `secrets/credentials.txt` — WordPress admin username and password
- `secrets/db_password.txt` — the database user password
- `secrets/db_root_password.txt` — the MariaDB root password

The `srcs/.env` file has the non-sensitive config: domain name, database name, usernames, etc.

None of these files are in Git. If you clone the repo on a new machine, you'll need to recreate them.

If you want to change a password, edit the relevant file and run `make re` to rebuild with the new values.

---

## Checking that everything is running

Quick check — list running containers:
```bash
docker ps
```

You should see three containers: `nginx`, `wordpress`, and `mariadb`. If one is missing, something went wrong.

To see what a specific container is doing:
```bash
docker logs nginx
docker logs wordpress
docker logs mariadb
```

To test that the site actually responds:
```bash
curl -k https://<your_login>.42.fr
```

If you get back a bunch of HTML, it's working.

To check that the database is up:
```bash
docker exec -it mariadb mysqladmin -u root -p status
```

Type the root password when it asks. If it prints something like `Uptime: 3821 Threads: 1 ...`, the database is healthy.

---

## Something isn't working

**Site isn't loading at all** — run `docker ps` and check all three containers are there. If not, run `make` again.

**502 Bad Gateway** — WordPress is probably still starting up. Wait 15 seconds and refresh. If it keeps happening, check `docker logs wordpress`.

**Can't log into wp-admin** — double-check the password in `secrets/credentials.txt`. Make sure you're not using "admin" as the username (the project forbids it).

**Certificate warning that blocks access** — some browsers are more aggressive. Try opening in a private window or use `curl -k` to verify the site is actually up.