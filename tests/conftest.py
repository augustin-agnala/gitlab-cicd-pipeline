import pytest

from app import create_app


@pytest.fixture
def client():
    app = create_app({"TESTING": True, "APP_VERSION": "test", "APP_ENV": "ci"})
    with app.test_client() as test_client:
        yield test_client
