"""ยิง request ต่อเนื่องผ่าน Service แล้วนับว่าพลาดกี่ครั้ง ใช้ผ่าน load.sh"""

import collections
import http.client
import os
import threading
import time
import urllib.request

url = os.environ.get("URL", "http://demo/version")
seconds = int(os.environ.get("SECONDS_TO_RUN", "20"))
end = time.monotonic() + seconds
result = collections.Counter()


def worker():
    while time.monotonic() < end:
        try:
            # เปิด connection ใหม่ทุกครั้ง ให้ Service เลือก Pod ใหม่ทุกครั้ง
            with urllib.request.urlopen(url, timeout=3) as r:
                result[f"{r.status} {r.read().decode().strip()}"] += 1
        except (OSError, http.client.HTTPException) as e:
            result[f"FAIL {getattr(e, 'reason', e)}"] += 1
        time.sleep(0.01)


threads = [threading.Thread(target=worker) for _ in range(8)]
[t.start() for t in threads]
[t.join() for t in threads]
for key, n in sorted(result.items()):
    print(f"{n:6}  {key}")
