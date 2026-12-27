import pytest

from app import MemoryStore, create_app


@pytest.fixture
def client():
    return create_app(MemoryStore()).test_client()


def test_healthz(client):
    response = client.get("/healthz")
    assert response.status_code == 200
    assert response.get_json() == {"status": "ok"}


def test_create_and_open_link(client):
    created = client.post("/links", json={"url": "https://example.com/a"})
    assert created.status_code == 201

    opened = client.get(f"/links/{created.get_json()['id']}")
    assert opened.status_code == 302
    assert opened.headers["Location"] == "https://example.com/a"


@pytest.mark.parametrize("body", [{}, [], {"url": 1}, {"url": "javascript:alert(1)"}, {"url": "http://[x"}])
def test_reject_bad_url(client, body):
    assert client.post("/links", json=body).status_code == 400


def test_unknown_link(client):
    assert client.get("/links/nope").status_code == 404


def test_metrics_use_route_not_real_url(client):
    client.get("/links/some-random-id")
    text = client.get("/metrics").get_data(as_text=True)
    assert 'path="/links/<link_id>"' in text
    assert "some-random-id" not in text
