"""Idempotent ingestion of IEM ASOS/METAR 30-min weather observations for EPWA & EPMO.

Source:
    https://mesonet.agron.iastate.edu/cgi-bin/request/asos.py

Target Volume layout:
    {DATABRICKS_VOLUME_RAW}/weather_metar/year={YYYY}/metar_warsaw_{YYYY}.csv
    (or metar_warsaw_202506_sample.csv when --sample is used)
"""

from __future__ import annotations

import argparse
from pathlib import Path
from urllib.parse import urlencode

from src.config import WARSAW_ICAO_CODES, load_config
from src.ingestion.utils import (
    logger,
    remote_file_exists,
    stage_dir,
    stream_download,
    upload_to_volume,
)

IEM_ASOS_URL = "https://mesonet.agron.iastate.edu/cgi-bin/request/asos.py"


def build_iem_url(
    stations: tuple[str, ...],
    year1: int,
    month1: int,
    day1: int,
    year2: int,
    month2: int,
    day2: int,
) -> str:
    params: list[tuple[str, str]] = [("station", st) for st in stations]
    params.extend(
        [
            ("data", "all"),
            ("year1", str(year1)),
            ("month1", str(month1)),
            ("day1", str(day1)),
            ("year2", str(year2)),
            ("month2", str(month2)),
            ("day2", str(day2)),
            ("tz", "Etc/UTC"),
            ("format", "onlycomma"),
            ("latlon", "no"),
            ("elev", "no"),
            ("missing", "M"),
            ("trace", "T"),
            ("direct", "no"),
            ("report_type", "3"),
            ("report_type", "4"),
        ]
    )
    return f"{IEM_ASOS_URL}?{urlencode(params)}"


def ingest_weather_metar(
    start_year: int,
    end_year: int,
    volume_root: str,
    profile: str | None = None,
    overwrite: bool = False,
    sample: bool = False,
) -> dict[str, int]:
    stats = {"downloaded": 0, "skipped": 0, "failed": 0}

    with stage_dir() as tmp:
        tmp_path = Path(tmp)
        if sample:
            jobs = [
                (
                    2025,
                    "metar_warsaw_202506_sample.csv",
                    build_iem_url(WARSAW_ICAO_CODES, 2025, 6, 1, 2025, 7, 1),
                )
            ]
        else:
            jobs = [
                (
                    year,
                    f"metar_warsaw_{year}.csv",
                    build_iem_url(WARSAW_ICAO_CODES, year, 1, 1, year + 1, 1, 1),
                )
                for year in range(start_year, end_year + 1)
            ]

        for year, filename, url in jobs:
            target = f"{volume_root}/weather_metar/year={year}/{filename}"
            if not overwrite and remote_file_exists(target, profile=profile):
                logger.info("Already landed (skipping): %s", target)
                stats["skipped"] += 1
                continue

            local_file = tmp_path / filename
            try:
                logger.info("Downloading IEM METAR %s ...", filename)
                nbytes = stream_download(url, local_file, timeout=180)
                logger.info("Downloaded %s (%.1f KB)", filename, nbytes / 1024)
                upload_to_volume(local_file, target, profile=profile, overwrite=overwrite)
                local_file.unlink(missing_ok=True)
                stats["downloaded"] += 1
            except Exception as exc:
                logger.error("Failed to ingest METAR %s: %s", filename, exc)
                stats["failed"] += 1

    logger.info("METAR ingestion summary: %s", stats)
    return stats


def main() -> None:
    cfg = load_config()
    parser = argparse.ArgumentParser(description="Ingest IEM METAR CSVs for EPWA & EPMO.")
    parser.add_argument("--sample", action="store_true", help="Ingest only June 2025 sample.")
    parser.add_argument("--start-year", type=int, default=2023, help="Start year (default: 2023).")
    parser.add_argument("--end-year", type=int, default=2025, help="End year (default: 2025).")
    parser.add_argument("--profile", default=None, help="Databricks CLI profile for local uploads.")
    parser.add_argument("--overwrite", action="store_true", help="Overwrite existing volume files.")
    args = parser.parse_args()

    ingest_weather_metar(
        start_year=args.start_year,
        end_year=args.end_year,
        volume_root=cfg.volume_raw,
        profile=args.profile,
        overwrite=args.overwrite,
        sample=args.sample,
    )


if __name__ == "__main__":
    main()
