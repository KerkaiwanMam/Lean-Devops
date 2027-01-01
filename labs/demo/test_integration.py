"""ต้องมี Redis จริง ข้ามเองเมื่อไม่ได้ตั้ง REDIS_URL"""

import os

import pytest

from app import create_app, make_store

pytestmark = pytest.mark.skipif(not os.environ.get("REDIS_URL"), reason="ไม่ได้ตั้ง REDIS_URL")


def test_link_survives_app_restart():
    created = create_app(make_store()).test_client().post("/links", json={"url": "https://example.com/a"})
    link_id = created.get_json()["id"]

    # แอปตัวใหม่ ต่อ Redis ตัวเดิม ต้องยังเห็นลิงก์
    opened = create_app(make_store()).test_client().get(f"/links/{link_id}")
    assert opened.headers["Location"] == "https://example.com/a"
