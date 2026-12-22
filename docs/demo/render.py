"""Renders demo.html to ../demo.gif. Needs ffmpeg and Playwright for Python: python3 render.py [second ...] for stills."""
import subprocess, sys, tempfile, pathlib
from concurrent.futures import ProcessPoolExecutor

HERE, FPS, LENGTH, WORKERS = pathlib.Path(__file__).resolve().parent, 15, 29, 4

def shoot(job):
    from playwright.sync_api import sync_playwright
    out, frames = job
    with sync_playwright() as p:
        b = p.chromium.launch(channel="chrome")
        page = b.new_page(viewport={"width": 1200, "height": 940})
        page.goto((HERE / "demo.html").as_uri() + "#still")
        for name, t in frames:
            # A tap needs the frame before it, to know where its button was.
            page.evaluate("t => { show(Math.max(0, t - 0.2)); show(t) }", t)
            page.screenshot(path=f"{out}/{name}.png")
        b.close()

if __name__ == "__main__":
    if sys.argv[1:]:
        out = pathlib.Path(tempfile.gettempdir())
        shoot((out, [(f"still-{t}", float(t)) for t in sys.argv[1:]]))
        sys.exit(print(out))
    with tempfile.TemporaryDirectory() as out:
        frames = [(f"{i:04d}", i / FPS) for i in range(FPS * LENGTH)]
        with ProcessPoolExecutor(WORKERS) as pool:
            list(pool.map(shoot, [(out, frames[k::WORKERS]) for k in range(WORKERS)]))
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", str(FPS), "-i", f"{out}/%04d.png", "-filter_complex",
                        "split[a][b];[a]palettegen=max_colors=160:stats_mode=full[p];[b][p]paletteuse=dither=none:diff_mode=rectangle",
                        str(HERE.parent / "demo.gif")], check=True)
