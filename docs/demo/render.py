"""Renders demo.html to ../demo.webp. Needs Chrome, plus Playwright and Pillow for Python: python3 render.py [second ...] for stills."""
import asyncio, pathlib, sys, tempfile

HERE, FPS, LENGTH, PAGES = pathlib.Path(__file__).resolve().parent, 30, 27.6, 4

async def shoot(out, frames):
    from playwright.async_api import async_playwright
    async with async_playwright() as p:
        browser = await p.chromium.launch(channel="chrome")
        async def work(mine):
            page = await browser.new_page(viewport={"width": 1280, "height": 920})
            await page.goto((HERE / "demo.html").as_uri() + "#still")
            for name, t in mine:
                await page.evaluate("t => show(t)", t)
                await page.screenshot(path=f"{out}/{name}.png")
        await asyncio.gather(*(work(frames[k::PAGES]) for k in range(PAGES) if frames[k::PAGES]))
        await browser.close()

if __name__ == "__main__":
    if sys.argv[1:]:
        out = tempfile.gettempdir()
        asyncio.run(shoot(out, [(f"still-{float(t):05.2f}", float(t)) for t in sys.argv[1:]]))
        sys.exit(print(out))
    from PIL import Image
    with tempfile.TemporaryDirectory() as out:
        frames = [(f"{i:04d}", i / FPS) for i in range(round(FPS * LENGTH))]
        asyncio.run(shoot(out, frames))
        pages = (Image.open(f"{out}/{name}.png").convert("RGB").resize((1160, 834), Image.LANCZOS) for name, _ in frames)
        next(pages).save(HERE.parent / "demo.webp", save_all=True, append_images=pages, duration=[33, 33, 34] * (len(frames) // 3),
                         loop=0, quality=85, method=2, kmin=299, kmax=300)     # few full pictures: far smaller
