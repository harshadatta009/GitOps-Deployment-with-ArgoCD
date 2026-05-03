import os
from fastapi import FastAPI
from pydantic import BaseModel

app = FastAPI(title="GitOps Demo App")

APP_VERSION = os.getenv("APP_VERSION", "1.0.0")


class HealthResponse(BaseModel):
    status: str
    version: str
    message: str


@app.get("/", response_model=HealthResponse)
def root():
    return HealthResponse(
        status="ok",
        version=APP_VERSION,
        message="Hello from the GitOps pipeline!",
    )


@app.get("/health", response_model=HealthResponse)
def health():
    return HealthResponse(
        status="ok",
        version=APP_VERSION,
        message="Service is healthy.",
    )
