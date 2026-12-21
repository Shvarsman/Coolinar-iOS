#!/usr/bin/env python3
"""
Batch-generates all missing product icons from docs/icon_prompts.csv using Google Gemini / Imagen API
and imports them directly into Coolinar/Coolinar/Assets.xcassets/Products/<icon_key>.imageset/.

Requirements:
  export GEMINI_API_KEY="your_api_key"
  pip install google-genai

Usage:
  python3 scripts/batch_generate_icons.py
  python3 scripts/batch_generate_icons.py --category "Фрукты"
"""
import argparse
import csv
import os
import sys
import tempfile

from import_icons_to_xcassets import ASSETS_DIR, import_icon


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--category", help="Optional Russian category filter from seed_products.csv")
    parser.add_argument("--limit", type=int, default=0, help="Optional max number of icons to generate")
    args = parser.parse_args()

    api_key = os.environ.get("GEMINI_API_KEY")
    if not api_key:
        print("Error: set GEMINI_API_KEY environment variable first.", file=sys.stderr)
        sys.exit(1)

    try:
        from google import genai
        from google.genai import types
    except ImportError:
        print("Error: run `pip install google-genai` first.", file=sys.stderr)
        sys.exit(1)

    client = genai.Client(api_key=api_key)
    generated = 0

    with open("docs/icon_prompts.csv", "r", encoding="utf-8") as f:
        reader = csv.DictReader(f, delimiter=";")
        for row in reader:
            if args.category and row["category"] != args.category:
                continue
            icon_key = row["icon_key"]
            target_png = os.path.join(ASSETS_DIR, f"{icon_key}.imageset", f"{icon_key}.png")
            if os.path.exists(target_png):
                continue

            print(f"Generating {icon_key} ({row['product_ru']})...")
            result = client.models.generate_images(
                model="imagen-3.0-generate-002",
                prompt=row["prompt"],
                config=types.GenerateImagesConfig(
                    number_of_images=1,
                    aspect_ratio="1:1",
                    output_mime_type="image/png",
                ),
            )
            image_bytes = result.generated_images[0].image.image_bytes
            with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tmp:
                tmp.write(image_bytes)
                tmp_path = tmp.name
            try:
                import_icon(icon_key, tmp_path)
            finally:
                os.remove(tmp_path)

            generated += 1
            if args.limit and generated >= args.limit:
                break

    print(f"Done. Generated {generated} new icons.")


if __name__ == "__main__":
    main()
