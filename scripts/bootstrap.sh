#!/usr/bin/env bash
# Bootstrap local tooling checks and Python dependencies.
set -euo pipefail

cd "$(dirname "$0")/.."

echo "==> Checking required tools"
for tool in python3 docker kubectl helm terraform az; do
  if command -v "$tool" >/dev/null 2>&1; then
    echo "  ok: $tool"
  else
    echo "  MISSING: $tool (install it before using the related workflow)"
  fi
done

echo "==> Creating virtualenv and installing dependencies"
python3 -m venv .venv
# shellcheck disable=SC1091
source .venv/bin/activate
pip install --upgrade pip
pip install -r requirements-dev.txt

echo "==> Running tests"
pytest -q

echo "Done. Activate the venv with: source .venv/bin/activate"
