import math, random, sys, pathlib
sys.path.insert(0, "/tmp/claude-0/branding")
random.seed(7)
import importlib.util
spec = importlib.util.spec_from_file_location("brand", "/tmp/claude-0/branding/make.py")
brand = importlib.util.module_from_spec(spec)
spec.loader.exec_module(brand)   # also re-renders the branding svgs (harmless)
DEFS, HERO, sparkles = brand.DEFS, brand.HERO, brand.sparkles
smoke, shield, door, elevator = brand.smoke, brand.shield, brand.door, brand.elevator

FPS, W, H = 30, 1920, 1080
OUT = pathlib.Path("/tmp/claude-0/video/frames")

def clamp(x, a=0.0, b=1.0): return max(a, min(b, x))
def ease_out(x): x = clamp(x); return 1 - (1 - x) ** 3
def back_out(x):
    x = clamp(x); c1 = 1.70158; c3 = c1 + 1
    return 1 + c3 * (x - 1) ** 3 + c1 * (x - 1) ** 2
def fade(t, start, end, edge=0.4):
    return clamp((t - start) / edge) * clamp((end - t) / edge)

# ---- a maze with known walls so the runner can follow real corridors ----
random.seed(11)
cols, rows, cell = 13, 9, 84
mx, my = 140, 150
walls = {(c, r): {"N": True, "S": True, "E": True, "W": True} for c in range(cols) for r in range(rows)}
dirs = {"N": (0, -1), "S": (0, 1), "E": (1, 0), "W": (-1, 0)}
opp = {"N": "S", "S": "N", "E": "W", "W": "E"}
start = (cols // 2, rows - 1)
seen, stack = {start}, [start]
while stack:
    c, r = stack[-1]
    opts = [k for k, (dx, dy) in dirs.items() if (c + dx, r + dy) in walls and (c + dx, r + dy) not in seen]
    if not opts:
        stack.pop(); continue
    k = random.choice(opts); dx, dy = dirs[k]; n = (c + dx, r + dy)
    walls[(c, r)][k] = False; walls[n][opp[k]] = False; seen.add(n); stack.append(n)
walls[start]["S"] = False
def wall_svg():
    out = []
    for (c, r), w in walls.items():
        x, y = mx + c * cell, my + r * cell
        if w["N"]: out.append((x, y, x + cell, y))
        if w["W"]: out.append((x, y, x, y + cell))
        if c == cols - 1 and w["E"]: out.append((x + cell, y, x + cell, y + cell))
        if r == rows - 1 and w["S"]: out.append((x, y + cell, x + cell, y + cell))
    return "".join(f'<line x1="{a}" y1="{b}" x2="{c}" y2="{d}" stroke="#ffffff" stroke-width="8" stroke-linecap="round"/>' for a, b, c, d in out)
WALLS = wall_svg()
# BFS from the entrance; shelter = a dead end about 5-7 steps in
from collections import deque
prev = {start: None}; q = deque([start]); dist = {start: 0}
while q:
    cur = q.popleft()
    for k, (dx, dy) in dirs.items():
        n = (cur[0] + dx, cur[1] + dy)
        if n in walls and not walls[cur][k] and n not in prev:
            prev[n] = cur; dist[n] = dist[cur] + 1; q.append(n)
dead = [c for c, w in walls.items() if sum(1 for v in w.values() if not v) == 1 and c != start]
target = min(dead, key=lambda c: abs(dist[c] - 6))
path = []
cur = target
while cur is not None:
    path.append(cur); cur = prev[cur]
path.reverse()
pts = [(mx + (c + 0.5) * cell, my + (r + 0.5) * cell) for c, r in path]
pts.insert(0, (pts[0][0], my + rows * cell + 60))  # start outside, below the entrance
def along(u):
    """Point along the runner's path, u in 0..1."""
    segs = [math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1)]
    total = sum(segs); d = clamp(u) * total
    for i, s in enumerate(segs):
        if d <= s:
            f = d / s if s else 0
            return pts[i][0] + (pts[i + 1][0] - pts[i][0]) * f, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * f
        d -= s
    return pts[-1]
other_shelters = [c for c in dead if c != target][:3]
pets = [(2, 5, "#5aa0ff"), (6, 3, "#b45cff"), (10, 6, "#ffd23f"), (4, 7, "#9be36b"), (11, 2, "#ff4f7b")]

random.seed(3)
embers = [(random.uniform(0, W), random.uniform(0, 1), random.uniform(4, 10), random.uniform(0.6, 1.4)) for _ in range(60)]

def ember_svg(t, alpha=1.0):
    out = []
    for x0, phase, r, speed in embers:
        y = H + 40 - ((phase + t * 0.12 * speed) % 1.2) * (H + 80)
        x = x0 + math.sin(t * 2 + phase * 10) * 18
        a = clamp((H - y) / H) * 0.9 * alpha
        out.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="#ffcf5a" opacity="{a:.2f}"/>')
    return "".join(out)

def hero(cx, cy, scale, t):
    flick = 1 + 0.04 * math.sin(t * 9) + 0.02 * math.sin(t * 23)
    # flame flicker: stretch the whole hero a touch vertically around its base
    return f'<g transform="translate({cx} {cy}) scale({scale:.3f} {scale * flick:.3f}) translate(-256 -256)">{HERO}</g>'

def scene_title(t):  # 0..4.4
    a = fade(t, 0, 4.4)
    if a <= 0: return ""
    s = back_out(t / 0.8) * 1.55
    fire_x = -700 + 820 * ease_out((t - 0.3) / 0.6)
    resc_x = -900 + 1020 * ease_out((t - 0.55) / 0.6)
    maze_s = back_out((t - 1.0) / 0.5)
    tag_a = clamp((t - 1.6) / 0.5)
    tw = 0.5 + 0.5 * math.sin(t * 5)
    return f'''<g opacity="{a:.3f}">
    <rect width="1920" height="1080" fill="url(#bgWide)"/>
    {brand.maze_lines(15, 8, 128, 0, 30, "#ffffff", 7, 0.1, entrance=False)}
    {ember_svg(t)}
    {hero(1400, 470, max(s, 0.01), t)}
    <g opacity="{0.4 + 0.6 * tw:.2f}">{sparkles([(1080, 150, 2), (1720, 230, 1.6), (980, 600, 1.2), (1790, 640, 1)])}</g>
    <text x="{fire_x:.0f}" y="330" font-family="DejaVu Sans" font-weight="bold" font-size="150" fill="#ffcf3a" stroke="#7a2a00" stroke-width="6">FIRE</text>
    <text x="{resc_x:.0f}" y="480" font-family="DejaVu Sans" font-weight="bold" font-size="150" fill="#ffcf3a" stroke="#7a2a00" stroke-width="6">RESCUE</text>
    <g transform="translate(330 570) scale({max(maze_s, 0.001):.3f}) translate(-330 -570)">
      <rect x="120" y="510" width="420" height="120" rx="26" fill="#ff6a1a" stroke="#ffffff" stroke-width="6"/>
      <text x="330" y="600" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="92" fill="#ffffff" letter-spacing="18">MAZE</text>
    </g>
    <g opacity="{tag_a:.2f}"><rect x="120" y="680" width="1000" height="96" rx="24" fill="#141726" opacity="0.85"/>
    <text x="150" y="742" font-family="DejaVu Sans" font-weight="bold" font-size="44" fill="#ffffff">Rescue pets from the burning building!</text></g>
  </g>'''

def scene_maze(t):  # 4..10.4 (local 0..6.4)
    a = fade(t, 4, 10.4)
    if a <= 0: return ""
    lt = t - 4
    mh = rows * cell
    wave_front = my + mh * clamp(0.05 + lt / 6.0 * 0.62)
    run = along(ease_out(lt / 4.6))
    safe = lt > 4.7
    pulse = 1 + 0.12 * math.sin(lt * 8) if safe else 1
    chev = "".join(f'<path transform="translate({mx + 60 + i * 130} {wave_front + 30 + ((lt * 1.5 + i * 0.37) % 1) * 20:.0f})" d="M-22 0 L0 26 L22 0 Z" fill="#ffd84a" opacity="{1 - ((lt * 1.5 + i * 0.37) % 1):.2f}"/>' for i in range(8))
    tx, ty = mx + (target[0] + 0.5) * cell, my + (target[1] + 0.5) * cell
    shelters = "".join(f'<g transform="translate({mx + (c + 0.5) * cell} {my + (r + 0.5) * cell}) scale(0.32)">{shield}</g>' for c, r in other_shelters)
    petdots = "".join(f'<circle cx="{mx + (c + 0.5) * cell}" cy="{my + (r + 0.5) * cell + math.sin(lt * 6 + c) * 4:.1f}" r="16" fill="{col}" stroke="#ffffff" stroke-width="4"/>' for c, r, col in pets)
    lines = [("OUTRUN", "#ffcf3a", 0.3), ("THE FIRE", "#ff7a1a", 0.6), ("WAVE!", "#ffffff", 0.9)]
    texts = "".join(f'<text x="{1380 + 200 * (1 - ease_out((lt - d) / 0.5)):.0f}" y="{330 + i * 100}" opacity="{clamp((lt - d) / 0.5):.2f}" font-family="DejaVu Sans" font-weight="bold" font-size="86" fill="{col}" stroke="#5a1500" stroke-width="3">{txt}</text>' for i, (txt, col, d) in enumerate(lines))
    safe_badge = (f'<g opacity="{clamp((lt - 4.7) / 0.3):.2f}"><rect x="1360" y="600" width="500" height="120" rx="28" fill="#1f7a43" stroke="#ffffff" stroke-width="5"/>'
                  f'<text x="1610" y="680" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="52" fill="#ffffff">SAFE! Door closed</text></g>')
    return f'''<g opacity="{a:.3f}">
    <rect width="1920" height="1080" fill="#1a1d2c"/>
    <rect x="{mx - 30}" y="{my - 30}" width="{cols * cell + 60}" height="{mh + 60}" rx="30" fill="#3a1f24"/>
    <rect x="{mx}" y="{my}" width="{cols * cell}" height="{mh}" fill="#5b2a26"/>
    <rect x="{mx}" y="{my}" width="{cols * cell}" height="{wave_front - my:.0f}" fill="url(#wave)"/>
    <path d="M{mx} {wave_front:.0f} L{mx + cols * cell} {wave_front:.0f}" stroke="#fff1a8" stroke-width="10"/>
    {chev}{WALLS}{shelters}{petdots}
    <g transform="translate({tx} {ty}) scale({0.36 * pulse:.3f})">{shield}</g>
    <g transform="translate({run[0]:.1f} {run[1]:.1f})"><circle r="22" fill="#ffcf3a" stroke="#ffffff" stroke-width="5"/><path d="M0 -12 L10 8 L-10 8 Z" fill="#7a3d00"/></g>
    {texts}{safe_badge}
  </g>'''

def scene_cards(t):  # 10..15.4
    a = fade(t, 10, 15.4)
    if a <= 0: return ""
    lt = t - 10
    items = [(90, "CROUCH", "under smoke", smoke, "#cfd6e6"), (530, "SHELTER", "close the door!", shield, "#5fe08a"),
             (970, "FEEL DOORS", "hot = danger", door, "#ffb03a"), (1410, "NO ELEVATORS", "take the stairs", elevator, "#ff6b6b")]
    cards = ""
    for i, (x, title, sub, ic, color) in enumerate(items):
        s = back_out((lt - 0.4 - i * 0.45) / 0.5)
        if s <= 0.001: continue
        cards += f'<g transform="translate({x + 200} 555) scale({s:.3f}) translate({-x - 200} -555)">{brand.card(x, 340, title, sub, ic, color)}</g>'
    head_a = clamp(lt / 0.4)
    foot_a = clamp((lt - 2.6) / 0.5)
    return f'''<g opacity="{a:.3f}">
    <rect width="1920" height="1080" fill="url(#bgWide)"/>
    {brand.maze_lines(15, 8, 128, 0, 30, "#ffffff", 7, 0.08, entrance=False)}
    {ember_svg(t, 0.6)}
    <g opacity="{head_a:.2f}"><text x="960" y="170" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="96" fill="#ffcf3a" stroke="#7a2a00" stroke-width="5">SURVIVE LIKE A FIREFIGHTER</text>
    <text x="960" y="250" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="44" fill="#ffffff">Learn real fire safety while you play</text></g>
    {cards}
    <text x="960" y="900" opacity="{foot_a:.2f}" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="48" fill="#ffffff">Collect rare pets  •  Upgrade your gear  •  Climb the leaderboard</text>
  </g>'''

def scene_end(t):  # 15..18
    a = clamp((t - 15) / 0.4) * clamp((18 - t) / 0.5)
    if a <= 0: return ""
    lt = t - 15
    s = back_out(lt / 0.7) * 1.25
    btn = 1 + 0.06 * math.sin(lt * 7)
    return f'''<g opacity="{a:.3f}">
    <rect width="1920" height="1080" fill="url(#bgWide)"/>
    {ember_svg(t)}
    {hero(960, 350, max(s, 0.01), t)}
    <text x="960" y="745" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="110" fill="#ffcf3a" stroke="#7a2a00" stroke-width="5">FIRE RESCUE MAZE</text>
    <g transform="translate(960 875) scale({btn:.3f})">
      <rect x="-260" y="-62" width="520" height="124" rx="40" fill="#3fbf6b" stroke="#ffffff" stroke-width="7"/>
      <text y="26" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="72" fill="#ffffff">PLAY NOW!</text>
    </g>
    <text x="960" y="1035" opacity="{clamp((lt - 0.6) / 0.4):.2f}" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="40" fill="#ffffff">Free to play on Roblox  •  Search: Fire Rescue Maze</text>
  </g>'''

total = int(18 * FPS)
for f in range(total):
    t = f / FPS
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">{DEFS}<rect width="{W}" height="{H}" fill="#1a1d2c"/>{scene_title(t)}{scene_maze(t)}{scene_cards(t)}{scene_end(t)}</svg>'
    (OUT / f"f{f:04d}.svg").write_text(svg)
print("frames", total, "target", target, "path len", len(path))
