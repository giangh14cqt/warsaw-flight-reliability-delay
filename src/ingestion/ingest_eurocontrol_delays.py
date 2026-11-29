"""Idempotent ingestion of EUROCONTROL Airport Arrival ATFM Delays (apt_dly).

Source:
    https://www.eurocontrol.int/performance/data/download/csv/apt_dly_{YYYY}.csv.bz2

Data Quality Note:
    EUROCONTROL publishes `apt_dly_*.csv.bz2` in `latin-1` encoding (contains European
    umlauts like Düsseldorf/Zürich). We decompress and transcode to clean UTF-8 CSV
    without mutating any data values so Spark / Databricks SQL reads all rows cleanly.

Target Volume layout:
    {DATABRICKS_VOLUME_RAW}/eurocontrol_apt_dly/year={YYYY}/apt_dly_{YYYY}.csv
"""

from __future__ import annotations

import argparse
import bz2
from pathlib import Path

from src.config import load_config
from src.ingestion.utils import (
    logger,
    remote_file_exists,
    stage_dir,
    stream_download,
    upload_to_volume,
)

EUROCONTROL_BASE_URL = "https://www.eurocontrol.int/performance/data/download/csv"


def ingest_eurocontrol_delays(
    start_year: int,
    end_year: int,
    volume_root: str,
    profile: str | None = None,
    overwrite: bool = False,
) -> dict[str, int]:
    stats = {"downloaded": 0, "skipped": 0, "failed": 0}

    with stage_dir() as tmp:
        tmp_path = Path(tmp)
        for year in range(start_year, end_year + 1):
            src_name = f"apt_dly_{year}.csv.bz2"
            dst_name = f"apt_dly_{year}.csv"
            url = f"{EUROCONTROL_BASE_URL}/{src_name}"
            target = f"{volume_root}/eurocontrol_apt_dly/year={year}/{dst_name}"

            if not overwrite and remote_file_exists(target, profile=profile):
                logger.info("Already landed (skipping): %s", target)
                stats["skipped"] += 1
                continue

            bz2_file = tmp_path / src_name
            utf8_file = tmp_path / dst_name
            try:
                logger.info("Downloading %s ...", url)
                nbytes = stream_download(url, bz2_file, timeout=120)
                logger.info("Downloaded %s (%.1f KB)", src_name, nbytes / 1024)

                # Transcode latin-1 -> UTF-8 without mutating raw cell values
                row_count = 0
                with bz2.open(bz2_file, "rt", encoding="latin-1") as fin, open(
                    utf8_file, "w", encoding="utf-8", newline=""
                ) as fout:
                    for line in fin:
                        fout.write(line)
                        row_count += 1
                logger.info(
                    "Transcoded %s -> %s (%d lines, latin-1 -> utf-8)",
                    src_name,
                    dst_name,
                    row_count,
                )

                upload_to_volume(utf8_file, target, profile=profile, overwrite=overwrite)
                bz2_file.unlink(missing_ok=True)
                utf8_file.unlink(missing_ok=True)
                stats["downloaded"] += 1
            except Exception as exc:
                logger.error("Failed to ingest Eurocontrol %s: %s", year, exc)
                stats["failed"] += 1

    logger.info("Eurocontrol ingestion summary: %s", stats)
    return stats


def main() -> None:
    cfg = load_config()
    parser = argparse.ArgumentParser(description="Ingest EUROCONTROL apt_dly CSVs.")
    parser.add_argument("--sample", action="store_true", help="Ingest only 2025 sample year.")
    parser.add_argument("--start-year", type=int, default=2023, help="Start year (default: 2023).")
    parser.add_argument("--end-year", type=int, default=2025, help="End year (default: 2025).")
    parser.add_argument("--profile", default=None, help="Databricks CLI profile for local uploads.")
    parser.add_argument("--overwrite", action="store_true", help="Overwrite existing volume files.")
    args = parser.parse_args()

    start_year = 2025 if args.sample else args.start_year
    end_year = 2025 if args.sample else args.end_year
    ingest_eurocontrol_delays(
        start_year=start_year,
        end_year=end_year,
        volume_root=cfg.volume_raw,
        profile=args.profile,
        overwrite=args.overwrite,
    )


if __name__ == "__main__":
    main()
