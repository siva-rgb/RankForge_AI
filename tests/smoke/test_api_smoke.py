import pytest
from fastapi.testclient import TestClient

from rankforge_api.main import app

pytestmark = pytest.mark.smoke

client = TestClient(app)


def test_healthz() -> None:
    response = client.get("/healthz")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_version_defaults_to_dev(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("GIT_SHA", raising=False)
    assert client.get("/version").json() == {"sha": "dev"}
