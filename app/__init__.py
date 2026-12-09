"""Petite API Flask servie par la chaîne CI/CD.

L'application reste volontairement simple : elle sert de charge utile au
pipeline (tests, analyse, image, scan, déploiement). Les notes sont gardées
en mémoire, il n'y a pas de base de données.
"""

import os
from datetime import UTC, datetime

from flask import Flask, jsonify, request

MAX_TITLE_LENGTH = 120


def create_app(config=None):
    app = Flask(__name__)
    app.config.update(
        APP_VERSION=os.getenv("APP_VERSION", "dev"),
        APP_ENV=os.getenv("APP_ENV", "local"),
    )
    if config:
        app.config.update(config)

    notes = []

    @app.get("/")
    def index():
        return jsonify(
            service="notes-api",
            version=app.config["APP_VERSION"],
            environment=app.config["APP_ENV"],
        )

    @app.get("/health")
    def health():
        return jsonify(status="ok")

    @app.get("/api/notes")
    def list_notes():
        return jsonify(notes)

    @app.post("/api/notes")
    def create_note():
        payload = request.get_json(silent=True)
        if not isinstance(payload, dict):
            return jsonify(error="corps JSON attendu"), 400

        title = payload.get("title")
        if not isinstance(title, str) or not title.strip():
            return jsonify(error="champ 'title' obligatoire"), 400
        title = title.strip()
        if len(title) > MAX_TITLE_LENGTH:
            return jsonify(error=f"'title' limité à {MAX_TITLE_LENGTH} caractères"), 400

        note = {
            "id": len(notes) + 1,
            "title": title,
            "created_at": datetime.now(UTC).isoformat(timespec="seconds"),
        }
        notes.append(note)
        return jsonify(note), 201

    @app.get("/api/notes/<int:note_id>")
    def get_note(note_id):
        for note in notes:
            if note["id"] == note_id:
                return jsonify(note)
        return jsonify(error="note introuvable"), 404

    @app.errorhandler(404)
    def not_found(_error):
        return jsonify(error="ressource introuvable"), 404

    return app
