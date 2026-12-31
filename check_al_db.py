import sqlite3

con = sqlite3.connect(r"./AppData\Roaming\anythingllm-desktop\storage\anythingllm.db")
cur = con.cursor()

# List all tables
cur.execute("SELECT name FROM sqlite_master WHERE type='table'")
tables = [r[0] for r in cur.fetchall()]
print("TABLES:", tables)

# Look for workspace table and api keys
for t in tables:
    if "workspace" in t.lower() or "user" in t.lower() or "api" in t.lower():
        cur.execute(f"PRAGMA table_info({t})")
        cols = [r[1] for r in cur.fetchall()]
        print(f"\n{t} columns:", cols)
        cur.execute(f"SELECT * FROM {t} LIMIT 5")
        for row in cur.fetchall():
            print(row)

con.close()
