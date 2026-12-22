import csv
from contextlib import ExitStack
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIRECTORY = ROOT / "data"
ASSET_DIRECTORY = ROOT / "assets" / "data"
OUTPUTS = {
    "DAY": "line2_DAY.csv",
    "SAT": "line2_SAT.csv",
    "END": "line2_END.csv",
    "": "line2_BLANK.csv",
}


def main():
    sources = list(SOURCE_DIRECTORY.glob("*.csv"))
    if len(sources) != 1:
        raise RuntimeError(
            f"Expected exactly one source CSV in {SOURCE_DIRECTORY}, found {len(sources)}"
        )

    ASSET_DIRECTORY.mkdir(parents=True, exist_ok=True)
    counts = {tag: 0 for tag in OUTPUTS}

    with sources[0].open(encoding="utf-8-sig", newline="") as source:
        reader = csv.DictReader(source)
        if not reader.fieldnames or "LINE" not in reader.fieldnames:
            raise RuntimeError("The source CSV is missing its expected header.")

        with ExitStack() as stack:
            writers = {}
            for tag, filename in OUTPUTS.items():
                output = stack.enter_context(
                    (ASSET_DIRECTORY / filename).open(
                        "w", encoding="utf-8", newline=""
                    )
                )
                writer = csv.writer(output, lineterminator="\n")
                writer.writerow(reader.fieldnames)
                writers[tag] = writer

            for source_row, row in enumerate(reader, start=2):
                if None in row or any(value is None for value in row.values()):
                    raise RuntimeError(f"Malformed source CSV row {source_row}.")
                if row["LINE"] != "2":
                    continue
                week_tag = row["WEEKTAG"]
                if week_tag not in OUTPUTS:
                    raise RuntimeError(
                        f"Unknown Line 2 WEEKTAG {week_tag!r} on row {source_row}."
                    )
                writers[week_tag].writerow(
                    [row[field] for field in reader.fieldnames]
                )
                counts[week_tag] += 1

    if any(count == 0 for count in counts.values()):
        raise RuntimeError(f"A Line 2 service category had no records: {counts}")

    for tag, filename in OUTPUTS.items():
        path = ASSET_DIRECTORY / filename
        print(f"{tag or '<blank>'}: {counts[tag]} records, {path.stat().st_size} bytes")


if __name__ == "__main__":
    main()
