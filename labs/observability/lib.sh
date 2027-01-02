# shellcheck shell=bash
# ฟังก์ชันถามข้อมูล ใช้ใน terminal ได้ด้วย:  . ./lib.sh
q() { # ผล PromQL ทุกเส้น
  curl -s localhost:9090/api/v1/query --data-urlencode "query=$1" |
    jq -r 'if .status == "error" then .error else .data.result[] | [(.metric | del(.__name__) | to_entries | map("\(.key)=\(.value)") | join(" ")), .value[1]] | @tsv end'
}
value() { # ผล PromQL ค่าเดียว
  curl -s localhost:9090/api/v1/query --data-urlencode "query=$1" | jq -r '.data.result[0].value[1] // empty'
}
logs() { # log ล่าสุดก่อน: logs '<LogQL>' [จำนวน]
  curl -sG localhost:3100/loki/api/v1/query_range --data-urlencode "query=$1" --data-urlencode "limit=${2:-10}" |
    jq -r '[.data.result[].values[]] | sort_by(.[0]) | reverse | .[][1]'
}
logq() { # LogQL ที่ได้ตัวเลข
  curl -sG localhost:3100/loki/api/v1/query --data-urlencode "query=$1" |
    jq -r '.data.result[] | [(.metric | to_entries | map("\(.key)=\(.value)") | join(" ")), .value[1]] | @tsv'
}
traces() { # หา trace: traces '<TraceQL>' [จำนวน]
  curl -sG localhost:3200/api/search --data-urlencode "q=$1" --data-urlencode "limit=${2:-5}" |
    jq -r '.traces[]? | [.traceID, "\(.durationMs // 0)ms", .rootServiceName, .rootTraceName] | @tsv'
}
trace() { # วาด trace หนึ่งอัน: trace <id>
  curl -s "localhost:3200/api/v2/traces/$1" | python3 "$(dirname "${BASH_SOURCE[0]}")/trace.py"
}
alerts() { # alert ที่ Prometheus ถืออยู่
  curl -s localhost:9090/api/v1/alerts |
    jq -r '.data.alerts[] | select(.labels.alertname != "Watchdog") | [.state, .labels.alertname, .annotations.summary] | @tsv'
}
pager() { curl -s localhost:8090/; }
wait_for() { # wait_for <ชื่อ> <วินาที> <คำสั่ง>
  local start=$SECONDS
  until eval "$3" > /dev/null 2>&1; do
    ((SECONDS - start < $2)) || { echo "✗ $1: ไม่สำเร็จใน $2 วินาที" >&2; return 1; }
    sleep 1
  done
  echo "✓ $1 ($((SECONDS - start)) วินาที)"
}
