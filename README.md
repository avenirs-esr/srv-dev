# srv-dev

Configuration of the Avenirs-ESR ePortfolio platform: one Docker Compose file per service, all
included by `docker-compose.yml`. Every component is an image published by its own repository;
srv-dev pulls and runs them, the same way on a developer machine and on the servers (dev,
qualif, recette).

## Prerequisites

Git and Docker with Compose v2 (Docker Desktop on Windows and macOS), on Windows, macOS
(Apple Silicon or Intel) or Linux: the images are published for `linux/amd64` and `linux/arm64`.
Node.js is only needed to commit in srv-dev (Husky and commitlint, `npm install` once).

**Windows:** clone with LF line endings (`.gitattributes` enforces it), the configuration files
are read by Linux containers.

## Install

```bash
git clone git@github.com:avenirs-esr/srv-dev.git && cd srv-dev
cp .env.example .env
cp .secrets.env.example .secrets.env   # then fill in every value (Vaultwarden)
docker compose up -d
```

`.env.example` runs srv-dev on a developer machine as is. Update to the latest images and
configuration:

```bash
git pull
docker compose pull && docker compose up -d
```

## Configuration

Two files at the root, written once per machine and kept out of git. Docker Compose reads both
for every service (`include` in `docker-compose.yml`); a value in `.secrets.env` wins.

| File | Content | Example |
| --- | --- | --- |
| `.env` | Settings of the machine: public name of CAS and label of its SAML volume, test routes of the gateway, file storage, public host, seeders, image tags | `.env.example` |
| `.secrets.env` | Secrets: database passwords, API keys, CAS keys, OIDC client, HMAC secret, S3 credentials | `.secrets.env.example` |

On a server, both files are kept in Vaultwarden, one entry per server. Docker Compose refuses
to start when a required secret is missing. The configuration of the Java services is in the
`environment` of `services/avenirs-portfolio/docker-compose.yml`, with the Spring property names;
`docker compose config avenirs-portfolio-api` shows what a container receives.

## Images

| Component | Repository | Tag variable (default `develop`) |
| --- | --- | --- |
| Portfolio services | avenirs-portfolio-api, -back-office, -platform, -interoperability, -statistics, -security | `AVENIRS_PORTFOLIO_<SERVICE>_IMAGE_TAG` |
| Fronts (`/cofolio/`, `/back-office/`) | avenirs-cofolio-client | `AVENIRS_COFOLIO_CLIENT_IMAGE_TAG`, `AVENIRS_COFOLIO_BACKOFFICE_CLIENT_IMAGE_TAG` |
| CAS | [avenirs-cas](https://github.com/avenirs-esr/avenirs-cas) | `AVENIRS_CAS_IMAGE_TAG` |
| Gateway (APISIX) | [avenirs-gateway](https://github.com/avenirs-esr/avenirs-gateway) | `AVENIRS_GATEWAY_IMAGE_TAG` |

A tag is a branch, a git tag or `sha-<commit>`, set in `.env`, e.g.
`AVENIRS_PORTFOLIO_SECURITY_IMAGE_TAG=1.2.0`, then `docker compose up -d avenirs-portfolio-security`.
The deployment of qualif and recette writes them from `tags.conf` of avenirs-deployment.

## Commands

From the srv-dev folder:

| Need | Command |
| --- | --- |
| Start or update | `docker compose pull && docker compose up -d --remove-orphans` |
| Restart one service on a new image | `docker compose pull avenirs-portfolio-api && docker compose up -d avenirs-portfolio-api` |
| Logs of a service | `docker compose logs -f avenirs-portfolio-api` |
| State of the containers | `docker compose ps` |
| Stop | `docker compose down` |
| Start from scratch (deletes every volume: databases, files, CAS keys) | `docker compose down -v`, then start |
| Database of a service | see *Database initialisation* |
| Backups and restore of PostgreSQL | see [services/postgresql/README-backup.md](services/postgresql/README-backup.md) |

## End-points

- `http://<server>/cofolio/` and `http://<server>/back-office/`: the fronts
- `http://<server>/apim/` (fixed mock tokens) and `http://<server>/apim/v1/` (session): the API
- `http://<server>/cas` -> e.g.:  `http://<server\>/cas/login`
- `http://<server>/avenirs-portfolio-api/swagger-ui/index.html`, `http://<server>/avenirs-portfolio-security/swagger-ui/index.html`
- `http://<server>/api-specs/openapi-merged.json`: merged specification of the services, built into the gateway image

HTTPS on port 443 uses the self-signed certificate of the gateway image ([avenirs-gateway](https://github.com/avenirs-esr/avenirs-gateway)).

## Database initialisation
The roles and databases of the micro-services are created by
*services/postgresql/init/10-avenirs-databases.sh*, mounted in `/docker-entrypoint-initdb.d`:
PostgreSQL runs it on its first start (empty data directory). The passwords come from
`.secrets.env` (`SEC_AVENIRS_PORTFOLIO_*_DB_PASSWORD`). The tables are then created by each
service at startup (Liquibase).<br/>
The same script creates or deletes the database of one service on a running stack:
`<service>` is one of `api`, `back-office`, `platform`, `interoperability`, `statistics`, `security`:

```bash
# Roles and databases that are missing, for every service (or one: add create <service>)
docker compose exec postgresql-primary /docker-entrypoint-initdb.d/10-avenirs-databases.sh
# Delete the database and the roles of a service
docker compose exec postgresql-primary /docker-entrypoint-initdb.d/10-avenirs-databases.sh drop <service>
```

Empty database of a service, filled again by the service: delete it, create it, then restart
the service (Liquibase creates the tables and the services load their demo data):

```bash
docker compose exec postgresql-primary /docker-entrypoint-initdb.d/10-avenirs-databases.sh drop <service>
docker compose exec postgresql-primary /docker-entrypoint-initdb.d/10-avenirs-databases.sh create <service>
docker compose restart avenirs-portfolio-<service>
```

### Data of the platform service
`avenirs-portfolio-platform` took over the tools, terms of use, website contents, configurations and
their files from the back-office. On a server which already holds data, copy them once the service
has started (it creates its tables):

```bash
# 1. SEC_AVENIRS_PORTFOLIO_PLATFORM_DB_PASSWORD set in .secrets.env
docker compose up -d postgresql-primary
docker compose exec postgresql-primary /docker-entrypoint-initdb.d/10-avenirs-databases.sh create platform
docker compose up -d avenirs-portfolio-platform
# 2. Copy, then route the endpoints to platform (update of the gateway)
services/postgresql/import-platform-data.sh
```

The tables of the back-office are only read. The script refuses to overwrite tools or terms of use
already in platform; `--replace` does it, for a second copy just before the gateway is updated. Never
use it afterwards: it would delete what was entered since.

### Demo data
The api, back-office and security services load their dataset (CSV files shipped in each image,
`src/main/resources/dataset`) into an empty database at startup (`SEEDER_ENABLED`, set in
*services/avenirs-portfolio/docker-compose.yml*). A database which already holds data is left
untouched. It is on by default; a server without demo data (qualif, recette) sets
`AVENIRS_PORTFOLIO_SEEDER_ENABLED=false` in its `.env`.

To go back to the initial demo data, sample documents included, recreate the database of the service
(`drop`, `create` and `restart` above). On a server where the services have an `ADMIN_TOKEN`,
`POST /admin/seeding/run` (api), `/back-office/seeder/reset` and `/security/seeder/reset` do the same
without a restart, with the `X-ADMIN-TOKEN` header.

How to change the dataset: README of
[avenirs-portfolio-common](https://github.com/avenirs-esr/avenirs-portfolio-common#demo-dataset).

### Connecting to PostgreSQL
Without a password only from inside the container (`docker exec … psql`, pgBackRest).
Any network connection, including the published port 65432, needs the role's password:
`SEC_POSTGRES_PASSWORD` for `pguser`, `SEC_AVENIRS_PORTFOLIO_*_DB_PASSWORD` for the
databases of the services. To run Liquibase from a service repository (for instance
`mvn liquibase:diff` to write a changelog), pass it with `-Dliquibase.password=…`.

## Gateway (APISIX) and CAS

Both run from images built by their own repository; srv-dev only holds their compose file.

- [avenirs-gateway](https://github.com/avenirs-esr/avenirs-gateway): APISIX in standalone mode,
  with its routes (generated from the OpenAPI specifications of the services) and its Lua plugins
  baked in. Image tag: `AVENIRS_GATEWAY_IMAGE_TAG` (default `develop`).
- [avenirs-cas](https://github.com/avenirs-esr/avenirs-cas): the CAS overlay and its FER/SAML
  code (SAML setup: README-SAML.md of that repository). Image tag: `AVENIRS_CAS_IMAGE_TAG`
  (default `develop`).

To try a change of one of them, build its image with the tag `local` in its repository, then set
the tag to `local` in `.env` and run `docker compose up -d apisix` (or `cas`).
The security context is signed with `AVENIRS_PORTFOLIO_HMAC_SECRET` (`.secrets.env`), shared by
the gateway and the services: after a change, `docker compose up -d` recreates them all.


## Moving an existing machine from the bootstrap

Up to this version, the bootstrap (`npm run deploy`) generated `.env` and `services/avenirs-portfolio/.env`. Their
values become the `.env` of the machine, once:

```bash
cat services/avenirs-portfolio/.env >> .env
rm services/avenirs-portfolio/.env
```

then add `AVENIRS_PORTFOLIO_HMAC_SECRET` to `.secrets.env` if it is not there (any random value,
e.g. `openssl rand -base64 32`; it was renewed by every deployment before) and run
`docker compose up -d`. The containers move to the network of the Compose project
(`srv-dev_default`); the former `avenirs-network` is unused and can be removed with
`docker network rm avenirs-network`. The volumes keep their names.
Docker Compose then warns that `srv-dev_file-storage` "was not created by Docker Compose": the
volume is used as is, the warning can be ignored.

## Test

```bash
curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' http://localhost/apim/v1/auth/login
# 302 to /cas/oidc/authorize?client_id=APIMClientId...
```
