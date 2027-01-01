import signal
import sys
import time


def stop(_signum, _frame):
    print("กำลังปิดอย่างเรียบร้อย", flush=True)
    sys.exit(0)


signal.signal(signal.SIGTERM, stop)
print("ready", flush=True)
while True:
    time.sleep(1)
