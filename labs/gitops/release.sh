#!/usr/bin/env bash
# ทำหน้าที่แทน CI ของแอป: แก้เลขเวอร์ชันใน repo config ไม่แตะ cluster เลย
# ใช้: ./release.sh dev 3      push เข้า main ตรง ๆ
#      ./release.sh prod 3     เปิด PR รอคนอนุมัติ
#      ./release.sh merge 1    merge PR หมายเลข 1
set -euo pipefail
cd "$(dirname "$0")"
source env.sh
api() {
  curl --silent --show-error --fail-with-body --user "$GIT_USER:$GIT_PASSWORD" \
    --header 'Content-Type: application/json' --data "$2" "$GITEA/api/v1/repos/dev/config/$1"
}
if [[ $# != 2 || ! "$1" =~ ^(dev|prod|merge)$ ]]; then
  sed -n '3,5p' "$0"
  exit 2
fi

if [[ "$1" == merge ]]; then
  api "pulls/$2/merge" '{"Do":"squash","delete_branch_after_merge":true}'
  echo "merge PR #$2 แล้ว"
  exit
fi

env=$1 version=$2 branch=main
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git clone --quiet --depth 1 "http://$GIT_USER:$GIT_PASSWORD@localhost:3000/dev/config.git" "$tmp"
cd "$tmp"
git config user.name ci-bot
git config user.email ci-bot@example.com
if [[ "$env" == prod ]]; then
  branch="release/prod-$version"
  git switch --quiet --create "$branch"
fi
# โปรเจกต์จริงใช้: kustomize edit set image demo=demo:$version
sed -i.bak "s/newTag: .*/newTag: \"$version\" }/" "shop/$env/kustomization.yaml"
rm "shop/$env/kustomization.yaml.bak"
git diff --quiet && { echo "$env เป็นเวอร์ชัน $version อยู่แล้ว"; exit; }
kubectl kustomize "shop/$env" > /dev/null # render ไม่ผ่านต้องไม่ push
git commit --quiet --all --message "$env: demo $version"
git push --quiet origin "$branch" 2>&1 | sed '/^remote:/d'
git --no-pager log --oneline --max-count 1
if [[ "$env" == prod ]]; then
  api pulls "{\"title\":\"$env: demo $version\",\"head\":\"$branch\",\"base\":\"main\"}" \
    | sed -E 's/.*"number":([0-9]+).*/เปิด PR #\1: http:\/\/localhost:3000\/dev\/config\/pulls\/\1/'
  echo
fi
