"""Shared fixtures. The app tests run inside lab/app's own environment (see `make test`)."""

import importlib.util
import os
import sys
import uuid
from pathlib import Path
from unittest import mock

import pytest

ROOT = Path(__file__).resolve().parents[1]
LAB = Path(os.environ.get("LAB", ROOT / "lab"))


def load_app(app_dir: Path):
    """Import app/main.py with stub credentials and tracing, so nothing reaches Google Cloud."""
    import google.auth
    from google.auth.credentials import AnonymousCredentials

    os.environ.setdefault("AGENT_SERVER_URL", "http://localhost:8004")
    os.environ["TEMPLATE_NAME"] = "projects/p/locations/us-central1/templates/course-creator-security-policy"
    sys.path.insert(0, str(app_dir))
    sys.modules.pop("safety_util", None)
    try:
        with (
            mock.patch.object(google.auth, "default", return_value=(AnonymousCredentials(), "p")),
            mock.patch("opentelemetry.exporter.cloud_trace.CloudTraceSpanExporter", mock.MagicMock()),
        ):
            name = f"main_{uuid.uuid4().hex}"
            spec = importlib.util.spec_from_file_location(name, app_dir / "main.py")
            module = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(module)
            return module
    finally:
        sys.path.remove(str(app_dir))


@pytest.fixture
def lab_app():
    if not (LAB / "app/main.py").exists():
        pytest.skip("No lab/ yet: run make setup (or clone the starter) and make catch-up")
    return LAB / "app"
