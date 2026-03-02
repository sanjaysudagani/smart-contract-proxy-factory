from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

from dotenv import load_dotenv

load_dotenv()


@dataclass(frozen=True)
class Settings:
    api_host: str = os.getenv("API_HOST", "0.0.0.0")
    api_port: int = int(os.getenv("API_PORT", "8000"))
    log_level: str = os.getenv("LOG_LEVEL", "INFO")
    plan_output_directory: Path = Path(os.getenv("PLAN_OUTPUT_DIRECTORY", "data/plans"))
    max_batch_size: int = int(os.getenv("MAX_BATCH_SIZE", "25"))


def get_settings() -> Settings:
    settings = Settings()
    settings.plan_output_directory.mkdir(parents=True, exist_ok=True)
    return settings
