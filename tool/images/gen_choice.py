"""Make the sign-up choice pictures with Google's image model.

Runs only in GitHub Actions. The key comes from the GEMINI_API_KEY repo
secret; it is never printed or written to disk. Prompts live in
choice_prompts.json next to this file. Each picture is saved as
<out>/raw/<slug>.png, then trimmed to a transparent 320 px WebP in
assets/images/choice/<slug>.webp. Slugs that already have a WebP are
skipped unless named in ONLY.
"""
import base64, io, json, os, sys, time, urllib.request

KEY = os.environ.get("GEMINI_API_KEY", "")
MODEL = os.environ.get("MODEL", "gemini-2.5-flash-image")
OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
DEST = "assets/images/choice"
if not KEY:
    sys.exit("GEMINI_API_KEY secret is not set")
os.makedirs(f"{OUT}/raw", exist_ok=True)
here = os.path.dirname(os.path.abspath(__file__))
PROMPTS = json.load(open(os.path.join(here, "choice_prompts.json")))
only = [t for t in os.environ.get("ONLY", "").split(",") if t]

from PIL import Image  # noqa: E402
from rembg import new_session, remove  # noqa: E402

session = new_session("isnet-general-use")


def finish(png: bytes, slug: str) -> None:
    if slug.startswith("bg_"):
        # A full scene that keeps its own background: no cut-out, no trim.
        img = Image.open(io.BytesIO(png)).convert("RGB")
        img.thumbnail((1024, 1024), Image.LANCZOS)
        img.save(f"{DEST}/{slug}.webp", "WEBP", quality=90, method=6)
        return
    img = remove(Image.open(io.BytesIO(png)).convert("RGBA"), session=session)
    box = img.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    if box:
        img = img.crop(box)
    side = 960 if slug.startswith("hero_") else 480 if slug.startswith(("glass_", "scene_")) else 320
    img.thumbnail((side, side), Image.LANCZOS)
    img.save(f"{DEST}/{slug}.webp", "WEBP", quality=88, method=6)


failed = []
for slug, prompt in PROMPTS.items():
    if only and slug not in only:
        continue
    if not only and os.path.exists(f"{DEST}/{slug}.webp"):
        continue
    body = {"contents": [{"parts": [{"text": prompt}]}],
            "generationConfig": {"responseModalities": ["IMAGE"],
                                 "imageConfig": {"aspectRatio": "1:1"}}}
    req = urllib.request.Request(
        f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:generateContent",
        data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json", "x-goog-api-key": KEY})
    try:
        with urllib.request.urlopen(req, timeout=180) as r:
            data = json.load(r)
        parts = data["candidates"][0]["content"]["parts"]
        png = base64.b64decode(next(p["inlineData"] for p in parts if "inlineData" in p)["data"])
        open(f"{OUT}/raw/{slug}.png", "wb").write(png)
        finish(png, slug)
        print(f"{slug}: ok")
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")[:600].replace(KEY, "***")
        print(f"{slug}: HTTP {e.code} {msg}")
        failed.append(slug)
        if e.code == 429:
            break  # quota or billing: stop instead of burning retries
    except Exception as e:  # noqa: BLE001
        print(f"{slug}: {type(e).__name__}")
        failed.append(slug)
    time.sleep(2)
if failed:
    print("failed: " + ",".join(failed))
