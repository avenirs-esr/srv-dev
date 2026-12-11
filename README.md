# Development Environment - srv-dev
The repository can be used to install the services and all the development environment for the Avenirs-ESR's ePortfolio.

It is based on bash scripts for bootstraping and cleaning and a main docker compose file that includes a docker compose file for each service to deploy.
The main bootstrap script will invoque the bootstrap script for each service. A service bootstrap script may create the docker volumes on file system, 
check the branch (if a git submodule), and create a .env file to propagate the settings.

## Prerequisites
Works the same on Windows (PowerShell, cmd or Git Bash), macOS (Apple Silicon or Intel)
and Linux. The machine only needs:
- Git,
- Docker with Compose v2 (Docker Desktop on Windows and macOS),
- Node.js >= 18 (only to run `npm run ...`),
- the `.secrets.env` file (Vaultwarden, see `.secrets.env.example`).

The `JASYPT_ENCRYPTOR_PASSWORD` environment variable is not needed anymore.

Bash, sed, openssl, Java or psql are **not** needed on the machine: the bootstrap
scripts run in a tools container (`tools/Dockerfile`, `compose.tools.yaml`), started by
`scripts/srv-dev.mjs` behind each `npm run` command. The service images are published for
`linux/amd64` and `linux/arm64`, so the same image runs on every machine.
Maven is not needed either: the services apply their Liquibase migrations at startup.

**Windows:** clone with LF line endings, the scripts are read by Linux containers.
`.gitattributes` enforces it for srv-dev itself; for the submodules, set it once before cloning:
<pre>
git config --global core.autocrlf input
</pre>
An existing clone in CRLF can be fixed with `.\convert-to-lf.ps1` (PowerShell, in the srv-dev folder).

## Architecture experimentation
<figure>
<img src="https://avenirs-esr.github.io/dev-doc/assets/images/docker-containers.png" alt="Architecture diagram">
<figure>
<figcaption>
Technical architecture experimentation
</<figcaption>

## Tree structure  (extract)

<pre>
. 
├── docker-compose.yml              Main docker compose file
├── scripts                         Main Scripts directory
│   ├── srv-dev-bootstrap.sh        Main bootstrapping script
│   ├── srv-dev-clean.sh            Removes all the bootstrap modifications
│   ├── srv-dev-commons.sh          Helpers and constants for the bash scripts
│   └── srv-dev-env.sh              Main environment file : can override the services environment files.
└── services
    ├── apisix
    │   ├── apisix-dashboard        git submodule https://github.com/apache/apisix-dashboard.git
    │   ├── apisix-docker           git submodule: https://github.com/apache/apisix-docker.git
    │   ├── avenirs-apisix-overlay  
    │   │   ├──  apisix-dashboard   
    │   │   │      ├── web
    │   │   │      │     └── config
    │   │   │      │           └── config.ts
    │   │   │      └── Dockerfile
    │   │   └──  apisix-docker      
    │   │          └── example
    │   │                └── docker-compose.yml
    │   │   
    │   │
    │   └──  scripts                       
    │           ├── apisix-bootstrap.sh     Apisix bootsrapping script
    │           ├── apisix-clean.sh         Reverts Apisix bootstrapping
    │           └── apisix-env.sh           Apisix environment file
    │
    ├── apache                              Proxy for the docker containers
    │        ├── avenir-apache-overlay
    │        │    ├── conf
    │        │    │    ├── extra   
    │        │    │    │    ├── avenirs.conf     Proxy rules
    │        │    │    │    └── httpd-ssl.conf
    │        │    │    └── httpd.conf
    │        │    └── htdocs
    │        └── scripts
    │  
    ├── cas
    │   ├── avenirs-cas-overlay     git submodule: https://github.com/apereo/cas-overlay-template.git 
    │   │   ├── build.gradle
    │   │   ├── docker-compose.yml
    │   │   ├── Dockerfile
    │   │   ├── entrypoint.sh
    │   │   └── etc
    │   │       └── cas
    │   │           ├── config
    │   │           │   ├── cas.properties
    │   │           │   └── log4j2.xml
    │   │           ├── services
    │   │           │   ├── all-1649925263.json
    │   │           │   └── apim-4000.json
    │   │           └── thekeystore
    │   ├── cas-overlay-template
    │   └── scripts
</pre>

## Scripts
The scripts are located in the folders "scripts"; in the root for the main ones, and in each service directory for specific ones.
The services' scripts can be executed via the main ones: srv-dev-bootstrap or srv-dev-clean.sh or individually directly.


# Installation

<pre>
git clone git@github.com:avenirs-esr/srv-dev.git --recurse
cd srv-dev/
npm i
npm run deploy
</pre>

This instructions will :
1. Download the project and all its  submodules (--recurse option).
2. Run the bootstratp scripts (the main one and the ones associated to each service).
3. Download / generate the docker images.
4. Run the containers associated to each service (via docker-compose).

Available npm scripts :
- npm run deploy: bootstrap each service and run the containers.
- npm run clean: stop the containers and reset all modifications made via the bootstrap scripts.
- npm run purge: idem as clean + docker system prune -a and docker volume prune
- npm run reset: resets all the services as if they were just installed
- npm run deploy-dev: idem as deploy without detaching the containers
- npm run sh: opens a shell in the tools container (`npm run sh -- "bash scripts/..."` runs one command)
- npm run sync-modules: synchronize the submodules and set the head to the master or main branch (handles detached head)
- npm run sync: synchronizes everythind (without detached head)



## Portfolio API image

`avenirs-portfolio-api` is no longer built here: its CI publishes the image
`ghcr.io/avenirs-esr/avenirs-portfolio-api` (tags: branch name, git tag,
`sha-<commit>`), and Compose pulls it. The version is chosen with
`AVENIRS_PORTFOLIO_API_IMAGE_TAG` (default `develop`), for example
`AVENIRS_PORTFOLIO_API_IMAGE_TAG=1.2.0 docker compose up -d avenirs-portfolio-api`.

The configuration is not baked into the image anymore: it is written in
`services/avenirs-portfolio/docker-compose.yml` (see below), so a new bootstrap
(for instance the HMAC secret rotation) only needs
`docker compose up -d avenirs-portfolio-api`, without rebuilding.

## Cofolio applications images

The Portfolio services (`avenirs-portfolio-api`, `-security`, `-back-office`,
`-interoperability`, `-statistics`) and the two front-end applications (`avenirs-cofolio-client`
under `/cofolio/`, `avenirs-cofolio-backoffice-client` under `/back-office/`) are no
longer built here: each repository publishes its image on GHCR
(`ghcr.io/avenirs-esr/<name>`, amd64 and arm64) and Compose pulls it.

The version is the `develop` branch by default. Another branch, a git tag or a
`sha-<commit>` can be selected per service in `.secrets.env`,
e.g. `AVENIRS_PORTFOLIO_SECURITY_IMAGE_TAG=1.2.0`, then `npm run security:restart`.

## Portfolio configuration

There is no overlay nor generated `env.properties` anymore: the configuration of
the Java services is in the `environment` of `services/avenirs-portfolio/docker-compose.yml`,
with the Spring property names (`spring.datasource.url`, `app.server.url`...).
Docker Compose reads three files for it (root `docker-compose.yml`, `include`):

| File | Content | Written by |
|------|---------|------------|
| `.env` | versions, network, profiles | bootstrap |
| `services/avenirs-portfolio/.env` | file storage settings, from `AVENIRS_PORTFOLIO_STORAGE_BACKEND` | bootstrap, rewritten on every run |
| `.secrets.env` | secrets, HMAC secret, settings of the server (`AVENIRS_PUBLIC_HOST`, `AVENIRS_PORTFOLIO_SEEDER_ENABLED`, `*_IMAGE_TAG`) | by hand (see `.secrets.env.example`); HMAC renewed by the bootstrap |

To check the configuration a container receives: `docker compose config avenirs-portfolio-api`.
The front-end images are built for srv-dev: the API is reached through `http://localhost/apim/`.

## Test
<pre>
curl "http://localhost/apim" --head | grep Server
</pre>
<pre>
  % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                 Dload  Upload   Total   Spent    Left  Speed
  0     0    0     0    0     0      0      0 --:--:-- --:--:-- --:--:--     0
 Server: APISIX/3.6.0
</pre>


## End-points

- `http://<server>/apisix-api/`
- `http://<server>/apim/`
- `http://<server>/apisix-ui/`
- `http://<server>/cas` -> e.g.:  `http://<server\>/cas/login` 

## Database initialisation
The roles and databases of the micro-services are created by
*services/postgresql/init/10-avenirs-databases.sh*, mounted in `/docker-entrypoint-initdb.d`:
PostgreSQL runs it on its first start (empty data directory). The passwords come from
`.secrets.env` (`SEC_AVENIRS_PORTFOLIO_*_DB_PASSWORD`). The tables are then created by each
service at startup (Liquibase).<br/>
The same script creates or deletes the database of one service on a running stack:
<pre>
npm run db:init             # creates the roles and databases that are missing, for every service
npm run db:init -- api      # same, for one service
npm run db:clean -- api     # deletes the database and the roles of a service
npm run db:reset -- api     # empty database, then restarts the service: Liquibase creates the
                            # tables and the seeders fill them (api: storage volume reset too)
</pre>

### Seeders
The api, back-office, interoperability and security services fill an empty database with
demo data at startup (`SEEDER_ENABLED`, set in *services/avenirs-portfolio/docker-compose.yml*).
They are on by default; a server whose data must not be seeded (qualif, recette) sets
`export AVENIRS_PORTFOLIO_SEEDER_ENABLED=false` in its `.secrets.env`.
The sample files of the seeded documents ship in the api image (`seed-files/` of the api
repository): Docker copies them into the `srv-dev_file-storage` volume when it is created,
and `npm run storage:reset` puts them back.

### Connecting to PostgreSQL
Without a password only from inside the container (`docker exec … psql`, pgBackRest).
Any network connection, including the published port 65432, needs the role's password:
`SEC_POSTGRES_PASSWORD` for `pguser`, `SEC_AVENIRS_PORTFOLIO_*_DB_PASSWORD` for the
databases of the services. To run Liquibase from a service repository (for instance
`mvn liquibase:diff` to write a changelog), pass it with `-Dliquibase.password=…`.

## APISIX Initialisation

The APISIX initialization scripts can be placed in the folder: *services/apisix/scripts/initialization.*<br/>
**apisix-generate-routes-from-open-api.sh** can be used to generate the routes from the openapi.json file.<br/>
Theses scripts are executed by a specific initialization container and the entry point is
*init-routes.sh.*<br/>
N.B: the extension curl.sh is used to filter the scripts, e.g.: 10-updateprofile-route.curl.sh.


## Deployed containers

Several containers should be deployed and running. The list of containers may vary, but this is the list at the time this document was written:

<pre>
CONTAINER ID   NAMES                        STATUS        PORTS
2e09fa47d0f5   avenirs-apache               Up 17 hours   0.0.0.0:80->80/tcp, [::]:80->80/tcp, 0.0.0.0:443->443/tcp, [::]:443->443/tcp
a300df2b68b0   avenirs-portfolio-security   Up 18 hours   0.0.0.0:10003->12000/tcp, [::]:10003->12000/tcp
c8775b53c419   avenirs-cas                  Up 18 hours   0.0.0.0:8443->8443/tcp, [::]:8443->8443/tcp, 0.0.0.0:8081->8080/tcp, [::]:8081->8080/tcp
79592ffdda03   avenirs-apisix-api           Up 18 hours   0.0.0.0:9080->9080/tcp, [::]:9080->9080/tcp, 0.0.0.0:9091-9092->9091-9092/tcp, [::]:9091-9092->9091-9092/tcp, 0.0.0.0:9180->9180/tcp, [::]:9180->9180/tcp, 0.0.0.0:9443->9443/tcp, [::]:9443->9443/tcp
8db72e197ee3   avenirs-pgsql-primary        Up 18 hours   0.0.0.0:65432->5432/tcp, [::]:65432->5432/tcp
27f5be7db3e4   avenirs-apisix-etcd          Up 18 hours   0.0.0.0:2379->2379/tcp, [::]:2379->2379/tcp, 2380/tcp
059251304e11   avenirs-apisix-dashboard     Up 18 hours   0.0.0.0:9000->9000/tcp, [::]:9000->9000/tcp
                            
</pre>