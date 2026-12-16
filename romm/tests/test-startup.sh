#!/usr/bin/env bash
set -euo pipefail

image="${1:?Pass the locally built RomM add-on image}"
database_image="${2:-mariadb:11.3.2}"
network="romm-test-$$"
database="romm-test-db-$$"
app="romm-test-app-$$"
network_created=false
database_created=false
app_created=false

cleanup() {
    if "$app_created"; then docker rm -f "$app" >/dev/null; fi
    if "$database_created"; then docker rm -f "$database" >/dev/null; fi
    if "$network_created"; then docker network rm "$network" >/dev/null; fi
}
trap cleanup EXIT

docker network create --internal "$network" >/dev/null
network_created=true
docker run -d --name "$database" --network "$network" \
    -e MARIADB_ROOT_PASSWORD=integrationtest -e MARIADB_DATABASE=romm \
    -e MARIADB_USER=romm -e MARIADB_PASSWORD=integrationtest \
    "$database_image" >/dev/null
database_created=true

for attempt in $(seq 1 60); do
    if docker exec "$database" mariadb-admin ping -h localhost -u root \
        -pintegrationtest --silent >/dev/null 2>&1; then
        break
    fi
    if [ "$attempt" -eq 60 ]; then
        docker logs --tail 30 "$database"
        exit 1
    fi
    sleep 2
done

docker run -d --name "$app" --network "$network" -e TEST_DB_HOST="$database" \
    --entrypoint /bin/bash "$image" -c '
        mkdir -p /data /media/romm/library/roms/test /media/romm/resources
        printf "test-rom-content" > /media/romm/library/roms/test/fixture.nes
        printf "test-resource-content" > /media/romm/resources/fixture.txt
        sed -i "/server_name localhost;/a\\    location = /romm-test-download { rewrite ^ /library/roms/test/fixture.nes last; }" /etc/nginx/templates/default.conf.template
        printf "{\"db_host\":\"%s\",\"db_user\":\"romm\",\"db_passwd\":\"integrationtest\",\"auth_secret_key\":\"integrationtestsecretkey12345678\"}" "$TEST_DB_HOST" > /data/options.json
        exec /docker-entrypoint.sh /init
    ' >/dev/null
app_created=true

for attempt in $(seq 1 90); do
    if docker exec "$app" curl -fsS -o /dev/null http://127.0.0.1:8080/ 2>/dev/null; then
        break
    fi
    if [ "$attempt" -eq 90 ] || [ "$(docker inspect -f '{{.State.Running}}' "$app")" != true ]; then
        docker logs --tail 80 "$app" 2>&1
        exit 1
    fi
    sleep 2
done

sleep 10
docker exec "$app" curl -fsS -o /dev/null http://127.0.0.1:8080/
if [ "$(docker exec "$app" curl -fsS http://127.0.0.1:8080/romm-test-download)" != "test-rom-content" ]; then
    echo "Internal ROM download returned unexpected content" >&2
    exit 1
fi
if [ "$(docker exec "$app" curl -fsS -H 'Range: bytes=0-3' http://127.0.0.1:8080/romm-test-download)" != "test" ]; then
    echo "Internal ROM range download returned unexpected content" >&2
    exit 1
fi
if [ "$(docker exec "$app" curl -fsS http://127.0.0.1:8080/assets/romm/resources/fixture.txt)" != "test-resource-content" ]; then
    echo "Resource request returned unexpected content" >&2
    exit 1
fi
logs=$(docker logs "$app" 2>&1)
if [ "$(grep -c 'Starting RomM\.\.\.' <<< "$logs")" -ne 1 ]; then
    echo "Expected exactly one add-on initialization" >&2
    exit 1
fi
grep -q 'Database migrations succeeded' <<< "$logs"
echo "RomM started and initialized exactly once"
