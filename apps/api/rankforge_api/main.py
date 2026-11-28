"""API entry point. Run locally with: uv run uvicorn rankforge_api.main:app --app-dir apps/api"""

import os

from fastapi import FastAPI

app = FastAPI(title="RankForge API", version="0.1.0")


@app.get("/healthz")
def healthz() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/version")
def version() -> dict[str, str]:
    # GIT_SHA is baked into the image by CI; deploy smoke checks compare it with git HEAD.
    return {"sha": os.environ.get("GIT_SHA", "dev")}
