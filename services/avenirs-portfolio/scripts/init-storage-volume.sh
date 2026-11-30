#!/bin/bash
# Script to initialize the Docker volume "file-storage" and seed it with images

VOLUME_NAME="srv-dev_file-storage"
SEED_DIR="$(cd "$(dirname "$0")/../seed-files" && pwd)"
TARGET_DIR="/workspace/app/target/storage"

info "=== Initializing Docker volume: $VOLUME_NAME ==="

# Check if the volume already exists
if docker volume inspect "$VOLUME_NAME" >/dev/null 2>&1; then
  info "Volume '$VOLUME_NAME' already exists."
else
  info "Creating volume '$VOLUME_NAME'..."
  docker volume create "$VOLUME_NAME"
  info "Volume '$VOLUME_NAME' created successfully."
fi

# Seed the volume with initial files
info "Copying seed files into $VOLUME_NAME:$TARGET_DIR..."
# Files are streamed with tar instead of a bind mount of SEED_DIR: the script may run
# in the tools container, where SEED_DIR is not a path of the Docker host.
tar -C "$SEED_DIR" -cf - . | docker run --rm -i \
  -v $VOLUME_NAME:$TARGET_DIR \
  busybox sh -c "mkdir -p $TARGET_DIR && tar -xf - -C $TARGET_DIR"
info "Seed files copied successfully."