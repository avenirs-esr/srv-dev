#!/bin/bash
# Bases des micro-services du portfolio : un rôle et une base par service.
#
# L'image postgres lance ce script au premier démarrage (dossier de données vide), depuis
# /docker-entrypoint-initdb.d. On le relance sur une stack démarrée (voir le README de srv-dev :
# docker compose exec postgresql-primary /docker-entrypoint-initdb.d/10-avenirs-databases.sh ...) :
#   10-avenirs-databases.sh                   crée les rôles et bases absents, pour tous les services
#   10-avenirs-databases.sh create <service>  idem pour un service
#   10-avenirs-databases.sh drop <service>    supprime la base et les rôles d'un service
#
# Les mots de passe sont lus dans l'environnement du conteneur (AVENIRS_*_DB_PASSWORD, voir
# services/postgresql/docker-compose.yml, alimentés par .secrets.env). Le mot de passe d'un
# rôle qui existe déjà n'est pas modifié ; ses droits sont ramenés à ceux d'un simple
# propriétaire de base (ni SUPERUSER, ni CREATEROLE), y compris sur un serveur existant.

# service       base                          rôle de connexion            rôle groupe                       schéma  variable du mot de passe
AVENIRS_DATABASES="
api              avenirs_api                  avenirs_api_admin              avenirs_api_admin_role              dev   AVENIRS_API_DB_PASSWORD
back-office      avenirs_back_office          avenirs_back_office_admin      avenirs_back_office_admin_role      dev   AVENIRS_BACK_OFFICE_DB_PASSWORD
platform         avenirs_platform             avenirs_platform_admin         avenirs_platform_admin_role         dev   AVENIRS_PLATFORM_DB_PASSWORD
interoperability avenirs_interoperability     avenirs_interoperability_admin avenirs_interoperability_admin_role dev   AVENIRS_INTEROPERABILITY_DB_PASSWORD
statistics       avenirs_statistics           avenirs_statistics_admin       avenirs_statistics_admin_role       dev   AVENIRS_STATISTICS_DB_PASSWORD
security         avenirs_access_control       avenirs_security_admin         avenirs_security_admin_role         dev   AVENIRS_SECURITY_DB_PASSWORD
"

avenirs_psql() {
  PGOPTIONS="-c client_min_messages=warning" psql -v ON_ERROR_STOP=1 -q --username "$POSTGRES_USER" --dbname postgres "$@"
}

avenirs_create() { # service base rôle groupe schéma variable
  local service=$1 db=$2 owner=$3 group=$4 schema=$5 password_var=$6
  if [ -z "${!password_var:-}" ]; then
    echo "avenirs-databases: $password_var n'est pas défini, base $db non créée" >&2
    return 1
  fi
  echo "avenirs-databases: $service ($db)"
  # Le mot de passe est lu par psql (\getenv), il n'apparaît pas dans les arguments.
  avenirs_psql -v db="$db" -v owner="$owner" -v grp="$group" -v schema="$schema" -v pwvar="$password_var" <<'SQL'
\getenv pw :pwvar
SELECT format('CREATE ROLE %I NOLOGIN', :'grp')
  WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'grp') \gexec
SELECT format('CREATE ROLE %I PASSWORD %L INHERIT LOGIN', :'owner', :'pw')
  WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'owner') \gexec
\unset pw
-- No superuser right, even through SET ROLE: each service only owns its database. Applied
-- to existing roles too (created SUPERUSER / CREATEROLE by the former scripts).
SELECT format('ALTER ROLE %I NOSUPERUSER NOCREATEDB NOCREATEROLE NOLOGIN', :'grp') \gexec
SELECT format('ALTER ROLE %I NOSUPERUSER NOCREATEDB NOCREATEROLE', :'owner') \gexec
SELECT format('GRANT %I TO %I', :'grp', :'owner')
  WHERE NOT pg_has_role(:'owner', :'grp', 'MEMBER') \gexec
SELECT format('CREATE DATABASE %I OWNER %I', :'db', :'owner')
  WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'db') \gexec
SELECT format('GRANT ALL PRIVILEGES ON DATABASE %I TO %I', :'db', :'grp') \gexec
SELECT format('ALTER ROLE %I SET search_path TO %I, public', :'owner', :'schema') \gexec
\connect :"db"
SELECT format('CREATE SCHEMA IF NOT EXISTS %I AUTHORIZATION %I', :'schema', :'owner') \gexec
CREATE EXTENSION IF NOT EXISTS citext;
CREATE EXTENSION IF NOT EXISTS pgcrypto;
SQL
}

avenirs_drop() { # service base rôle groupe
  local service=$1 db=$2 owner=$3 group=$4
  echo "avenirs-databases: suppression de $service ($db)"
  avenirs_psql -v db="$db" -v owner="$owner" -v grp="$group" <<'SQL'
SELECT format('DROP DATABASE IF EXISTS %I WITH (FORCE)', :'db') \gexec
SELECT format('DROP ROLE IF EXISTS %I', :'owner') \gexec
SELECT format('DROP ROLE IF EXISTS %I', :'grp') \gexec
SQL
}

avenirs_databases() {
  local action=create target=""
  case "${1:-}" in
    create|drop) action=$1; target=${2:?"service attendu : $(echo "$AVENIRS_DATABASES" | awk 'NF{printf "%s ", $1}')"} ;;
  esac
  local found=0 service db owner group schema password_var
  while read -r service db owner group schema password_var; do
    [ -n "$service" ] || continue
    [ -z "$target" ] || [ "$service" = "$target" ] || continue
    found=1
    if [ "$action" = drop ]; then
      avenirs_drop "$service" "$db" "$owner" "$group" || return 1
    else
      avenirs_create "$service" "$db" "$owner" "$group" "$schema" "$password_var" || return 1
    fi
  done <<< "$AVENIRS_DATABASES"
  if [ "$found" = 0 ]; then
    echo "avenirs-databases: service inconnu « $target »" >&2
    return 1
  fi
}

# Exécuté (fichier exécutable) ou sourcé par l'entrypoint de postgres : dans ce cas les
# arguments sont ceux de l'entrypoint, et le sous-shell protège l'entrypoint de set -e.
( set -eo pipefail; avenirs_databases "$@" ) || exit 1
