#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"
chmod +x start.sh
echo "Building local Docker image xenntzy/website-runtime:latest ..."
docker build -t xenntzy/website-runtime:latest .
echo "Selesai! Pilih image '~xenntzy/website-runtime:latest' jika pakai build lokal, atau push ke GitHub untuk auto-pull GHCR."
