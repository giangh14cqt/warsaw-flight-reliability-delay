"""Validate and deploy the Step 5 Databricks Dashboard and Genie space."""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import time
from pathlib import Path
from typing import Any


APP_DIR = Path(__file__).resolve().parent
DASHBOARD_FILE = APP_DIR / "warsaw_flight_reliability_dashboard.lvdash.json"
GENIE_FILE = APP_DIR / "warsaw_flight_reliability_genie.json"
DASHBOARD_NAME = "Warsaw Flight Reliability Radar"
GENIE_NAME = "Warsaw Flight Reliability Assistant"
GENIE_DESCRIPTION = (
    "Ask business questions about WAW/WMI route reliability, weather, airlines, "
    "time of day, and official Eurocontrol ATFM causes."
)


def find_databricks_cli() -> str:
    configured = os.getenv("DATABRICKS_CLI_EXECUTABLE")
    if configured:
        return configured

    discovered = shutil.which("databricks")
    if discovered:
        return discovered

    if os.name == "nt":
        local_app_data = os.getenv("LOCALAPPDATA")
        if local_app_data:
            package_root = Path(local_app_data) / "Microsoft" / "WinGet" / "Packages"
            matches = sorted(package_root.glob("Databricks.DatabricksCLI_*/databricks.exe"))
            if matches:
                return str(matches[-1])

    raise RuntimeError("Databricks CLI was not found. Install it or set DATABRICKS_CLI_EXECUTABLE.")


def cli_json(cli: str, profile: str, *args: str) -> Any:
    command = [cli, *args, "-o", "json", "--profile", profile]
    result = subprocess.run(command, capture_output=True, text=True, check=False)
    if result.returncode != 0:
        raise RuntimeError(
            f"Command failed ({' '.join(args)}):\n{result.stderr.strip() or result.stdout.strip()}"
        )
    return json.loads(result.stdout) if result.stdout.strip() else {}


def validate_dataset_queries(
    cli: str,
    profile: str,
    warehouse_id: str,
    dashboard: dict[str, Any],
) -> None:
    for dataset in dashboard["datasets"]:
        statement = "".join(dataset["queryLines"])
        response = cli_json(
            cli,
            profile,
            "api",
            "post",
            "/api/2.0/sql/statements",
            "--json",
            json.dumps(
                {
                    "warehouse_id": warehouse_id,
                    "statement": statement,
                    "wait_timeout": "50s",
                    "on_wait_timeout": "CONTINUE",
                    "row_limit": 1,
                },
                separators=(",", ":"),
            ),
        )
        statement_id = response["statement_id"]
        state = response["status"]["state"]
        deadline = time.monotonic() + 300
        while state in {"PENDING", "RUNNING"} and time.monotonic() < deadline:
            time.sleep(2)
            response = cli_json(
                cli,
                profile,
                "api",
                "get",
                f"/api/2.0/sql/statements/{statement_id}",
            )
            state = response["status"]["state"]
        if state != "SUCCEEDED":
            error = response.get("status", {}).get("error", {})
            raise RuntimeError(
                f"Dataset {dataset['name']} failed validation: state={state}, error={error}"
            )
        print(f"Validated dashboard dataset: {dataset['name']}")


def deploy_dashboard(
    cli: str,
    profile: str,
    warehouse_id: str,
    serialized_dashboard: str,
) -> dict[str, Any]:
    dashboards = cli_json(cli, profile, "lakeview", "list")
    existing = next(
        (
            item
            for item in dashboards
            if item.get("display_name") == DASHBOARD_NAME
            and item.get("lifecycle_state", "ACTIVE") == "ACTIVE"
        ),
        None,
    )
    if existing:
        dashboard_id = existing["dashboard_id"]
        dashboard = cli_json(
            cli,
            profile,
            "lakeview",
            "update",
            dashboard_id,
            "--display-name",
            DASHBOARD_NAME,
            "--warehouse-id",
            warehouse_id,
            "--serialized-dashboard",
            serialized_dashboard,
        )
    else:
        dashboard = cli_json(
            cli,
            profile,
            "lakeview",
            "create",
            "--display-name",
            DASHBOARD_NAME,
            "--warehouse-id",
            warehouse_id,
            "--serialized-dashboard",
            serialized_dashboard,
        )
        dashboard_id = dashboard["dashboard_id"]

    published = cli_json(
        cli,
        profile,
        "lakeview",
        "publish",
        dashboard_id,
        "--warehouse-id",
        warehouse_id,
        "--embed-credentials=true",
    )
    return {"draft": dashboard, "published": published}


def deploy_genie(
    cli: str,
    profile: str,
    warehouse_id: str,
    serialized_space: str,
) -> dict[str, Any]:
    response = cli_json(cli, profile, "genie", "list-spaces")
    existing = next(
        (space for space in response.get("spaces", []) if space.get("title") == GENIE_NAME),
        None,
    )
    if existing:
        return cli_json(
            cli,
            profile,
            "genie",
            "update-space",
            existing["space_id"],
            "--title",
            GENIE_NAME,
            "--description",
            GENIE_DESCRIPTION,
            "--warehouse-id",
            warehouse_id,
            "--serialized-space",
            serialized_space,
        )

    return cli_json(
        cli,
        profile,
        "genie",
        "create-space",
        warehouse_id,
        serialized_space,
        "--title",
        GENIE_NAME,
        "--description",
        GENIE_DESCRIPTION,
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", default="uw-bigdata")
    parser.add_argument("--warehouse-id", required=True)
    args = parser.parse_args()

    cli = find_databricks_cli()
    dashboard = json.loads(DASHBOARD_FILE.read_text(encoding="utf-8"))
    genie = json.loads(GENIE_FILE.read_text(encoding="utf-8"))

    validate_dataset_queries(cli, args.profile, args.warehouse_id, dashboard)
    dashboard_result = deploy_dashboard(
        cli,
        args.profile,
        args.warehouse_id,
        json.dumps(dashboard, separators=(",", ":")),
    )
    genie_result = deploy_genie(
        cli,
        args.profile,
        args.warehouse_id,
        json.dumps(genie, separators=(",", ":")),
    )

    summary = {
        "dashboard_id": dashboard_result["draft"].get("dashboard_id"),
        "dashboard_path": dashboard_result["draft"].get("path"),
        "genie_space_id": genie_result.get("space_id"),
        "genie_title": genie_result.get("title"),
    }
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
