#!/usr/bin/env bash
# ทายผล IAM policy แล้วให้ AWS ตัดสิน (IAM policy simulator ไม่มีค่าใช้จ่าย ไม่สร้างอะไร)
# ใช้: ./quiz.sh          ทายเอง
#      ./quiz.sh --check  เทียบเฉลยในไฟล์กับคำตัดสินของ AWS
cd "$(dirname "$0")" || exit 1
# shellcheck source-path=SCRIPTDIR source=../lib.sh
source ../lib.sh

score=0 total=0 last=""
while IFS='|' read -r -u 3 name action resource region expected; do
  [[ "$name" != \#* ]] || continue
  context=()
  [[ "$region" == - ]] || context=(--context-entries "ContextKeyName=aws:RequestedRegion,ContextKeyValues=$region,ContextKeyType=string")
  decision="$(aws iam simulate-custom-policy --policy-input-list "file://cases/$name.json" \
    --action-names "$action" --resource-arns "$resource" "${context[@]}" \
    --query 'EvaluationResults[0].EvalDecision' --output text)"
  actual=denied
  [[ "$decision" != allowed ]] || actual=allowed # นอกนั้นคือ implicitDeny หรือ explicitDeny

  if [[ "${1:-}" == --check ]]; then
    guess="$expected"
  else
    [[ "$name" == "$last" ]] || { echo; echo "── $name"; cat "cases/$name.json"; last="$name"; }
    read -r -p "$action บน $resource ${region/#-/} → allowed หรือ denied? " guess
  fi
  total=$(( total + 1 ))
  if [[ "$guess" == "$actual" ]]; then
    score=$(( score + 1 )); echo "  ถูก ($decision)"
  else
    echo "  ผิด: $action บน $resource ได้ $decision"
  fi
done 3< cases.txt
echo "ได้ $score จาก $total"
(( score == total )) || [[ "${1:-}" != --check ]]
