#!/usr/bin/env bash
# Saves the whole database to backup/comp_reserving.dump
set -euo pipefail
cd "$(dirname "$0")/.."

# Write to a temporary name first, so a failed backup never replaces a good one
docker compose exec -T db pg_dump -U student -d comp_reserving -Fc > backup/new.dump
mv backup/new.dump backup/comp_reserving.dump
echo "Saved backup/comp_reserving.dump"
