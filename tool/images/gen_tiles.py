"""Make the five Home tile pictures with Google's image model.

Runs only in GitHub Actions. The key comes from the GEMINI_API_KEY repo
secret; it is never printed or written to disk.
"""
import base64, json, os, sys, urllib.request

KEY = os.environ.get("GEMINI_API_KEY", "")
MODEL = os.environ.get("MODEL", "gemini-2.5-flash-image")
OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
if not KEY:
    sys.exit("GEMINI_API_KEY secret is not set")
os.makedirs(OUT, exist_ok=True)

STYLE = ("Photorealistic product-style photo, single isolated object, 3/4 front view "
         "from slightly above, soft even studio lighting, soft shadow underneath, plain "
         "light warm-grey background, square 1:1, centred with space around it, no text, "
         "no logos, modern Indian home style. ")
TILES = {
    "rooms": "A neatly made single bed with a wooden frame, white and grey bedding, "
             "one bedside table with a small lamp. No people.",
    "flats": "A modern 6-storey Indian apartment building with balconies, beige and "
             "white walls, a few small plants, a small base of ground. No people.",
    "villas": "A modern 2-storey Indian villa with a flat roof, white and wood finish, "
              "a small front lawn and gate. No people.",
    "pgs": "A neat metal bunk bed with white and grey bedding and a small study table "
           "beside it, like a clean paying-guest room. No people.",
    "flatmates": "Two young Indian flatmates, a man and a woman in casual clothes, "
                 "sitting together on a small grey two-seater sofa, smiling, full body. "
                 "Fictional people.",
}
only = [t for t in os.environ.get("ONLY", "").split(",") if t]
failed = []
for name, subject in TILES.items():
    if only and name not in only:
        continue
    body = {"contents": [{"parts": [{"text": STYLE + subject}]}],
            "generationConfig": {"responseModalities": ["IMAGE"]}}
    req = urllib.request.Request(
        f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:generateContent",
        data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json", "x-goog-api-key": KEY})
    try:
        with urllib.request.urlopen(req, timeout=180) as r:
            data = json.load(r)
        parts = data["candidates"][0]["content"]["parts"]
        img = next(p["inlineData"] for p in parts if "inlineData" in p)
        ext = "png" if "png" in img.get("mimeType", "") else "jpg"
        with open(f"{OUT}/{name}.{ext}", "wb") as f:
            f.write(base64.b64decode(img["data"]))
        print(f"{name}: ok")
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")[:1500].replace(KEY, "***")
        print(f"{name}: HTTP {e.code} {msg}")
        failed.append(name)
    except Exception as e:  # noqa: BLE001
        print(f"{name}: {type(e).__name__}")
        failed.append(name)
if failed:
    sys.exit("failed: " + ",".join(failed))
