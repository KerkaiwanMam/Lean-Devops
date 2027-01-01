#!/usr/bin/env bash
# ทำแบบที่ pipeline ทำ: build, push แล้วสั่ง deploy ผ่าน SSH
# ใช้: ./release.sh <tag>   หรือ ./release.sh <tag> --broken เพื่อสร้างเวอร์ชันเสีย
set -euo pipefail
cd "$(dirname "$0")"

tag="${1:?ใช้: $0 <tag> [--broken]}"
image="localhost:5000/demo:$tag"
docker build --quiet --build-arg "APP_VERSION=$tag" --tag "$image" ../../demo > /dev/null
if [[ "${2:-}" == --broken ]]; then
  printf 'FROM %s\nCMD ["python", "-c", "raise SystemExit(\\"อ่าน config ไม่ได้\\")"]\n' "$image" \
    | docker build --quiet --tag "$image" - > /dev/null
fi
docker push --quiet "$image"
ssh -i keys/deploy_key -o UserKnownHostsFile=keys/known_hosts -o IdentitiesOnly=yes \
  -p 2222 deploy@127.0.0.1 "deploy $tag"
