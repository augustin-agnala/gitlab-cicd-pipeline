def test_index_returns_service_metadata(client):
    response = client.get("/")
    assert response.status_code == 200
    assert response.get_json() == {
        "service": "notes-api",
        "version": "test",
        "environment": "ci",
    }


def test_health(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.get_json() == {"status": "ok"}


def test_notes_start_empty(client):
    assert client.get("/api/notes").get_json() == []


def test_create_then_read_note(client):
    created = client.post("/api/notes", json={"title": "  premier déploiement  "})
    assert created.status_code == 201
    note = created.get_json()
    assert note["id"] == 1
    assert note["title"] == "premier déploiement"
    assert note["created_at"].endswith("+00:00")

    fetched = client.get("/api/notes/1")
    assert fetched.status_code == 200
    assert fetched.get_json() == note
    assert client.get("/api/notes").get_json() == [note]


def test_ids_are_sequential(client):
    client.post("/api/notes", json={"title": "a"})
    second = client.post("/api/notes", json={"title": "b"}).get_json()
    assert second["id"] == 2


def test_rejects_non_json_body(client):
    response = client.post("/api/notes", data="pas du json", content_type="text/plain")
    assert response.status_code == 400


def test_rejects_missing_or_blank_title(client):
    assert client.post("/api/notes", json={}).status_code == 400
    assert client.post("/api/notes", json={"title": "   "}).status_code == 400
    assert client.post("/api/notes", json={"title": 42}).status_code == 400


def test_rejects_too_long_title(client):
    response = client.post("/api/notes", json={"title": "x" * 121})
    assert response.status_code == 400


def test_unknown_note_returns_404(client):
    assert client.get("/api/notes/99").status_code == 404


def test_unknown_route_returns_json_404(client):
    response = client.get("/nope")
    assert response.status_code == 404
    assert response.get_json() == {"error": "ressource introuvable"}


def test_apps_do_not_share_state():
    from app import create_app

    first = create_app({"TESTING": True}).test_client()
    second = create_app({"TESTING": True}).test_client()
    first.post("/api/notes", json={"title": "isolée"})
    assert second.get("/api/notes").get_json() == []
