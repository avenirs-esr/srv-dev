#!/bin/bash
# Resets the content of the Docker volume "file-storage": deletes every stored file,
# then copies back the sample files of the seeders shipped in the api image.

VOLUME_NAME="srv-dev_file-storage"
TARGET_DIR="/workspace/app/target/storage"
API_CONTAINER="${AVENIRS_PORTFOLIO_API_CONTAINER_NAME:-avenirs-portfolio-api}"

echo "=== Resetting Docker volume: $VOLUME_NAME ==="

if ! docker volume inspect "$VOLUME_NAME" >/dev/null 2>&1; then
  echo "Volume '$VOLUME_NAME' does not exist. Please run the deployment first."
  exit 1
fi

# Image of the running api, or the default one of docker-compose.yml.
API_IMAGE=$(docker inspect -f '{{.Config.Image}}' "$API_CONTAINER" 2>/dev/null)
[ -n "$API_IMAGE" ] || API_IMAGE="ghcr.io/avenirs-esr/avenirs-portfolio-api:${AVENIRS_PORTFOLIO_API_IMAGE_TAG:-develop}"

# The volume is mounted on /reset, so that the image's own $TARGET_DIR stays readable.
docker run --rm --entrypoint sh -v "$VOLUME_NAME":/reset "$API_IMAGE" \
  -c "rm -rf /reset/* && cp -a $TARGET_DIR/. /reset/" || exit 1
echo "Content of volume '$VOLUME_NAME' deleted, sample files copied back from $API_IMAGE."
