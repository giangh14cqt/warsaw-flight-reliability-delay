"""Idempotent ingestion of EUROCONTROL/OpenSky OPDI v002 monthly flight lists.

Source:
    https://www.eurocontrol.int/performance/data/download/OPDI/v002/flight_list/flight_list_{YYYYMM}.parquet

Target Volume layout:
    {DATABRICKS_VOLUME_RAW}/opdi_flights/year={YYYY}/month={MM}/flight_list_{YYYYMM}.parquet
"""

from __future__ import annotations

import argparse
from pathlib import Path

from src.config import load_config
from src.ingestion.utils import (
    logger,
    remote_file_exists,
    stage_dir,
    stream_download,
    upload_to_volume,
)

OPDI_BASE_URL = (
    "https://www.eurocontrol.int/performance/data/download/OPDI/v002/flight_list"
)


def iter_year_months(start_ym: str, end_ym: str) -> list[tuple[int, int]]:
    sy, sm = int(start_ym[:4]), int(start_ym[4:6])
    ey, em = int(end_ym[:4]), int(end_ym[4:6])
    out: list[tuple[int, int]] = []
    y, m = sy, sm
    while (y, m) <= (ey, em):
        out.append((y, m))
        m += 1
        if m > 12:
            m = 1
            y += 1
    return out


def ingest_opdi_flights(
    start_ym: str,
    end_ym: str,
    volume_root: str,
    profile: str | None = None,
    overwrite: bool = False,
) -> dict[str, int]:
    months = iter_year_months(start_ym, end_ym)
    stats = {"downloaded": 0, "skipped": 0, "failed": 0}

    with stage_dir() as tmp:
        tmp_path = Path(tmp)
        for year, month in months:
            ym = f"{year:04d}{month:02d}"
            filename = f"flight_list_{ym}.parquet"
            url = f"{OPDI_BASE_URL}/{filename}"
            target = (
                f"{volume_root}/opdi_flights/year={year:04d}/month={month:02d}/{filename}"
            )

            if not overwrite and remote_file_exists(target, profile=profile):
                logger.info("Already landed (skipping): %s", target)
                stats["skipped"] += 1
                continue

            local_file = tmp_path / filename
            try:
                logger.info("Downloading %s ...", url)
                nbytes = stream_download(url, local_file, timeout=300)
                logger.info("Downloaded %s (%.2f MB)", filename, nbytes / (1024 * 1024))
                upload_to_volume(local_file, target, profile=profile, overwrite=overwrite)
                local_file.unlink(missing_ok=True)
                stats["downloaded"] += 1
            except Exception as exc:
                logger.error("Failed to ingest %s: %s", ym, exc)
                stats["failed"] += 1

    logger.info("OPDI ingestion summary: %s", stats)
    return stats


def main() -> None:
    cfg = load_config()
    parser = argparse.ArgumentParser(description="Ingest OPDI v002 monthly Parquet files.")
    parser.add_argument("--sample", action="store_true", help="Ingest only 202506 sample month.")
    parser.add_argument("--start-ym", default="202301", help="Start YYYYMM (default: 202301).")
    parser.add_argument("--end-ym", default="202512", help="End YYYYMM (default: 202512).")
    parser.add_argument("--profile", default=None, help="Databricks CLI profile for local uploads.")
    parser.add_argument("--overwrite", action="store_true", help="Overwrite existing volume files.")
    args = parser.parse_args()

    start_ym = "202506" if args.sample else args.start_ym
    end_ym = "202506" if args.sample else args.end_ym
    ingest_opdi_flights(
        start_ym=start_ym,
        end_ym=end_ym,
        volume_root=cfg.volume_raw,
        profile=args.profile,
        overwrite=args.overwrite,
    )


if __name__ == "__main__":
    main()
