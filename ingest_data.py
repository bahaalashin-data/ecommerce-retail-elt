import os
import pandas as pd
from dotenv import load_dotenv
from sqlalchemy import create_engine, text
from urllib.parse import quote_plus

# 1. Load secrets from the .env file (including KAGGLE_API_TOKEN)
load_dotenv()

# 2. Download data from Kaggle and extract it automatically into the data/ folder
print("1. Downloading dataset from Kaggle...")
from kaggle.api.kaggle_api_extended import KaggleApi
api = KaggleApi()
api.authenticate()
api.dataset_download_files("mashlyn/online-retail-ii-uci", path="data", unzip=True)
print("Download complete!")

# 3. Read the CSV file and clean the column names
print("2. Reading and cleaning column names...")
df = pd.read_csv("data/online_retail_II.csv")
df.columns = [c.strip().lower().replace(" ", "_") for c in df.columns]
print(f"Total rows loaded: {len(df):,}")

# 4. Configure the Supabase connection
user = os.getenv("DB_USER")
password = quote_plus(os.getenv("DB_PASSWORD")) # Encode the password to handle special characters safely
host = os.getenv("DB_HOST")
port = os.getenv("DB_PORT")
dbname = os.getenv("DB_NAME")

db_url = f"postgresql://{user}:{password}@{host}:{port}/{dbname}"
engine = create_engine(db_url)

# 5. Create the raw data schema and upload the table
print("3. Uploading data to Supabase (raw.online_retail_raw)...")
with engine.connect() as conn:
    conn.execute(text("CREATE SCHEMA IF NOT EXISTS raw;"))
    conn.commit()

df.to_sql(
    name="online_retail_raw",
    con=engine,
    schema="raw",
    if_exists="replace",
    index=False,
    chunksize=20000 # Upload in batches to improve performance
)

print("SUCCESS! Pipeline finished and data is now in Supabase.")
