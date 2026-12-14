#!/usr/bin/env bash
set -euo pipefail

mkdir -p /data

python manage.py migrate --noinput
python manage.py collectstatic --noinput

exec gunicorn lawRadar.wsgi:application \
  --bind 0.0.0.0:8000 \
  --workers 2 \
  --timeout 120
