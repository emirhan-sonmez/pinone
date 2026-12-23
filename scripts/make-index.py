#!/usr/bin/env python3
import json
from pathlib import Path


def build_index(sample_data_dir: Path) -> list[dict]:
    parts_dir = sample_data_dir / "parts"
    entries = []
    for part_path in sorted(parts_dir.glob("*.json")):
        part = json.loads(part_path.read_text(encoding="utf-8"))
        aliases = []
        seen_aliases = set()
        for value in part.get("aliases", []):
            if value not in seen_aliases:
                seen_aliases.add(value)
                aliases.append(value)
        markings = []
        seen_markings = set()
        packages = []
        seen_packages = set()
        for variant in part.get("variants", []):
            for orderable in variant.get("orderable", []):
                if orderable not in seen_aliases:
                    seen_aliases.add(orderable)
                    aliases.append(orderable)
            for marking in variant.get("marking", []):
                if marking not in seen_markings:
                    seen_markings.add(marking)
                    markings.append(marking)
            pkg_name = variant["package"]["name"]
            if pkg_name not in seen_packages:
                seen_packages.add(pkg_name)
                packages.append(pkg_name)
        entry = {
            "id": part["id"],
            "name": part["name"],
            "manufacturer": part["manufacturer"],
            "category": part["category"],
            "summary": part["summary"],
            "aliases": aliases,
            "markings": markings,
            "packages": packages,
            "popularity": part.get("popularity", 0),
        }
        status = part.get("provenance", {}).get("status")
        if status is not None:
            entry["status"] = status
        entries.append(entry)
    entries.sort(key=lambda item: (-item["popularity"], item["id"]))
    return entries


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    sample_data_dir = repo_root / "App" / "Resources" / "SampleData"
    entries = build_index(sample_data_dir)
    index_path = sample_data_dir / "index.json"
    index_path.write_text(
        json.dumps(entries, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print(f"Wrote {len(entries)} entries to {index_path}")


if __name__ == "__main__":
    main()
