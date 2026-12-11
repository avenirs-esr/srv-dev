#! /bin/bash

#--------------------------------------#
# Settings for the srv-dev scripts     #
#--------------------------------------#
SRV_DEV_SCRIPT_DIR=$1
SERVICES_ROOT="$SRV_DEV_SCRIPT_DIR/../services"



# Docker env file
SRV_DEV_ENV_FILE=$SRV_DEV_SCRIPT_DIR/../.env

# ---- Docker environment variables that can be overridden
# global
AVENIRS_NETWORK=avenirs-network
AVENIRS_CONTAINER_PREFIX=avenirs-
AVENIRS_CAS_CONTAINER_NAME="${AVENIRS_CONTAINER_PREFIX}cas"
AVENIRS_WS_CONTAINER_PORT=8033
AVENIRS_PORTFOLIO_CONTAINER_PREFIX="avenirs-portfolio-"
AVENIRS_POSTGRESQL_PRIMARY_CONTAINER_NAME="${AVENIRS_CONTAINER_PREFIX}pgsql-primary"
AVENIRS_PORTFOLIO_API_CONTAINER_NAME="${AVENIRS_PORTFOLIO_CONTAINER_PREFIX}api"
AVENIRS_PORTFOLIO_API_CONTAINER_PORT=10001
AVENIRS_PORTFOLIO_SECURITY_CONTAINER_NAME="${AVENIRS_PORTFOLIO_CONTAINER_PREFIX}security"
AVENIRS_PORTFOLIO_SECURITY_CONTAINER_PORT=10003
AVENIRS_COFOLIO_CLIENT_CONTAINER_NAME="${AVENIRS_CONTAINER_PREFIX}cofolio-client"
AVENIRS_COFOLIO_CLIENT_CONTAINER_PORT=10005
AVENIRS_COFOLIO_BACKOFFICE_CLIENT_CONTAINER_NAME="${AVENIRS_CONTAINER_PREFIX}cofolio-backoffice-client"
AVENIRS_COFOLIO_BACKOFFICE_CLIENT_CONTAINER_PORT=10011
AVENIRS_OPENSEARCH_CONTAINER_NAME="${AVENIRS_CONTAINER_PREFIX}opensearch"
AVENIRS_OPENSEARCH_CONTAINER_PORT=9200
AVENIRS_OPENSEARCH_DASHBOARDS_CONTAINER_NAME="${AVENIRS_CONTAINER_PREFIX}opensearch-dashboards"
AVENIRS_OPENSEARCH_DASHBOARDS_CONTAINER_PORT=5601
AVENIRS_PORTFOLIO_BACK_OFFICE_CONTAINER_NAME="${AVENIRS_PORTFOLIO_CONTAINER_PREFIX}back-office"
AVENIRS_PORTFOLIO_BACK_OFFICE_CONTAINER_PORT=10008

# ---- File storage
# Backend used by avenirs-portfolio-api to store uploaded files:
#   minio -> the avenirs-minio container, started by this stack (default)
#   s3    -> an online S3-compatible service, credentials read from .secrets.env
#   local -> the filesystem of the api container, no object storage at all
AVENIRS_PORTFOLIO_STORAGE_BACKEND="${AVENIRS_PORTFOLIO_STORAGE_BACKEND:-minio}"
AVENIRS_MINIO_CONTAINER_NAME="${AVENIRS_CONTAINER_PREFIX}minio"
# Local MinIO: same values as services/minio/docker-compose.yml (used by the portfolio bootstrap).
AVENIRS_MINIO_ROOT_USER=avenirs
AVENIRS_MINIO_ROOT_PASSWORD=avenirs-minio-password
AVENIRS_MINIO_BUCKET=avenirs-portfolio
AVENIRS_MINIO_REGION=eu-west-3

# ---------------------------------------------------------
# ---- Docker Image Versions (Defaults)
# ---------------------------------------------------------

# Infrastructure & Web
export ALPINE_VERSION_DEFAULT="3.18"
export DEBIAN_VERSION_DEFAULT="bullseye-slim"
export NGINX_VERSION_DEFAULT="alpine"

# Databases & Stores
export REDIS_VERSION_DEFAULT="7.0-alpine"
# Postgres, Valkey, MinIO and OpenSearch: versions in their docker-compose.yml.

# Identity & Security
export CAS_BASE_IMAGE_DEFAULT="eclipse-temurin:11-jdk-alpine"

# Gateway: APISIX version in services/apisix/docker-compose.yml.

# Monitoring

# Java / Temurin
export JAVA_ALPINE_VERSION_DEFAULT="21-jdk-alpine"
export JAVA_VERSION_DEFAULT="21-jdk"

# Node.js Variations
export NODE_ALPINE_VERSION_DEFAULT="26-alpine"
export NODE_BUILDER_VERSION_DEFAULT="16-alpine"
export NODE_VERSION_DEFAULT="18"
export PNPM_VERSION_DEFAULT="10.34.2"
export GOLANG_VERSION_DEFAULT="1.19"