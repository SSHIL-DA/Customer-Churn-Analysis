"""
clean_data_complete.py - Full cleaning pipeline for Online Retail II.

Run:
    python clean_data_complete.py --config config.yaml

Outputs (inside output_dir from config.yaml):
    cleaned_sales.csv     valid purchases only
    returns.csv           cancelled invoices (kept separately, not deleted)
    cleaning_report.csv   rows before/after for every step
"""

import argparse
from pathlib import Path
import yaml
import pandas as pd


def load_config(path):
    with open(path) as f:
        return yaml.safe_load(f)


def get_setting(config, key):
    """Read one setting from the config dict, such as "rules.min_quantity".

    A missing key stops the run with an error that names the key, instead of a
    bare KeyError that only shows the last part of the name.
    """
    value = config
    for part in key.split("."):
        if not isinstance(value, dict) or part not in value:
            raise KeyError(f'Missing config key "{key}". Add it to the config file.')
        value = value[part]
    return value


def load_data(path):
    """Load CSV or Excel. For Excel, join all sheets into one table."""
    path = Path(path)
    if path.suffix.lower() in (".xlsx", ".xls"):
        sheets = pd.read_excel(path, sheet_name=None)
        return pd.concat(sheets.values(), ignore_index=True)
    try:
        return pd.read_csv(path)
    except UnicodeDecodeError:
        return pd.read_csv(path, encoding="ISO-8859-1")


def standardise_columns(df, required_columns):
    """strip spaces, lowercase, spaces -> underscores."""
    new_names = []
    for c in df.columns:
        new_names.append(c.strip().lower().replace(" ", "_"))
    df.columns = new_names

    # Stop early with a clear message if a column we need is missing
    missing = [c for c in required_columns if c not in df.columns]
    if missing:
        raise ValueError(f"Missing columns: {missing}. Found: {list(df.columns)}")
    return df


def profile_data(df):
    """Quick health check (for exploring, not part of the cleaning)."""
    print("Rows, columns:", df.shape)
    print("\nMissing values:\n", df.isnull().sum())
    print("\nDuplicate rows:", df.duplicated().sum())
    # Every numeric column, so this also works on a dataset without "quantity"
    print("\nNumbers summary:\n", df.select_dtypes("number").describe())


def remove_missing_customers(df, customer_column):
    """No customer ID = we cannot track the customer, so churn analysis is impossible."""
    df = df.dropna(subset=[customer_column])
    return df


def remove_duplicates(df):
    """Remove rows that are identical in every column."""
    df = df.drop_duplicates()
    return df


def split_returns(df, cancelled_prefix):
    """Cancelled invoices start with 'C'. Keep them in a separate table."""
    is_cancelled = df["invoice"].astype(str).str.startswith(cancelled_prefix)
    returns_df = df[is_cancelled]
    sales_df = df[~is_cancelled]
    return sales_df, returns_df


def remove_invalid_values(df, min_quantity, min_price):
    """Keep only rows where quantity and price are both above the config minimums.

    Both columns are turned into real numbers first. If a column arrives as
    text, comparing it with a number either crashes or matches nothing, and
    either way the filter silently stops doing its job.
    """
    quantity = pd.to_numeric(df["quantity"], errors="coerce")
    price = pd.to_numeric(df["price"], errors="coerce")
    keep = (quantity > min_quantity) & (price > min_price)
    # A value that could not be read as a number is NaN, so the row goes too
    return df[keep.fillna(False)]


def remove_non_products(df, product_code_pattern):
    """Real products have stock codes starting with 5 digits (e.g. 85123A).
    Codes like POST, M, BANK CHARGES are services or manual entries, not products."""
    codes = df["stockcode"].astype(str)
    df = df[codes.str.match(product_code_pattern)]
    return df


def fix_data_types(df):
    """Correct types, tidy text, and add the revenue column."""
    df = df.copy()

    # Int64 keeps a missing customer_id missing instead of crashing or rounding
    df["customer_id"] = df["customer_id"].astype("Int64")
    df["invoice"] = df["invoice"].astype(str)
    df["stockcode"] = df["stockcode"].astype(str).str.upper().str.strip()

    # astype("string") keeps a real missing value as <NA>. astype(str) turns it
    # into the text "nan", and then the column says every row has a description.
    description = df["description"].astype("string").str.strip().str.upper()
    df["description"] = description.replace({"": pd.NA, "NAN": pd.NA})

    country = df["country"].astype("string").str.strip()
    df["country"] = country.replace({"": pd.NA, "NAN": pd.NA})

    # Numbers again here, so the returns table also holds numbers, not text
    df["quantity"] = pd.to_numeric(df["quantity"], errors="coerce")
    df["price"] = pd.to_numeric(df["price"], errors="coerce")

    df["invoicedate"] = pd.to_datetime(df["invoicedate"])
    df["revenue"] = (df["quantity"] * df["price"]).round(2)
    return df


def clean_data(df, customer_column, cancelled_prefix, product_code_pattern,
               min_quantity, min_price):
    """Run every step in order and record how many rows each step changed."""
    raw_rows = len(df)
    report = []
    deleted_total = 0

    def record(step, before, after, note="", deleted=True):
        nonlocal deleted_total
        if deleted:
            deleted_total += before - after
        report.append({
            "step": step,
            "rows_before": before,
            "rows_after": after,
            "rows_removed": before - after,
            "pct_of_raw": round((before - after) / raw_rows * 100, 2),
            "note": note,
        })

    n = len(df)
    df = remove_missing_customers(df, customer_column)
    record("Remove missing customer_id", n, len(df))

    n = len(df)
    df = remove_duplicates(df)
    record("Remove exact duplicates", n, len(df))

    # These rows are moved, not deleted, so they are not counted as removed
    n = len(df)
    sales_df, returns_df = split_returns(df, cancelled_prefix)
    record("Split out cancelled invoices", n, len(sales_df),
           f"{len(returns_df)} rows moved to returns.csv, not deleted",
           deleted=False)

    n = len(sales_df)
    sales_df = remove_invalid_values(sales_df, min_quantity, min_price)
    record(f"Remove quantity <= {min_quantity} or price <= {min_price} (sales)",
           n, len(sales_df))

    n = len(sales_df)
    sales_df = remove_non_products(sales_df, product_code_pattern)
    record("Remove non-product stock codes (sales)", n, len(sales_df))

    # Same rule on returns, so POST, M, BANK CHARGES do not reach returns.csv.
    # The quantity > 0 rule is not repeated here: a return has a negative
    # quantity by definition, so that filter would delete every return.
    n = len(returns_df)
    returns_df = remove_non_products(returns_df, product_code_pattern)
    record("Remove non-product stock codes (returns)", n, len(returns_df),
           "same rule as sales")

    sales_df = fix_data_types(sales_df)
    returns_df = fix_data_types(returns_df)

    report_df = pd.DataFrame(report)

    # Safety check: every raw row must be accounted for, either kept in one of
    # the two tables or counted as removed. A plain raise, because an assert
    # disappears when the script runs with python -O.
    accounted = len(sales_df) + len(returns_df) + deleted_total
    if raw_rows != accounted:
        raise RuntimeError(
            f"Row count mismatch: raw={raw_rows}, accounted={accounted} "
            f"(sales={len(sales_df)}, returns={len(returns_df)}, "
            f"removed={deleted_total})"
        )

    return sales_df.reset_index(drop=True), returns_df.reset_index(drop=True), report_df


def save_outputs(sales_df, returns_df, report_df, outdir, output_files):
    outdir = Path(outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    sales_df.to_csv(outdir / output_files["sales"], index=False)
    returns_df.to_csv(outdir / output_files["returns"], index=False)
    report_df.to_csv(outdir / output_files["report"], index=False)


def main():
    parser = argparse.ArgumentParser(description="Clean the Online Retail II dataset")
    parser.add_argument("--config", default="config.yaml", help="Path to the settings file")
    parser.add_argument("--profile", action="store_true", help="Print a data health check first")
    args = parser.parse_args()

    # Read the config once, here. Every function below gets its values as
    # arguments, so nothing depends on a global.
    config = load_config(args.config)
    input_file = get_setting(config, "input_file")
    outdir = get_setting(config, "output_dir")
    required_columns = get_setting(config, "required_columns")
    output_files = get_setting(config, "output_files")
    for name in ("sales", "returns", "report"):
        if name not in output_files:
            raise KeyError(f'Missing config key "output_files.{name}". Add it to the config file.')
    customer_column = get_setting(config, "rules.customer_column")
    cancelled_prefix = get_setting(config, "rules.cancelled_invoice_prefix")
    product_code_pattern = get_setting(config, "rules.product_code_pattern")
    min_quantity = get_setting(config, "rules.min_quantity")
    min_price = get_setting(config, "rules.min_price")

    df = load_data(input_file)
    raw_rows = len(df)
    df = standardise_columns(df, required_columns)

    if args.profile:
        profile_data(df)

    sales_df, returns_df, report_df = clean_data(
        df,
        customer_column=customer_column,
        cancelled_prefix=cancelled_prefix,
        product_code_pattern=product_code_pattern,
        min_quantity=min_quantity,
        min_price=min_price,
    )
    save_outputs(sales_df, returns_df, report_df, outdir, output_files)

    print("\n=== Cleaning report ===")
    print(report_df[["step", "rows_before", "rows_after", "rows_removed", "pct_of_raw"]]
          .to_string(index=False))
    print(f"\nRaw rows:      {raw_rows:,}")
    print(f"Clean sales:   {len(sales_df):,}")
    print(f"Returns:       {len(returns_df):,}")
    print(f"Customers:     {sales_df['customer_id'].nunique():,}")
    print(f"Date range:    {sales_df['invoicedate'].min().date()} to {sales_df['invoicedate'].max().date()}")
    print(f"\nSaved files in: {outdir}")


if __name__ == "__main__":
    main()
