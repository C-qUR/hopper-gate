import sys

path = sys.argv[1]
with open(path, "rb") as f:
    raw = f.read()

# Strip BOM if present, decode as UTF-8
if raw.startswith(b"\xef\xbb\xbf"):
    raw = raw[3:]
text = raw.decode("utf-8")

# Replace non-ASCII punctuation with ASCII equivalents
replacements = {
    "\u2014": "-",   # em dash
    "\u2013": "-",   # en dash
    "\u2018": "'",   # left single quote
    "\u2019": "'",   # right single quote
    "\u201c": '"',   # left double quote
    "\u201d": '"',   # right double quote
    "\u00a0": " ",   # non-breaking space
}
for bad, good in replacements.items():
    text = text.replace(bad, good)

# Write back as UTF-8 with BOM, CRLF line endings, for Windows PowerShell 5.1
with open(path, "w", encoding="utf-8-sig", newline="\r\n") as f:
    f.write(text)

# Verify
with open(path, "rb") as f:
    check = f.read()
assert check.startswith(b"\xef\xbb\xbf"), "BOM missing!"
check.decode("utf-8-sig")  # must decode cleanly
remaining = [b for b in check[3:] if b > 127]
print(f"OK: {len(check)} bytes, BOM present, non-ASCII bytes remaining: {len(remaining)}")
