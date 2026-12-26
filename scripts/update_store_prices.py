#!/usr/bin/env python3
"""
Локальный скрипт обновления справочника цен магазинов Беларуси для Coolinar (CLNR-19).

Работает только на стандартной библиотеке Python 3 (без обязательных pip-зависимостей).
Генерирует детерминированные UUID идентично `CatalogSeeder.deterministicUUID` (SHA-256 / RFC 4122).

Примеры запуска:
  python3 scripts/update_store_prices.py --dry-run --seed-baseline
  python3 scripts/update_store_prices.py --dry-run --stores edostavka,green --limit 20
  SUPABASE_URL=https://xxx.supabase.co SUPABASE_SERVICE_ROLE_KEY=... \
    python3 scripts/update_store_prices.py --stores edostavka,green,sosedi,gippo
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import os
import re
import statistics
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Sequence, Tuple

ROOT_DIR = Path(__file__).resolve().parent.parent
SEED_CSV_PATH = ROOT_DIR / "Coolinar" / "Coolinar" / "Resources" / "seed_products.csv"

STORE_IDS: Dict[str, str] = {
    "edostavka": "50000000-0000-4000-8000-000000000001",
    "green": "50000000-0000-4000-8000-000000000002",
    "sosedi": "50000000-0000-4000-8000-000000000003",
    "gippo": "50000000-0000-4000-8000-000000000004",
    "korona": "50000000-0000-4000-8000-000000000005",
    "santa": "50000000-0000-4000-8000-000000000006",
    "hit": "50000000-0000-4000-8000-000000000007",
    "evroopt": "50000000-0000-4000-8000-000000000008",
    "kopeechka": "50000000-0000-4000-8000-000000000009",
    "groshyk": "50000000-0000-4000-8000-000000000010",
    "svetofor": "50000000-0000-4000-8000-000000000011",
    "seven_fridays": "50000000-0000-4000-8000-000000000012",
    "mayak": "50000000-0000-4000-8000-000000000013",
    "dobronom": "50000000-0000-4000-8000-000000000014",
    "belmarket": "50000000-0000-4000-8000-000000000015",
    "almi": "50000000-0000-4000-8000-000000000016",
    "prostore": "50000000-0000-4000-8000-000000000017",
    "martinn": "50000000-0000-4000-8000-000000000018",
}

DEFAULT_SCRAPER_STORES = ("edostavka", "green", "sosedi", "gippo")
USER_AGENT = (
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
    "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
)


def deterministic_uuid(key: str) -> str:
    """Точная копия Swift `CatalogSeeder.deterministicUUID(for:)`."""
    digest = bytearray(hashlib.sha256(key.encode("utf-8")).digest()[:16])
    digest[6] = (digest[6] & 0x0F) | 0x40
    digest[8] = (digest[8] & 0x3F) | 0x80
    return str(uuid.UUID(bytes=bytes(digest)))


@dataclass(frozen=True)
class SeedProduct:
    product_id: str
    name_ru: str
    name_en: str
    category: str
    base_unit: str  # "g", "ml", "pcs"


@dataclass(frozen=True)
class OfferSample:
    sku_name: str
    pack_price_byn: float
    pack_qty_base: float
    is_promo: bool = False

    @property
    def price_per_base_unit(self) -> float:
        return self.pack_price_byn / self.pack_qty_base


def load_seed_products(csv_path: Path = SEED_CSV_PATH) -> List[SeedProduct]:
    products: List[SeedProduct] = []
    with csv_path.open("r", encoding="utf-8") as fh:
        reader = csv.reader(fh, delimiter=";")
        header = next(reader, None)
        if header is None:
            return products
        for row in reader:
            if len(row) < 7:
                continue
            name_ru = row[0].strip()
            category = row[1].strip()
            unit_raw = row[2].strip().lower()
            name_en = row[6].strip()
            if not name_en:
                continue
            if unit_raw == "г":
                base_unit = "g"
            elif unit_raw == "мл":
                base_unit = "ml"
            else:
                base_unit = "pcs"
            products.append(
                SeedProduct(
                    product_id=deterministic_uuid(f"seed:{name_en.lower()}"),
                    name_ru=name_ru,
                    name_en=name_en,
                    category=category,
                    base_unit=base_unit,
                )
            )
    return products


PACK_PATTERNS: Sequence[Tuple[re.Pattern[str], str, float]] = (
    (re.compile(r"(\d+(?:[.,]\d+)?)\s*(?:кг|kg)\b", re.IGNORECASE), "g", 1000.0),
    (re.compile(r"(\d+(?:[.,]\d+)?)\s*(?:г|гр|g)\b", re.IGNORECASE), "g", 1.0),
    (re.compile(r"(\d+(?:[.,]\d+)?)\s*(?:л|l)\b", re.IGNORECASE), "ml", 1000.0),
    (re.compile(r"(\d+(?:[.,]\d+)?)\s*(?:мл|ml)\b", re.IGNORECASE), "ml", 1.0),
    (re.compile(r"(\d+)\s*(?:шт|pcs)\b", re.IGNORECASE), "pcs", 1.0),
)


def parse_pack_size_in_base(title: str, expected_base_unit: str) -> Optional[float]:
    for pattern, unit, multiplier in PACK_PATTERNS:
        if unit != expected_base_unit:
            continue
        match = pattern.search(title)
        if match:
            raw_val = match.group(1).replace(",", ".")
            try:
                value = float(raw_val) * multiplier
                if value > 0:
                    return value
            except ValueError:
                continue
    return None


VARIANT_RULES: Dict[str, Sequence[Tuple[str, re.Pattern[str]]]] = {
    "cow's milk": (
        ("lactose_free", re.compile(r"безлактоз", re.IGNORECASE)),
        ("1.5", re.compile(r"\b1[.,]5\s*%", re.IGNORECASE)),
        ("2.5", re.compile(r"\b2[.,]5\s*%", re.IGNORECASE)),
        ("3.2", re.compile(r"\b3[.,]2\s*%", re.IGNORECASE)),
    ),
    "cottage cheese": (
        ("0", re.compile(r"\b(?:0|обезжир)", re.IGNORECASE)),
        ("5", re.compile(r"\b5(?:[.,]0)?\s*%", re.IGNORECASE)),
        ("9", re.compile(r"\b9(?:[.,]0)?\s*%", re.IGNORECASE)),
    ),
    "sour cream": (
        ("10", re.compile(r"\b10\s*%", re.IGNORECASE)),
        ("15", re.compile(r"\b15\s*%", re.IGNORECASE)),
        ("20", re.compile(r"\b20\s*%", re.IGNORECASE)),
    ),
    "kefir": (
        ("1", re.compile(r"\b1(?:[.,]0)?\s*%", re.IGNORECASE)),
        ("2.5", re.compile(r"\b2[.,]5\s*%", re.IGNORECASE)),
        ("3.2", re.compile(r"\b3[.,]2\s*%", re.IGNORECASE)),
    ),
    "cream": (
        ("10", re.compile(r"\b10\s*%", re.IGNORECASE)),
        ("20", re.compile(r"\b20\s*%", re.IGNORECASE)),
        ("33", re.compile(r"\b33\s*%", re.IGNORECASE)),
    ),
}


def detect_variant_key(product_en: str, sku_title: str) -> Optional[str]:
    rules = VARIANT_RULES.get(product_en.lower())
    if not rules:
        return None
    for variant_key, pattern in rules:
        if pattern.search(sku_title):
            return variant_key
    return None


def representative_price(samples: Sequence[OfferSample]) -> OfferSample:
    """Выбирает 25-й перцентиль (ближе к бюджетному выбору) среди валидных предложений."""
    sorted_samples = sorted(samples, key=lambda s: s.price_per_base_unit)
    if len(sorted_samples) == 1:
        return sorted_samples[0]
    if len(sorted_samples) == 2:
        return sorted_samples[0]
    # 25-й перцентиль по индексу
    idx = max(0, min(len(sorted_samples) - 1, int(round((len(sorted_samples) - 1) * 0.25))))
    return sorted_samples[idx]


def http_get_text(url: str, timeout: float = 12.0) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept-Language": "ru-RU,ru;q=0.9"})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read().decode("utf-8", errors="replace")


def parse_price_value(raw: str) -> Optional[float]:
    cleaned = raw.replace("\xa0", " ").replace(",", ".")
    match = re.search(r"(\d+(?:\.\d{1,2})?)", cleaned)
    if not match:
        return None
    try:
        value = float(match.group(1))
        return value if value > 0 else None
    except ValueError:
        return None


def scrape_generic_html_offers(url: str, product: SeedProduct, limit: int = 8) -> List[OfferSample]:
    """
    Устойчивый базовый парсер JSON-LD / микроразметки и текстовых карточек.
    В случае изменения вёрстки сайта возвращает пустой список без падения скрипта.
    """
    html = http_get_text(url)
    offers: List[OfferSample] = []

    for ld_match in re.finditer(
        r'<script[^>]+type=["\']application/ld\+json["\'][^>]*>(.*?)</script>',
        html,
        re.IGNORECASE | re.DOTALL,
    ):
        try:
            payload = json.loads(ld_match.group(1).strip())
        except json.JSONDecodeError:
            continue
        nodes = payload if isinstance(payload, list) else [payload]
        for node in nodes:
            if not isinstance(node, dict):
                continue
            items = node.get("itemListElement") if isinstance(node.get("itemListElement"), list) else [node]
            for raw_item in items:
                item = raw_item.get("item", raw_item) if isinstance(raw_item, dict) else None
                if not isinstance(item, dict):
                    continue
                title = str(item.get("name") or "").strip()
                offer_obj = item.get("offers")
                if isinstance(offer_obj, list) and offer_obj:
                    offer_obj = offer_obj[0]
                if not isinstance(offer_obj, dict) or not title:
                    continue
                price_val = parse_price_value(str(offer_obj.get("price") or ""))
                pack_qty = parse_pack_size_in_base(title, product.base_unit)
                if price_val and pack_qty:
                    offers.append(OfferSample(sku_name=title, pack_price_byn=price_val, pack_qty_base=pack_qty))
                if len(offers) >= limit:
                    return offers
    return offers


def fetch_store_offers(store_slug: str, product: SeedProduct) -> List[OfferSample]:
    query = urllib.parse.quote(product.name_ru)
    urls = {
        "edostavka": f"https://edostavka.by/search?query={query}",
        "green": f"https://green-dostavka.by/search/?q={query}",
        "sosedi": f"https://sosedi-dostavka.by/search/?q={query}",
        "gippo": f"https://gippo-market.by/search/?q={query}",
    }
    url = urls.get(store_slug)
    if not url:
        return []
    try:
        return scrape_generic_html_offers(url, product)
    except (urllib.error.URLError, TimeoutError, OSError) as exc:
        print(f"  [warn] {store_slug} · {product.name_ru}: {exc}", file=sys.stderr)
        return []


def build_price_row(
    store_slug: str,
    product: SeedProduct,
    variant_key: Optional[str],
    sample: OfferSample,
    source: str,
    now_iso: str,
) -> Dict[str, object]:
    variant_id = (
        deterministic_uuid(f"seed-variant:{product.name_en.lower()}:{variant_key}")
        if variant_key
        else None
    )
    row_id = deterministic_uuid(
        f"seed-price:{store_slug}:{product.name_en.lower()}:{variant_key or 'base'}"
    )
    return {
        "id": row_id,
        "household_id": None,
        "store_id": STORE_IDS[store_slug],
        "product_id": product.product_id,
        "variant_id": variant_id,
        "price_per_base_unit": round(sample.price_per_base_unit, 6),
        "sample_sku_name": sample.sku_name,
        "sample_pack_price": round(sample.pack_price_byn, 2),
        "sample_pack_qty_base": round(sample.pack_qty_base, 3),
        "is_promo": sample.is_promo,
        "source": source,
        "fetched_at": now_iso,
        "updated_at": now_iso,
    }


def build_baseline_rows(products_by_en: Dict[str, SeedProduct], now_iso: str) -> List[Dict[str, object]]:
    """Зеркало стартовых базовых цен РБ из `CatalogSeeder.swift` для быстрой загрузки в Supabase."""
    specs: List[Tuple[str, Optional[str], Dict[str, float]]] = [
        ("Cow's milk", "1.5", {"hit": 1.99, "edostavka": 2.09, "sosedi": 2.15, "gippo": 2.19, "green": 2.39}),
        ("Cow's milk", "2.5", {"hit": 2.19, "edostavka": 2.29, "sosedi": 2.35, "gippo": 2.39, "green": 2.65}),
        ("Cow's milk", "3.2", {"hit": 2.39, "edostavka": 2.49, "sosedi": 2.59, "gippo": 2.55, "green": 2.89}),
        ("Cow's milk", "lactose_free", {"edostavka": 4.49, "gippo": 4.59, "sosedi": 4.69, "green": 4.99}),
        ("Cottage cheese", "5", {"hit": 9.90, "edostavka": 10.45, "sosedi": 10.80, "gippo": 10.60, "green": 11.90}),
        ("Cottage cheese", "9", {"hit": 10.90, "edostavka": 11.40, "sosedi": 11.80, "gippo": 11.65, "green": 12.90}),
        ("Sour cream", "15", {"hit": 6.80, "edostavka": 7.15, "sosedi": 7.40, "gippo": 7.25, "green": 7.90}),
        ("Sour cream", "20", {"hit": 7.40, "edostavka": 7.80, "sosedi": 8.05, "gippo": 7.95, "green": 8.60}),
        ("Kefir", "2.5", {"hit": 1.95, "edostavka": 2.09, "sosedi": 2.19, "gippo": 2.15, "green": 2.39}),
        ("Chicken breast fillet", None, {"hit": 13.49, "edostavka": 13.99, "sosedi": 14.49, "gippo": 14.29, "green": 15.99}),
        ("Chicken egg", None, {"hit": 0.35, "edostavka": 0.37, "sosedi": 0.39, "gippo": 0.38, "green": 0.43}),
        ("Apple", None, {"hit": 3.49, "edostavka": 3.79, "sosedi": 3.99, "gippo": 3.89, "green": 4.59}),
        ("Banana", None, {"hit": 4.99, "edostavka": 5.29, "sosedi": 5.49, "gippo": 5.39, "green": 5.99}),
        ("Potato", None, {"hit": 1.29, "edostavka": 1.39, "sosedi": 1.49, "gippo": 1.45, "green": 1.79}),
        ("Carrot", None, {"hit": 1.35, "edostavka": 1.49, "sosedi": 1.59, "gippo": 1.55, "green": 1.89}),
        ("Tomato", None, {"hit": 6.49, "edostavka": 6.99, "sosedi": 7.29, "gippo": 7.19, "green": 8.49}),
        ("Cucumber", None, {"hit": 5.49, "edostavka": 5.99, "sosedi": 6.29, "gippo": 6.19, "green": 7.19}),
        ("White bread", None, {"hit": 1.79, "edostavka": 1.89, "sosedi": 1.99, "gippo": 1.95, "green": 2.29}),
        ("Buckwheat", None, {"hit": 2.69, "edostavka": 2.89, "sosedi": 3.09, "gippo": 2.99, "green": 3.49}),
        ("Long-grain rice", None, {"hit": 3.59, "edostavka": 3.89, "sosedi": 4.09, "gippo": 3.99, "green": 4.59}),
        ("Macaroni", None, {"hit": 2.79, "edostavka": 2.99, "sosedi": 3.19, "gippo": 3.09, "green": 3.69}),
        ("White sugar", None, {"hit": 2.55, "edostavka": 2.61, "sosedi": 2.65, "gippo": 2.63, "green": 2.75}),
    ]

    rows: List[Dict[str, object]] = []
    for product_en, variant_key, store_prices in specs:
        product = products_by_en.get(product_en.lower())
        if not product:
            continue
        factor = 1.0 if product.base_unit == "pcs" else 1000.0
        for slug, standard_price in store_prices.items():
            sample = OfferSample(
                sku_name=f"{product.name_ru}" + (f" ({variant_key})" if variant_key else ""),
                pack_price_byn=standard_price,
                pack_qty_base=factor,
            )
            rows.append(build_price_row(slug, product, variant_key, sample, source="seed", now_iso=now_iso))
    return rows


def upsert_to_supabase(rows: Sequence[Dict[str, object]], supabase_url: str, service_role_key: str) -> None:
    if not rows:
        print("Нет строк для загрузки в Supabase.")
        return
    endpoint = supabase_url.rstrip("/") + "/rest/v1/store_product_prices?on_conflict=id"
    data = json.dumps(list(rows)).encode("utf-8")
    req = urllib.request.Request(
        endpoint,
        data=data,
        method="POST",
        headers={
            "Content-Type": "application/json",
            "apikey": service_role_key,
            "Authorization": f"Bearer {service_role_key}",
            "Prefer": "resolution=merge-duplicates,return=minimal",
        },
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        if resp.status not in (200, 201, 204):
            raise RuntimeError(f"Supabase returned HTTP {resp.status}")
    print(f"Успешно загружено строк: {len(rows)}")


def main(argv: Optional[Iterable[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Обновление справочника цен магазинов РБ для Coolinar")
    parser.add_argument(
        "--stores",
        default=",".join(DEFAULT_SCRAPER_STORES),
        help="Список slug магазинов через запятую (по умолчанию: edostavka,green,sosedi,gippo)",
    )
    parser.add_argument("--limit", type=int, default=30, help="Максимум продуктов для онлайн-сбора")
    parser.add_argument("--delay", type=float, default=1.2, help="Пауза между HTTP-запросами (сек)")
    parser.add_argument("--seed-baseline", action="store_true", help="Использовать стартовые базовые цены без HTTP")
    parser.add_argument("--dry-run", action="store_true", help="Не отправлять данные в Supabase, только печать")
    args = parser.parse_args(list(argv) if argv is not None else None)

    selected_stores = [s.strip() for s in args.stores.split(",") if s.strip() in STORE_IDS]
    if not selected_stores:
        print("Не указано ни одного поддерживаемого магазина.", file=sys.stderr)
        return 1

    products = load_seed_products()
    products_by_en = {p.name_en.lower(): p for p in products}
    now_iso = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")

    rows: List[Dict[str, object]] = []
    if args.seed_baseline:
        rows = build_baseline_rows(products_by_en, now_iso)
    else:
        for product in products[: max(1, args.limit)]:
            for slug in selected_stores:
                samples = fetch_store_offers(slug, product)
                if samples:
                    grouped: Dict[Optional[str], List[OfferSample]] = {}
                    for sample in samples:
                        vkey = detect_variant_key(product.name_en, sample.sku_name)
                        grouped.setdefault(vkey, []).append(sample)
                    for vkey, bucket in grouped.items():
                        chosen = representative_price(bucket)
                        rows.append(
                            build_price_row(slug, product, vkey, chosen, source="scraper", now_iso=now_iso)
                        )
                time.sleep(max(0.0, args.delay))

    if rows:
        prices_preview = [float(r["price_per_base_unit"]) for r in rows]
        print(
            f"Подготовлено {len(rows)} цен для {len(set(r['store_id'] for r in rows))} магазинов "
            f"(медиана баз. ед.: {statistics.median(prices_preview):.5f} BYN)."
        )
        for sample_row in rows[:8]:
            print(
                f"  - {sample_row['sample_sku_name']} | "
                f"{sample_row['sample_pack_price']} BYN / {sample_row['sample_pack_qty_base']} -> "
                f"{sample_row['price_per_base_unit']} BYN/base"
            )
    else:
        print("Не удалось собрать ни одной цены.")

    if args.dry_run:
        return 0

    supabase_url = os.environ.get("SUPABASE_URL", "").strip()
    service_role_key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
    if not supabase_url or not service_role_key:
        print(
            "Задайте SUPABASE_URL и SUPABASE_SERVICE_ROLE_KEY для загрузки (или используйте --dry-run).",
            file=sys.stderr,
        )
        return 1

    upsert_to_supabase(rows, supabase_url, service_role_key)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
