import os
import pandas as pd
from dotenv import load_dotenv
from sqlalchemy import create_engine, text
from urllib.parse import quote_plus

# 1. تحميل الأسرار من ملف .env (بما فيها KAGGLE_API_TOKEN)
load_dotenv()

# 2. سحب البيانات من Kaggle وفك الضغط أوتوماتيك في فولدر data/
print("1. Downloading dataset from Kaggle...")
from kaggle.api.kaggle_api_extended import KaggleApi
api = KaggleApi()
api.authenticate()
api.dataset_download_files("mashlyn/online-retail-ii-uci", path="data", unzip=True)
print("Download complete!")

# 3. قراءة ملف الـ CSV وتنظيف أسماء الأعمدة
print("2. Reading and cleaning column names...")
df = pd.read_csv("data/online_retail_II.csv")
df.columns = [c.strip().lower().replace(" ", "_") for c in df.columns]
print(f"Total rows loaded: {len(df):,}")

# 4. تجهيز الاتصال بـ Supabase
user = os.getenv("DB_USER")
password = quote_plus(os.getenv("DB_PASSWORD")) # لحماية الباسورد لو فيه رموز خاصة
host = os.getenv("DB_HOST")
port = os.getenv("DB_PORT")
dbname = os.getenv("DB_NAME")

db_url = f"postgresql://{user}:{password}@{host}:{port}/{dbname}"
engine = create_engine(db_url)

# 5. إنشاء طبقة البيانات الخام (raw schema) ورفع الجدول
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
    chunksize=20000 # الرفع على دفعات لتسريع العملية
)

print("SUCCESS! Pipeline finished and data is now in Supabase.")
