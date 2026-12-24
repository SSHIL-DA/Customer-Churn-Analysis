import os

import pandas as pd
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL

USER = "root"
PASSWORD = os.environ.get("MYSQL_PASSWORD", "1111$%#22XWGO&&&1000")
HOST = "localhost"
PORT = 3306
DB = "retail"

# URL.create handles special characters in the password ($ % # & @ ...) safely
url = URL.create(
    "mysql+mysqlconnector",
    username=USER,
    password=PASSWORD,
    host=HOST,
    port=PORT,
    database=DB,
)
engine = create_engine(url)

# Step 1: test the login first, so a wrong password gives a clear message
try:
    with engine.connect() as conn:
        conn.execute(text("SELECT 1"))
    print("Connected to MySQL OK")
except Exception as e:
    print("Could not connect to MySQL.")
    print("Check: username, password, port, and that the database exists.")
    print("Details:", str(e).splitlines()[0])
    raise SystemExit(1)

# Step 2: load the files (parse_dates makes invoicedate a real DATETIME column)
sales = pd.read_csv("output/cleaned_sales.csv", parse_dates=["invoicedate"])
returns = pd.read_csv("output/returns.csv", parse_dates=["invoicedate"])

# chunksize loads the rows in batches of 10,000, which is faster and safer
sales.to_sql("sales", engine, if_exists="replace", index=False, chunksize=10000)
print("sales rows loaded:", len(sales))

returns.to_sql("returns", engine, if_exists="replace", index=False, chunksize=10000)
print("returns rows loaded:", len(returns))
