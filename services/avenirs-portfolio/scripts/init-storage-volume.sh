#!/bin/bash
# Creates the Docker volume "file-storage" of avenirs-portfolio-api if it does not exist.
# Its initial content (sample files of the seeders) comes from the api image: Docker
# copies /workspace/app/target/storage of the image into the volume while it is empty.

VOLUME_NAME="srv-dev_file-storage"

info "=== Initializing Docker volume: $VOLUME_NAME ==="

if docker volume inspect "$VOLUME_NAME" >/dev/null 2>&1; then
  info "Volume '$VOLUME_NAME' already exists."
else
  info "Creating volume '$VOLUME_NAME'..."
  docker volume create "$VOLUME_NAME"
  info "Volume '$VOLUME_NAME' created successfully."
fi
