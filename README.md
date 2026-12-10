# deploy

Runs every project on one small server with Docker Compose, behind Caddy.

| Address              | Service                                   | Repository          |
| -------------------- | ----------------------------------------- | ------------------- |
| `DOMAIN`             | Portfolio (Next.js)                       | `portfolio`         |
| `pulso.DOMAIN`       | Web app, API (`/badge/*`) and worker      | `pulso`             |
| `abacus.DOMAIN`      | Web app, which forwards `/api` to the API | `abacus`            |
| `trama.DOMAIN`       | Web app, balancing over two instances     | `trama`             |
| `blackhole.DOMAIN`   | Static game                               | `black-hole-in-one` |

`www.DOMAIN` redirects to `DOMAIN`. Only Caddy publishes ports (80 and 443); it gets and
renews the HTTPS certificates. One PostgreSQL holds a database and a role per project, created
on first start by [`postgres/init.sh`](postgres/init.sh).

## Free hosting

Until there is a VPS, the projects run on free plans instead, with no domain of their own:

| Project           | Where                                                   |
| ----------------- | ------------------------------------------------------- |
| Portfolio         | Vercel, imported from its repository                    |
| Black Hole in One | Vercel, imported from its repository                    |
| Pulso, Abacus, Trama | Render, from [`render.yaml`](render.yaml), with Neon PostgreSQL |

Each Render service is a single container (`render/Dockerfile` in each project) that serves the
web app and its API together. The trade-offs of the free plans:

- A service sleeps after 15 minutes without visits; the next visit waits for it to wake
  (Abacus's JVM: about a minute).
- Pulso checks monitors only while awake, so it shows how the product works rather than
  monitoring around the clock.
- Trama runs one server instance instead of two.

To set it up:

1. **Neon**: create a project in AWS US East 1 (next to Render's Virginia region) and three
   databases in it: `pulso`, `abacus` and `trama`. Copy each one's connection string.
2. **Render**: New → Blueprint → this repository. Paste each connection string into its
   service's `DATABASE_URL`. Render builds and starts the three services.

Pooled Neon addresses work too: the services switch to the direct host themselves.

## Decisions

- **One VPS with Docker Compose** rather than a platform per project: Pulso's worker and
  Trama's WebSockets must stay up, which free tiers that sleep do not allow, and one server
  costs about 5 USD a month for all of it.
- **Caddy at the edge** for automatic HTTPS and a configuration short enough to read at once.
  Each web app's own image routes its paths (Abacus `/api`, Trama `/api` and `/ws` over two
  instances), so this repository only maps subdomains.
- **One PostgreSQL, one database and role per project**: one process to run, back up and
  upgrade, and still no project can read another's data.
- **Images are built on the server** from the repositories cloned next to this one. No
  registry to run; a build takes a few minutes and only happens on deploy.

## First deploy

On a fresh Ubuntu server with a user that can run Docker:

```bash
# 1. DNS: A records for DOMAIN and *.DOMAIN pointing at the server.
# 2. Docker
curl -fsSL https://get.docker.com | sh
# 3. Code: every repository side by side
mkdir -p ~/apps && cd ~/apps
for r in deploy pulso abacus trama black-hole-in-one portfolio; do git clone <url>/$r.git; done
# 4. Configuration
cd deploy && cp .env.example .env && nano .env   # secrets: openssl rand -hex 32
# 5. Start
docker compose up -d --build
docker compose ps
```

Allow only SSH, HTTP and HTTPS in the firewall (`ufw allow OpenSSH`, `ufw allow 80`,
`ufw allow 443`, `ufw enable`). Docker publishes only Caddy's ports.

## Update a project

```bash
cd ~/apps/pulso && git pull
cd ~/apps/deploy && docker compose up -d --build pulso-api pulso-worker pulso-web
```

Each backend applies its own migrations when it starts.

## Backups

[`scripts/backup.sh`](scripts/backup.sh) dumps every database to `backups/` and keeps the
last 14 days. Run it nightly:

```bash
crontab -e
# 30 3 * * * ~/apps/deploy/scripts/backup.sh >> ~/apps/deploy/backups/backup.log 2>&1
```

Copy `backups/` off the server too (or turn on the provider's server backups): a backup on
the same disk does not survive losing the server. To restore into an empty database volume:

```bash
gunzip -c backups/<date>.sql.gz | docker compose exec -T db psql -U postgres
```

## Try it locally

With `DOMAIN=localhost` in `.env`, Caddy serves `https://localhost`,
`https://pulso.localhost` and the others with its own local certificate authority (the
browser warns until you trust it, or use `curl -k`).
