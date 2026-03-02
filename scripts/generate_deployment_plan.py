from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Generate a batch deployment plan for the proxy factory."
    )
    parser.add_argument("--input", required=True, help="Path to the JSON request file.")
    parser.add_argument(
        "--output", required=True, help="Path to the JSON output report."
    )
    return parser.parse_args()


def load_dependencies():
    root = Path(__file__).resolve().parents[1]
    if str(root) not in sys.path:
        sys.path.insert(0, str(root))

    from app.config import get_settings
    from app.models import BatchPreviewRequest
    from app.service import build_batch_preview

    return get_settings, BatchPreviewRequest, build_batch_preview


def main() -> None:
    args = parse_args()
    get_settings, BatchPreviewRequest, build_batch_preview = load_dependencies()
    settings = get_settings()
    input_path = Path(args.input)
    output_path = Path(args.output)

    with input_path.open("r", encoding="utf-8") as handle:
        request = BatchPreviewRequest.model_validate(json.load(handle))

    plan = build_batch_preview(request, settings.max_batch_size)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    with output_path.open("w", encoding="utf-8") as handle:
        json.dump(plan.model_dump(), handle, indent=2)
        handle.write("\n")

    print(f"Wrote deployment plan to {output_path}")


if __name__ == "__main__":
    main()
