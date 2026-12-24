from clean_data import (load_data, standardise_columns, remove_missing_customers,
                        remove_duplicates, split_returns, remove_invalid_values)

df = load_data("online_retail_II.csv")
df = standardise_columns(df)
df = remove_missing_customers(df)
df = remove_duplicates(df)
df, returns_df = split_returns(df)
df = remove_invalid_values(df)

codes = df["stockcode"].astype(str)
removed = df[~codes.str.match(r"^\d{5}")]
print(len(removed))
print(removed["stockcode"].value_counts().head(15))