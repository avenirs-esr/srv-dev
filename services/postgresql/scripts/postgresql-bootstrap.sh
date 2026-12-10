#! /bin/bash

#--------------------------------------#
# Postgresql bootstrap                 #
#                                      #  
# - Docker .env file to set            #
#   environment from settings.         #
# - network check.                     #
# - volume creation.                   # 
#--------------------------------------#

POSTGRESQL_SCRIPT_DIR=`dirname $0`


# Initialization
. $POSTGRESQL_SCRIPT_DIR/../../../scripts/srv-dev-commons.sh
init_help "`basename $0`"
init_commons $*

info "POSTGRESQL bootstrapping started."
. $POSTGRESQL_SCRIPT_DIR/postgresql-env.sh $POSTGRESQL_SCRIPT_DIR || err "Unable to source $PWD/$POSTGRESQL_SCRIPT_DIR/postgresql-env.sh"

# Network check
check_network

. $POSTGRESQL_SCRIPT_DIR/../../../.secrets.env || err "Unable to load secrets from $POSTGRESQL_SCRIPT_DIR/../../../.secrets.env"

# .env file generation
# postgres-primary-exporter, postgresql-secondary1/2 and adminer are temporarily
# disabled in docker-compose.yml: their container names/volumes are not generated.
echo "AVENIRS_POSTGRESQL_PRIMARY_CONTAINER_NAME=$AVENIRS_POSTGRESQL_PRIMARY_CONTAINER_NAME" > $POSTGRESQL_ENV_FILE

echo "POSTGRESQL_OVERLAY_DIR=$POSTGRESQL_OVERLAY_DIR" >> $POSTGRESQL_ENV_FILE
echo "POSTGRESQL_OVERLAY_BASENAME=$POSTGRESQL_OVERLAY_BASENAME" >> $POSTGRESQL_ENV_FILE

echo "POSTGRES_USER=$POSTGRES_USER" >> $POSTGRESQL_ENV_FILE
echo "SEC_POSTGRES_PASSWORD=$SEC_POSTGRES_PASSWORD" >> $POSTGRESQL_ENV_FILE
echo "POSTGRES_DB=$POSTGRES_DB" >> $POSTGRESQL_ENV_FILE
# Passwords of the micro-services databases, used by init/10-avenirs-databases.sh.
for secret in SEC_AVENIRS_PORTFOLIO_API_DB_PASSWORD SEC_AVENIRS_PORTFOLIO_BACK_OFFICE_DB_PASSWORD \
              SEC_AVENIRS_PORTFOLIO_INTEROPERABILITY_DB_PASSWORD SEC_AVENIRS_PORTFOLIO_STATISTICS_DB_PASSWORD \
              SEC_AVENIRS_PORTFOLIO_SECURITY_DB_PASSWORD SEC_AVENIRS_PORTFOLIO_SECURITY_TEST_DB_PASSWORD; do
  [ -n "${!secret}" ] || err "$secret is missing from .secrets.env (see .secrets.env.example)"
  echo "$secret=${!secret}" >> $POSTGRESQL_ENV_FILE
done
echo "AVENIRS_NETWORK=$AVENIRS_NETWORK" >> $POSTGRESQL_ENV_FILE

GLOBAL_ENV_FILE=$SRV_DEV_SCRIPT_DIR/../../../.env
echo "POSTGRES_USER=$POSTGRES_USER" >> $GLOBAL_ENV_FILE
echo "POSTGRES_PASSWORD=$SEC_POSTGRES_PASSWORD" >> $GLOBAL_ENV_FILE

info "POSTGRESQL bootstrapping completed."