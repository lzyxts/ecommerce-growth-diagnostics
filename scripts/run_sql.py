"""Run every query in sql/ in order and save each result to outputs/.

    python scripts/run_sql.py --source sample   # synthetic data from make_sample_data.py
    python scripts/run_sql.py --source raw      # Kaggle CSVs in data/raw/
    python scripts/run_sql.py --source raw --only 02_funnel   # re-run one query
    python scripts/run_sql.py --source raw --files 2019-Oct.csv  # load only some CSVs
    python scripts/run_sql.py --source raw --raw-dir /path/to/csvs --db-dir /tmp   # data elsewhere (e.g. Colab)

00_build_events.sql builds the `events` table in a DuckDB file under data/ and is skipped
on later runs unless --rebuild is passed or the table is missing, so iterating on one
analysis query doesn't reload several GB of CSV each time.
"""

import argparse
import glob
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent.parent
SQL_DIR = ROOT / "sql"
SOURCES = {
    "sample": ROOT / "data" / "sample" / "*.csv",
    "raw": ROOT / "data" / "raw" / "*.csv",
}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--source", choices=SOURCES, default="sample")
    parser.add_argument("--rebuild", action="store_true", help="reload the CSVs into the events table")
    parser.add_argument("--only", help="run just the query whose file name starts with this")
    parser.add_argument("--files", help="file name or glob inside the source folder (default: every CSV)")
    parser.add_argument("--raw-dir", type=Path, help="folder holding the Kaggle CSVs (default: data/raw)")
    parser.add_argument("--db-dir", type=Path, help="folder for the DuckDB file (default: data/)")
    args = parser.parse_args()

    source_glob = SOURCES[args.source]
    if args.raw_dir and args.source == "raw":
        source_glob = args.raw_dir.resolve() / "*.csv"
    if args.files:
        source_glob = source_glob.parent / args.files
    if not glob.glob(str(source_glob)):
        hint = "run scripts/make_sample_data.py first" if args.source == "sample" else "see data/README.md"
        raise SystemExit(f"No CSV files match {source_glob} ({hint}).")

    db_path = (args.db_dir.resolve() if args.db_dir else ROOT / "data") / f"{args.source}.duckdb"
    out_dir = ROOT / "outputs" if args.source == "raw" else ROOT / "outputs" / "sample"
    out_dir.mkdir(parents=True, exist_ok=True)

    if args.rebuild:
        # Start from an empty file: dropping old tables doesn't give disk space back to the OS.
        for p in (db_path, db_path.with_name(db_path.name + ".wal")):
            p.unlink(missing_ok=True)
    con = duckdb.connect(str(db_path))
    # Leave room for the OS (an over-committed laptop swaps to disk), and let DISTINCT
    # skip keeping row order, which cuts its memory use a lot.
    con.execute("SET memory_limit = '8GB'")
    con.execute("SET preserve_insertion_order = false")
    has_events = con.execute(
        "SELECT count(*) FROM information_schema.tables WHERE table_name = 'weeks'"
    ).fetchone()[0]

    for sql_file in sorted(SQL_DIR.glob("*.sql")):
        name = sql_file.stem
        is_build = name.startswith("00_")
        if args.only and not name.startswith(args.only) and not (is_build and not has_events):
            continue
        if is_build and has_events and not args.rebuild:
            print(f"-- {name}: events table exists, skipping (use --rebuild to reload)")
            continue

        sql = sql_file.read_text().replace("{source_glob}", str(source_glob))
        print(f"-- {name}")
        if is_build:
            con.execute(sql)
            has_events = True
            rows = con.execute("SELECT count(*) FROM events").fetchone()[0]
            print(f"   events table: {rows:,} rows")
            continue

        df = con.execute(sql).df()
        df.to_csv(out_dir / f"{name}.csv", index=False)
        print(df.head(12).to_string(index=False))
        print(f"   -> {(out_dir / f'{name}.csv').relative_to(ROOT)} ({len(df)} rows)\n")

    con.close()


if __name__ == "__main__":
    main()
