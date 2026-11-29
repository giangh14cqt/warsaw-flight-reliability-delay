"""Centralized configuration for Warsaw Flight Reliability & Delay Radar.

Reads settings from environment variables (or `.env` in local dev) so that
notebooks and scripts run consistently across local machines and Databricks.
"""

from __future__ import annotations

import os
from dataclasses import dataclass

try:
    from dotenv import load_dotenv

    load_dotenv()
except ImportError:
    # python-dotenv is optional inside Databricks Serverless / Spark runtimes
    pass


# Core Warsaw airport metadata (ICAO <-> IATA)
WARSAW_AIRPORTS: dict[str, dict[str, object]] = {
    "EPWA": {
        "iata": "WAW",
        "name": "Warsaw Chopin Airport",
        "lat": 52.1657,
        "lon": 20.9671,
        "timezone": "Europe/Warsaw",
    },
    "EPMO": {
        "iata": "WMI",
        "name": "Warsaw Modlin Airport",
        "lat": 52.4511,
        "lon": 20.6518,
        "timezone": "Europe/Warsaw",
    },
}

WARSAW_ICAO_CODES: tuple[str, ...] = tuple(WARSAW_AIRPORTS.keys())
WARSAW_IATA_CODES: tuple[str, ...] = tuple(
    str(meta["iata"]) for meta in WARSAW_AIRPORTS.values()
)


@dataclass(frozen=True)
class DatabricksConfig:
    catalog: str
    schema_bronze: str
    schema_silver: str
    schema_gold: str
    volume_raw: str
    dev_mode: bool
    sample_start_date: str
    sample_end_date: str

    def table(self, layer: str, name: str) -> str:
        """Return fully qualified three-level Unity Catalog table name."""
        schema_map = {
            "bronze": self.schema_bronze,
            "silver": self.schema_silver,
            "gold": self.schema_gold,
        }
        if layer not in schema_map:
            raise ValueError(f"Unknown layer '{layer}'. Expected one of {list(schema_map)}")
        return f"{self.catalog}.{schema_map[layer]}.{name}"


def load_config() -> DatabricksConfig:
    """Load runtime configuration from environment variables."""
    catalog = os.getenv("DATABRICKS_CATALOG", "workspace")
    schema_bronze = os.getenv("DATABRICKS_SCHEMA_BRONZE", "bronze")
    schema_silver = os.getenv("DATABRICKS_SCHEMA_SILVER", "silver")
    schema_gold = os.getenv("DATABRICKS_SCHEMA_GOLD", "gold")
    volume_raw = os.getenv(
        "DATABRICKS_VOLUME_RAW",
        f"/Volumes/{catalog}/{schema_bronze}/raw_landing",
    )
    dev_mode = os.getenv("DEV_MODE", "true").strip().lower() in {"1", "true", "yes"}
    sample_start_date = os.getenv("SAMPLE_START_DATE", "2025-06-01")
    sample_end_date = os.getenv("SAMPLE_END_DATE", "2025-06-07")

    return DatabricksConfig(
        catalog=catalog,
        schema_bronze=schema_bronze,
        schema_silver=schema_silver,
        schema_gold=schema_gold,
        volume_raw=volume_raw,
        dev_mode=dev_mode,
        sample_start_date=sample_start_date,
        sample_end_date=sample_end_date,
    )
