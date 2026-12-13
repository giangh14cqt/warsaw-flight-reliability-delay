"""Shared helpers for idempotent raw data ingestion into Databricks Volumes."""

from __future__ import annotations

import logging
import os
import shutil
import subprocess
import tempfile
import urllib.request
from pathlib import Path

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
)
logger = logging.getLogger("ingestion")


def is_databricks_runtime() -> bool:
    """Return True when running inside a Databricks cluster/serverless runtime."""
    return "DATABRICKS_RUNTIME_VERSION" in os.environ or Path("/Volumes").exists()


def remote_file_exists(volume_path: str, profile: str | None = None) -> bool:
    """Check whether a file already exists in a Unity Catalog Volume."""
    if is_databricks_runtime() and not profile:
        return Path(volume_path).exists()

    cmd = ["databricks", "fs", "ls", f"dbfs:{volume_path}"]
    if profile:
        cmd.extend(["--profile", profile])
    res = subprocess.run(cmd, capture_output=True, text=True)
    return res.returncode == 0 and bool(res.stdout.strip())


def upload_to_volume(
    local_path: Path,
    volume_path: str,
    profile: str | None = None,
    overwrite: bool = False,
) -> None:
    """Copy a local file to a Databricks Unity Catalog Volume."""
    if is_databricks_runtime() and not profile:
        target = Path(volume_path)
        target.parent.mkdir(parents=True, exist_ok=True)
        if target.exists() and not overwrite:
            logger.info("Skipping existing file: %s", volume_path)
            return
        shutil.copyfile(local_path, target)
        logger.info("Saved directly to volume: %s", volume_path)
        return

    parent_dir = str(Path(volume_path).parent)
    mkdir_cmd = ["databricks", "fs", "mkdirs", f"dbfs:{parent_dir}"]
    if profile:
        mkdir_cmd.extend(["--profile", profile])
    mkdir_res = subprocess.run(mkdir_cmd, capture_output=True, text=True)
    if mkdir_res.returncode != 0:
        raise RuntimeError(f"databricks fs mkdirs failed: {mkdir_res.stderr.strip()}")

    cmd = ["databricks", "fs", "cp", str(local_path), f"dbfs:{volume_path}"]
    if overwrite:
        cmd.append("--overwrite")
    if profile:
        cmd.extend(["--profile", profile])
    logger.info("Uploading %s -> dbfs:%s", local_path.name, volume_path)
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"databricks fs cp failed: {res.stderr.strip()}")
    logger.info("Uploaded successfully: dbfs:%s", volume_path)


def stream_download(url: str, dest_path: Path, timeout: int = 120) -> int:
    """Stream-download a URL to dest_path and return bytes written."""
    dest_path.parent.mkdir(parents=True, exist_ok=True)
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "WarsawFlightReliabilityRadar/1.0 (UW BigData Course)"},
    )
    total = 0
    with urllib.request.urlopen(req, timeout=timeout) as resp, open(dest_path, "wb") as out:
        while True:
            chunk = resp.read(1024 * 1024)  # 1 MB chunks
            if not chunk:
                break
            out.write(chunk)
            total += len(chunk)
    return total


def stage_dir() -> tempfile.TemporaryDirectory[str]:
    """Return a temporary staging directory for local downloads before upload."""
    return tempfile.TemporaryDirectory(prefix="warsaw_flights_ingest_")
