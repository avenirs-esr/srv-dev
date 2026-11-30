#! /bin/bash

#--------------------------------------#
# Settings for the CAS scripts         #
#--------------------------------------#
CAS_SCRIPT_DIR=$1

. $CAS_SCRIPT_DIR/../../../scripts/srv-dev-env.sh

CAS_OVERLAY_DIR=$CAS_SCRIPT_DIR/../avenirs-cas-overlay
CAS_REPOSITORY_DIR=$CAS_SCRIPT_DIR/../cas-overlay-template

# CAS_REMOTE_BRANCH=master
# CAS_LOCAL_BRANCH=local
# CAS_MAIN_BRANCH="master"

CAS_REMOTE_BRANCH=remotes/origin/8.0
CAS_LOCAL_BRANCH=8.0
CAS_MAIN_BRANCH="master"

# Docker env file
CAS_ENV_FILE=$CAS_REPOSITORY_DIR/.env

# Container name
[ -z  "$AVENIRS_CAS_CONTAINER_NAME" ] && AVENIRS_CAS_CONTAINER_NAME="${AVENIRS_CONTAINER_PREFIX}cas"

# Server name (CAS settings)
# AVENIRS_CAS_ENV_LABEL is the same environment discriminator, kept short for use
# as a volume-name/certificate-DN suffix (see cas-saml-init.sh): it guarantees DEV,
# QUALIF and RECETTE never share the same SAML SP keystore/private key, even if they
# were ever run on a shared Docker host instead of their own dedicated host.
# HOST_FQDN: FQDN of the host machine, set by scripts/srv-dev.mjs when the scripts
# run in the tools container (whose own hostname is meaningless here).
fqdn=${HOST_FQDN:-$(hostname -f)}
if [[ "$fqdn" =~ \.recia\.net$ ]]; then
    case "$fqdn" in
        *srv-dev*)
            AVENIRS_CAS_SERVER_NAME="https://dev.avenirs-esr.fr"
            AVENIRS_CAS_ENV_LABEL="dev"
            ;;
        *srv-qualif*)
            AVENIRS_CAS_SERVER_NAME="https://qualif.avenirs-esr.fr"
            AVENIRS_CAS_ENV_LABEL="qualif"
            ;;
        *srv-recette*)
            AVENIRS_CAS_SERVER_NAME="https://recette.avenirs-esr.fr"
            AVENIRS_CAS_ENV_LABEL="recette"
            ;;
        *srv-preprod*)
            AVENIRS_CAS_SERVER_NAME="https://preprod.avenirs-esr.fr"
            AVENIRS_CAS_ENV_LABEL="preprod"
            ;;
        *)
            AVENIRS_CAS_SERVER_NAME="https://$fqdn"
            AVENIRS_CAS_ENV_LABEL="$fqdn"
            ;;
    esac
else
    AVENIRS_CAS_SERVER_NAME="https://localhost"
    AVENIRS_CAS_ENV_LABEL="local"
fi

[ -z "$AVENIRS_CAS_SAML_VOLUME_NAME" ] && AVENIRS_CAS_SAML_VOLUME_NAME="cas_saml_${AVENIRS_CAS_ENV_LABEL}"

# FER federation (qualif/preprod -> qualif federation; use .../renater, .../test... via .secrets.env if needed).
# SP, WAYF, MDQ and bootstrap IdP must all belong to the same federation.
# Override any of these in .secrets.env (sourced before this file).
[ -z "$AVENIRS_CAS_FER_WAYF_URL" ] && AVENIRS_CAS_FER_WAYF_URL="https://discovery.renater.fr/qualif"
[ -z "$AVENIRS_CAS_FER_MDQ_URL" ] && AVENIRS_CAS_FER_MDQ_URL="https://mdq.federation.renater.fr/qualif"
[ -z "$AVENIRS_CAS_FER_BOOTSTRAP_IDP_ENTITY_ID" ] && AVENIRS_CAS_FER_BOOTSTRAP_IDP_ENTITY_ID="https://idp-connect.renater.fr/idp/shibboleth"
AVENIRS_CAS_FER_BOOTSTRAP_IDP_ENTITY_ID_ENCODED="${AVENIRS_CAS_FER_BOOTSTRAP_IDP_ENTITY_ID//:/%3A}"
AVENIRS_CAS_FER_BOOTSTRAP_IDP_ENTITY_ID_ENCODED="${AVENIRS_CAS_FER_BOOTSTRAP_IDP_ENTITY_ID_ENCODED//\//%2F}"

CAS_SETTINGS_TEMPLATE_FILE=$CAS_OVERLAY_DIR/etc/cas/config/cas.properties.template
CAS_APIM_SERVICE_TEMPLATE_FILE=$CAS_OVERLAY_DIR/etc/cas/services/apim-4000.json.template



# This is to be sure that this script can be sourced.
return 0
