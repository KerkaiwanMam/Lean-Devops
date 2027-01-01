#!/usr/bin/env bash
# ตรวจว่าโจทย์ทุกข้อพังตามที่ตั้งใจ และเฉลยทุกข้อใช้ได้จริง
# ใช้: ./check.sh   (ใช้เวลาประมาณ 1 นาที)
set -euo pipefail
cd "$(dirname "$0")"

fail() { echo "FAIL: $*" >&2; exit 1; }
cleanup() {
  docker rm --force drill-bad drill-good > /dev/null 2>&1 || true
  docker compose --project-name drill-bad -f 5-cannot-connect/compose.yaml down --volumes > /dev/null 2>&1 || true
  docker compose --project-name drill-good -f 5-cannot-connect/solution/compose.yaml down --volumes > /dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup

start() { # start <bad|good> <folder> [ตัวเลือกของ docker run]
  local name="drill-$1" dir="$2"; shift 2
  docker rm --force "$name" > /dev/null 2>&1 || true
  docker build --quiet --tag "$name" "$dir" > /dev/null
  docker run --detach --name "$name" "$@" "$name" > /dev/null 2>&1 || true
  sleep 2
}
state() { docker inspect --format '{{.State.Status}}' "$1"; }
has() { grep --quiet -- "$1" <<< "$2"; } # has <คำ> <ข้อความ>
code() { docker inspect --format '{{.State.ExitCode}}' "$1"; }

start bad 1-not-found
[[ "$(state drill-bad)" != running ]] || fail "ข้อ 1 ควรเปิดไม่ติด"
start good 1-not-found/solution
[[ "$(state drill-good)" == running ]] || fail "เฉลยข้อ 1"
echo "ok 1"

start bad 2-unreachable -p 127.0.0.1:18001:8000
if curl --silent --max-time 3 http://127.0.0.1:18001/ > /dev/null; then fail "ข้อ 2 ควรเข้าไม่ได้"; fi
start good 2-unreachable/solution -p 127.0.0.1:18002:8000
curl --fail --silent --retry 5 --retry-all-errors --retry-delay 1 http://127.0.0.1:18002/ > /dev/null || fail "เฉลยข้อ 2"
echo "ok 2"

start bad 3-slow-stop
start good 3-slow-stop/solution
docker stop drill-bad > /dev/null
docker stop drill-good > /dev/null
[[ "$(code drill-bad)" == 137 ]] || fail "ข้อ 3 ควรถูกบังคับปิด"
[[ "$(code drill-good)" == 0 ]] || fail "เฉลยข้อ 3"
echo "ok 3"

start bad 4-permission
[[ "$(state drill-bad)" == exited ]] || fail "ข้อ 4 ควรปิดตัวเอง"
has "Permission denied" "$(docker logs drill-bad 2>&1)" || fail "ข้อ 4 ควรขึ้น Permission denied"
start good 4-permission/solution
[[ "$(state drill-good)" == running ]] || fail "เฉลยข้อ 4"
echo "ok 4"

docker compose --project-name drill-bad -f 5-cannot-connect/compose.yaml up --detach > /dev/null 2>&1
docker compose --project-name drill-good -f 5-cannot-connect/solution/compose.yaml up --detach --wait > /dev/null 2>&1
sleep 2
has refused "$(docker compose --project-name drill-bad -f 5-cannot-connect/compose.yaml logs client)" || fail "ข้อ 5 ควรต่อไม่ได้"
has PONG "$(docker compose --project-name drill-good -f 5-cannot-connect/solution/compose.yaml logs client)" || fail "เฉลยข้อ 5"
echo "ok 5"

docker build --quiet --build-arg API_TOKEN=s3cr3t-demo --tag drill-bad 6-leaked-secret > /dev/null
has s3cr3t-demo "$(docker history --no-trunc drill-bad)" || fail "ข้อ 6 ควรเห็นความลับ"
printf 's3cr3t-demo' > "${TMPDIR:-/tmp}/drill-token"
docker build --quiet --secret id=api_token,src="${TMPDIR:-/tmp}/drill-token" --tag drill-good 6-leaked-secret/solution > /dev/null
rm "${TMPDIR:-/tmp}/drill-token"
if has s3cr3t-demo "$(docker history --no-trunc drill-good)"; then fail "เฉลยข้อ 6"; fi
echo "ok 6"
