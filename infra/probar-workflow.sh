#!/bin/bash
# Prueba a mano un workflow sin chocar con la base de datos de n8n.
#
# Uso (en la VM):  sudo bash infra/probar-workflow.sh <id-del-workflow>
#
# n8n guarda todo en SQLite: si se ejecuta un workflow con "docker exec ... n8n execute" mientras
# n8n está encendido, hay dos procesos escribiendo en la misma base y falla con
# "SQLITE_BUSY: database is locked". Este script detiene n8n, ejecuta el workflow en un
# contenedor aparte (un solo proceso sobre la base) y vuelve a levantar n8n pase lo que pase.
# No corre de 9:00 a 12:00 (hora de ZONA_HORARIA), para no cortar los workflows programados.
set -euo pipefail

id="${1:-}"
if [ -z "$id" ]; then
  echo "Uso: sudo bash infra/probar-workflow.sh <id-del-workflow>" >&2
  exit 2
fi

cd "$(dirname "${BASH_SOURCE[0]}")/.."

zona=$(sed -n 's/^ZONA_HORARIA=//p' .env 2>/dev/null | tr -d '"\r' | tail -1)
hora=$(TZ="${zona:-UTC}" date +%H%M)
if (( 10#$hora >= 900 && 10#$hora < 1200 )); then
  echo "De 9:00 a 12:00 corren los workflows programados: prueba fuera de ese horario." >&2
  exit 1
fi

# Mismo candado que la sincronización con GitHub: nunca dos procesos sobre la base
exec 9>/var/lock/actualizar-n8n.lock
flock -w 900 9

trap 'docker compose up -d > /dev/null' EXIT
docker compose stop n8n
docker compose run --rm --no-deps -T n8n execute --id="$id"
