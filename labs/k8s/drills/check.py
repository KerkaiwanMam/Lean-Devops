"""สร้างลิงก์ 1 อัน แล้วเปิด 10 ครั้งผ่าน Service"""

import json
import sys
import urllib.error
import urllib.request


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


opener = urllib.request.build_opener(NoRedirect)


def call(path, data=None):
    req = urllib.request.Request("http://demo" + path, data, {"Content-Type": "application/json"})
    try:
        with opener.open(req, timeout=3) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, e.read()


try:
    _, body = call("/links", b'{"url": "https://example.com"}')
    link = json.loads(body)["id"]
    codes = [call("/links/" + link)[0] for _ in range(10)]
except OSError as e:
    sys.exit(f"เรียก http://demo ไม่ได้: {getattr(e, 'reason', e)}")
print("ผลการเปิดลิงก์ 10 ครั้ง:", codes)
sys.exit(codes != [302] * 10)
