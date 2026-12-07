#!/usr/bin/env bash
set -euo pipefail
umask 077

stage_dir=$1
deploy_dir=$2
export IMAGE_TAG=$3

compose=(docker compose --project-name leets-blog
  --env-file "$stage_dir/.env" --file "$stage_dir/docker-compose.yml")

echo "Deploying image tag $IMAGE_TAG"
"${compose[@]}" pull
"${compose[@]}" up --detach --no-build

health=$(curl --fail --silent --show-error --retry 20 --retry-all-errors \
  --retry-delay 3 --max-time 5 http://127.0.0.1:8080/health)
if [[ "$health" != ok ]]; then
  echo 'Unexpected response from /health' >&2
  exit 1
fi

mkdir -p "$deploy_dir"
install -m 600 "$stage_dir/.env" "$deploy_dir/.env"
install -m 600 "$stage_dir/docker-compose.yml" "$deploy_dir/docker-compose.yml"
printf '%s\n' "$IMAGE_TAG" > "$deploy_dir/image-tag"

"${compose[@]}" images app
echo "Deployment healthy (/health: $health)"
