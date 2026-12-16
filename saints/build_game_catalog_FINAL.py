"""Build the final game database from the clearly named FINAL datasets."""

from pathlib import Path

import build_game_catalog as builder


ROOT = Path(__file__).resolve().parent
builder.MASTER = ROOT / "saints_master_FINAL.sqlite"
builder.OUTPUT = ROOT / "saints_game_catalog_FINAL.sqlite"
builder.DATASETS = {
    "biblical_figure_records": ROOT / "biblical_figure_records_FINAL.csv",
    "saints_calendar_366": ROOT / "saints_calendar_by_day_366_FINAL.csv",
    "biblical_name_recognition": ROOT / "biblical_name_recognition_FINAL.csv",
    "name_alias_candidates": ROOT / "male_saint_name_aliases_FINAL.csv",
    "common_name_resolutions": ROOT / "common_name_resolutions_FINAL.csv",
}


if __name__ == "__main__":
    builder.main()
