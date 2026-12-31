import requests, json

payload = {
    "model": "qwen4-35b-a3b-compact",
    "messages": [
        {"role": "user", "content": "Say hello in exactly 5 words."}
    ],
    "max_tokens": 50
}

try:
    r = requests.post(url, json=payload, timeout=30)
    print(f"Status: {r.status_code}")
    print(json.dumps(r.json(), indent=2)[:1000])
except Exception as e:
    print(f"Error: {e}")
