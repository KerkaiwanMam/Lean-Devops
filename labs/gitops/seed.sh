#!/usr/bin/env bash
# สร้าง repo config ครั้งแรก จาก manifest ของบท 8 แล้ว clone มาไว้ที่ work/config
set -euo pipefail
cd "$(dirname "$0")"
source env.sh
auth="http://$GIT_USER:$GIT_PASSWORD@localhost:3000"

if ! curl --silent --fail --user "$GIT_USER:$GIT_PASSWORD" "$GITEA/api/v1/repos/dev/config" > /dev/null; then
  curl --silent --show-error --fail-with-body --user "$GIT_USER:$GIT_PASSWORD" --header 'Content-Type: application/json' \
    --data '{"name":"config","default_branch":"main"}' "$GITEA/api/v1/user/repos" > /dev/null
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  mkdir "$tmp/shop"
  cp -R ../k8s/kustomize/. "$tmp/shop/"
  cp -R config/. "$tmp/"
  git -C "$tmp" init --quiet --initial-branch main
  git -C "$tmp" add .
  git -C "$tmp" -c user.name=dev -c user.email=dev@example.com commit --quiet --message "เริ่มต้น: shop เวอร์ชัน 1 บน prod, 2 บน dev"
  git -C "$tmp" push --quiet "$auth/dev/config.git" main
fi
if [[ ! -d work/config ]]; then
  git clone --quiet "$auth/dev/config.git" work/config
  git -C work/config config user.name dev
  git -C work/config config user.email dev@example.com
fi
echo "repo: $GITEA/dev/config   สำเนาของคุณ: labs/gitops/work/config"
