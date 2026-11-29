#!/usr/bin/env bash
# One command from a fresh clone to a running backend with demo data.
#   ./scripts/setup.sh
# Needs Docker running. Safe to run again: it skips what's already done.
# Ports can be moved with APP_PORT, FORWARD_DB_PORT, FORWARD_REDIS_PORT and
# REVERB_FORWARD_PORT (e.g. APP_PORT=8100 ./scripts/setup.sh).
set -euo pipefail

cd "$(dirname "$0")/../backend"
say() { printf '\n\033[1;35m▸ %s\033[0m\n' "$1"; }

docker info >/dev/null 2>&1 || { echo "Docker isn't running. Start Docker Desktop and try again."; exit 1; }

if [ ! -f vendor/autoload.php ]; then
  say "Installing PHP packages (in a throwaway container, no PHP needed on your machine)"
  for i in 1 2 3; do
    docker run --rm -u "$(id -u):$(id -g)" -v "$(pwd):/var/www/html" -w /var/www/html \
      laravelsail/php84-composer:latest composer install --no-interaction --ignore-platform-reqs && break
    echo "Retrying ($i)…"; sleep 5
  done
fi

if [ ! -f .env ]; then
  say "Creating .env"
  cp .env.example .env
fi

# Random values for anything left empty, so no two installs share secrets.
rand() { LC_ALL=C tr -dc 'a-z0-9' </dev/urandom | head -c "$1"; }
fill() { # fill KEY VALUE: set KEY only if it's empty or missing
  if grep -qE "^$1=.+" .env; then return; fi
  if grep -qE "^$1=" .env; then sed -i.bak "s|^$1=.*|$1=$2|" .env && rm -f .env.bak; else echo "$1=$2" >> .env; fi
}
fill REVERB_APP_ID "$((RANDOM * 10 + 100000))"
fill REVERB_APP_KEY "$(rand 20)"
fill REVERB_APP_SECRET "$(rand 32)"
# Port overrides from the command line go into .env: Sail reads its ports
# from there, ahead of the shell.
setenv() { # setenv KEY VALUE: set KEY, replacing any value
  if grep -qE "^$1=" .env; then sed -i.bak "s|^$1=.*|$1=$2|" .env && rm -f .env.bak; else echo "$1=$2" >> .env; fi
}
for var in APP_PORT VITE_PORT FORWARD_DB_PORT FORWARD_REDIS_PORT REVERB_FORWARD_PORT; do
  if [ -n "${!var:-}" ]; then setenv "$var" "${!var}"; fi
done
# Live trainer chat on by default for a local install.
sed -i.bak 's/^BROADCAST_CONNECTION=log$/BROADCAST_CONNECTION=reverb/' .env && rm -f .env.bak

say "Starting the containers (the first time builds the PHP image: a few minutes)"
./vendor/bin/sail up -d

say "Waiting for MySQL"
for _ in $(seq 1 60); do
  ./vendor/bin/sail exec -T mysql mysqladmin ping -h localhost --silent >/dev/null 2>&1 && break
  sleep 2
done

grep -qE '^APP_KEY=.+' .env || ./vendor/bin/sail artisan key:generate --force
./vendor/bin/sail artisan migrate --force

say "Loading the exercise library (from the wger snapshot) and demo accounts"
./vendor/bin/sail artisan db:seed --force
# Reverb reads .env when it starts; restart it now that keys exist.
./vendor/bin/sail restart reverb >/dev/null

port="${APP_PORT:-$(grep -E '^APP_PORT=' .env | cut -d= -f2)}"
port="${port:-80}"
cat <<DONE

$(printf '\033[1;32m')✔ Gym Capo is running$(printf '\033[0m')

  API          http://localhost:${port}/api/health
  API docs     http://localhost:${port}/docs/index.html
  Demo member  +251 911 000 000 · PIN 258036
  Demo trainer +251 911 000 001 · PIN 258036 · code CAPO-GYM2ET

  The app:     cd mobile && flutter run
               (add --dart-define=API_BASE_URL=http://localhost:${port}/api
                if the port isn't 8000; a real phone needs your Mac's IP)

  The AI runs on a scripted stand-in until you add a free Gemini key:
  set GEMINI_API_KEY, COACH_MODEL=gemini and VISION_MODEL=gemini in backend/.env.
DONE
