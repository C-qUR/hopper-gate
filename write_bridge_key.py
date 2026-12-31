import sqlite3
import os

# Read the API key from the AnythingLLM database
con = sqlite3.connect(r"./AppData\Roaming\anythingllm-desktop\storage\anythingllm.db")
cur = con.cursor()
cur.execute("SELECT secret FROM api_keys LIMIT 1")
api_key = cur.fetchone()[0]
con.close()

# Write it to bridge-key.txt in the hopper-gate folder
key_path = r".\bridge-key.txt"
with open(key_path, "w", encoding="utf-8") as f:
    f.write(api_key.strip())

print(f"API key written to {key_path}")
print(f"Key: {api_key}")
