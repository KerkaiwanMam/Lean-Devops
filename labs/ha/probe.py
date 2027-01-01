#!/usr/bin/env python3
"""ยิง request ในอัตราคงที่ แล้วนับว่าเสียกี่ครั้ง ใช้แค่ Python มาตรฐาน

ใช้: ./probe.py http://127.0.0.1:8090/version --seconds 20 --rate 20
"""

import argparse
import sys
import time
import urllib.error
import urllib.request
from collections import Counter
from concurrent.futures import ThreadPoolExecutor


def one(url, timeout):
    """คืน (สำเร็จไหม, เหตุผล, ใครตอบ) เปิดการเชื่อมต่อใหม่ทุกครั้ง"""
    try:
        with urllib.request.urlopen(url, timeout=timeout) as response:
            body = response.read(200).decode(errors="replace").strip()
            return True, str(response.status), response.headers.get("X-Served-By") or body
    except urllib.error.HTTPError as error:
        return False, f"HTTP {error.code}", None
    except OSError as error:
        return False, type(getattr(error, "reason", error)).__name__, None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("url")
    parser.add_argument("--seconds", type=int, default=20)
    parser.add_argument("--rate", type=int, default=20, help="request ต่อวินาที")
    parser.add_argument("--timeout", type=float, default=3)
    parser.add_argument("--max-failed", type=int, help="จบด้วย exit 1 ถ้าเสียเกินนี้")
    parser.add_argument("--min-failed", type=int, default=0, help="จบด้วย exit 1 ถ้าเสียน้อยกว่านี้")
    parser.add_argument("--clean-tail", type=int, default=0, help="วินาทีสุดท้ายกี่วินาทีที่ต้องไม่เสียเลย")
    args = parser.parse_args()

    start = time.monotonic()
    jobs = []
    with ThreadPoolExecutor(max_workers=max(32, int(args.rate * args.timeout * 2))) as pool:
        for n in range(args.seconds * args.rate):
            time.sleep(max(0, start + n / args.rate - time.monotonic()))
            jobs.append((n // args.rate, pool.submit(one, args.url, args.timeout)))
        results = [(second, *job.result()) for second, job in jobs]

    failed = Counter(second for second, ok, _, _ in results if not ok)
    total_failed = sum(failed.values())
    print(f"ยิง {len(results)}  เสีย {total_failed} ({100 * total_failed / len(results):.1f}%)")
    print("แต่ละวินาที  " + "".join("x" if failed[s] else "." for s in range(args.seconds)) + "  (x = มีที่เสีย)")
    for reason, count in Counter(r for _, ok, r, _ in results if not ok).most_common():
        print(f"  เสียเพราะ {reason}: {count}")
    for server, count in sorted(Counter(s for _, ok, _, s in results if ok).items()):
        print(f"  ตอบโดย {server}: {count}")

    tail = sum(failed[s] for s in range(args.seconds - args.clean_tail, args.seconds))
    too_many = args.max_failed is not None and total_failed > args.max_failed
    sys.exit(1 if too_many or total_failed < args.min_failed or tail else 0)


if __name__ == "__main__":
    main()
