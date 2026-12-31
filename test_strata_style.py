import requests, json


# Test with higher max_tokens to avoid reasoning being cut off
payload = {
    "model": "qwen4-35b-a3b-compact",
    "messages": [
        {"role": "system", "content": "You are a script polisher for CuriousCasesStories. Reframe rough scripts: dark subject, light-comedic delivery, warm landing. Never leave viewers sad. Be concise."},
        {"role": "user", "content": "Polish this:\n\nThe forest behind the houses is scary and people are afraid to go walking there at night."}
    ],
    "max_tokens": 800,
    "temperature": 0.7
}

try:
    r = requests.post(url, json=payload, timeout=45)
    print(f"Status: {r.status_code}")
    data = r.json()
    content = data["choices"][0]["message"]["content"]
    reasoning = data["choices"][0]["message"].get("reasoning_content", "")
    print(f"\nReasoning ({len(reasoning)} chars): {reasoning[:150]}...")
    print(f"\nPolished script:\n{content}")
    print(f"\nFinish reason: {data['choices'][0]['finish_reason']}")
    print(f"Usage: {data['usage']['total_tokens']} tokens")
except Exception as e:
    print(f"Error: {e}")
