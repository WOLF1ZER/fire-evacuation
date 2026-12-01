import random, pathlib
random.seed(7)
OUT = pathlib.Path("/tmp/claude-0/branding")

DEFS = '''
<defs>
  <radialGradient id="bg" cx="50%" cy="42%" r="75%">
    <stop offset="0" stop-color="#ffb347"/><stop offset="0.35" stop-color="#ff6a1a"/>
    <stop offset="0.7" stop-color="#d1261b"/><stop offset="1" stop-color="#6e0b14"/>
  </radialGradient>
  <linearGradient id="bgWide" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#ff9a3c"/><stop offset="0.45" stop-color="#e0381c"/><stop offset="1" stop-color="#5a0a16"/>
  </linearGradient>
  <linearGradient id="flame" x1="0" y1="1" x2="0" y2="0">
    <stop offset="0" stop-color="#ff5a00"/><stop offset="0.6" stop-color="#ff9d00"/><stop offset="1" stop-color="#ffd84a"/>
  </linearGradient>
  <linearGradient id="flameIn" x1="0" y1="1" x2="0" y2="0">
    <stop offset="0" stop-color="#ffd84a"/><stop offset="1" stop-color="#fff6c2"/>
  </linearGradient>
  <linearGradient id="helmet" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#ff5a52"/><stop offset="1" stop-color="#c3151c"/>
  </linearGradient>
  <linearGradient id="banner" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#2c3150"/><stop offset="1" stop-color="#141726"/>
  </linearGradient>
  <linearGradient id="wave" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#ff3d00" stop-opacity="0.15"/><stop offset="0.75" stop-color="#ff7a00" stop-opacity="0.7"/>
    <stop offset="1" stop-color="#ffd84a" stop-opacity="0.95"/>
  </linearGradient>
</defs>'''

# Puppy hero (flame + puppy with helmet), drawn in a 512x512 box centred on (256, 256)
HERO = '''
  <path d="M256 40 C 300 110, 392 150, 384 262 C 378 345, 322 392, 256 392 C 190 392, 134 345, 128 262 C 122 186, 172 160, 196 92 C 214 140, 236 150, 238 118 C 240 92, 246 70, 256 40 Z" fill="url(#flame)"/>
  <path d="M352 120 C 380 150, 398 190, 390 230 C 380 200, 366 180, 352 170 Z" fill="#ffb11a"/>
  <path d="M160 130 C 140 160, 126 200, 132 236 C 140 206, 152 186, 166 176 Z" fill="#ffb11a"/>
  <path d="M256 140 C 284 186, 330 206, 322 276 C 316 330, 290 360, 256 360 C 222 360, 194 330, 190 276 C 186 226, 226 206, 256 140 Z" fill="url(#flameIn)" opacity="0.9"/>
  <ellipse cx="178" cy="296" rx="34" ry="64" transform="rotate(18 178 296)" fill="#8a5632"/>
  <ellipse cx="334" cy="296" rx="34" ry="64" transform="rotate(-18 334 296)" fill="#8a5632"/>
  <circle cx="256" cy="292" r="90" fill="#f0bb84"/>
  <ellipse cx="300" cy="262" rx="30" ry="26" fill="#fff1df"/>
  <ellipse cx="256" cy="330" rx="56" ry="40" fill="#fff1df"/>
  <ellipse cx="256" cy="308" rx="20" ry="14" fill="#2a1c1c"/>
  <ellipse cx="250" cy="303" rx="6" ry="4" fill="#ffffff" opacity="0.7"/>
  <circle cx="220" cy="270" r="14" fill="#1d1414"/><circle cx="292" cy="270" r="14" fill="#1d1414"/>
  <circle cx="225" cy="265" r="5" fill="#ffffff"/><circle cx="297" cy="265" r="5" fill="#ffffff"/>
  <ellipse cx="196" cy="306" rx="16" ry="10" fill="#ff8f9a" opacity="0.6"/>
  <ellipse cx="316" cy="306" rx="16" ry="10" fill="#ff8f9a" opacity="0.6"/>
  <path d="M236 330 Q 256 348 276 330" stroke="#2a1c1c" stroke-width="5" fill="none" stroke-linecap="round"/>
  <path d="M248 338 Q 256 366 264 338 Z" fill="#ff6b81"/>
  <path d="M164 236 Q 166 150 256 140 Q 346 150 348 236 Z" fill="url(#helmet)"/>
  <path d="M256 142 L 256 236" stroke="#9e1016" stroke-width="8"/>
  <ellipse cx="256" cy="238" rx="112" ry="17" fill="#a3121a"/>
  <ellipse cx="256" cy="234" rx="112" ry="12" fill="#d42129"/>
  <path d="M232 170 L 280 170 L 280 196 Q 256 216 232 196 Z" fill="#ffcf3a" stroke="#c98a00" stroke-width="3"/>
  <path d="M256 176 L 256 204 M 244 188 L 268 188" stroke="#c3151c" stroke-width="6" stroke-linecap="round"/>
'''

def maze_lines(cols, rows, cell, x0, y0, stroke, width, opacity, entrance=True):
    """Recursive-backtracker maze as SVG lines (walls)."""
    walls = {(c, r): {"N": True, "S": True, "E": True, "W": True} for c in range(cols) for r in range(rows)}
    seen = {(cols // 2, rows - 1)}
    stack = [(cols // 2, rows - 1)]
    d = {"N": (0, -1), "S": (0, 1), "E": (1, 0), "W": (-1, 0)}
    opp = {"N": "S", "S": "N", "E": "W", "W": "E"}
    while stack:
        c, r = stack[-1]
        opts = [k for k, (dx, dy) in d.items() if (c + dx, r + dy) in walls and (c + dx, r + dy) not in seen]
        if not opts:
            stack.pop(); continue
        k = random.choice(opts); dx, dy = d[k]; n = (c + dx, r + dy)
        walls[(c, r)][k] = False; walls[n][opp[k]] = False; seen.add(n); stack.append(n)
    if entrance:
        walls[(cols // 2, rows - 1)]["S"] = False
    out = []
    for (c, r), w in walls.items():
        x, y = x0 + c * cell, y0 + r * cell
        if w["N"]: out.append((x, y, x + cell, y))
        if w["W"]: out.append((x, y, x, y + cell))
        if c == cols - 1 and w["E"]: out.append((x + cell, y, x + cell, y + cell))
        if r == rows - 1 and w["S"]: out.append((x, y + cell, x + cell, y + cell))
    return "".join(f'<line x1="{a}" y1="{b}" x2="{c_}" y2="{d_}" stroke="{stroke}" stroke-width="{width}" stroke-linecap="round" opacity="{opacity}"/>' for a, b, c_, d_ in out)

def sparkles(points):
    return "".join(f'<path transform="translate({x} {y}) scale({s})" d="M0 -20 l6 14 14 6 -14 6 -6 14 -6 -14 -14 -6 14 -6 z" fill="#fff8d6"/>' for x, y, s in points)

# ---------------- Icon 512 ----------------
icon = f'''<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">{DEFS}
  <rect width="512" height="512" fill="url(#bg)"/>
  {maze_lines(8, 6, 64, 0, 0, "#ffffff", 5, 0.13, entrance=False)}
  <g fill="#4a0d16" opacity="0.85"><rect x="0" y="330" width="70" height="182"/><rect x="62" y="290" width="58" height="222"/>
  <rect x="392" y="300" width="64" height="212"/><rect x="448" y="345" width="64" height="167"/></g>
  <g fill="#ffd36b"><rect x="14" y="350" width="12" height="14"/><rect x="40" y="350" width="12" height="14"/>
  <rect x="76" y="310" width="12" height="14"/><rect x="98" y="335" width="12" height="14"/>
  <rect x="406" y="322" width="12" height="14"/><rect x="430" y="350" width="12" height="14"/>
  <rect x="462" y="365" width="12" height="14"/><rect x="486" y="390" width="12" height="14"/></g>
  <g transform="translate(0 -18)">{HERO}</g>
  {sparkles([(90, 110, 1), (420, 84, 0.8), (440, 220, 0.6)])}
  <rect x="34" y="372" width="444" height="124" rx="28" fill="url(#banner)" stroke="#ffcf3a" stroke-width="5"/>
  <text x="256" y="428" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="50" fill="#ffcf3a" stroke="#7a3d00" stroke-width="2" letter-spacing="2">FIRE RESCUE</text>
  <rect x="166" y="440" width="180" height="44" rx="12" fill="#ff6a1a"/>
  <text x="256" y="474" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="34" fill="#ffffff" letter-spacing="10">MAZE</text>
</svg>'''
(OUT / "icon.svg").write_text(icon)

# ---------------- Thumbnail 1: title card ----------------
skyline = "".join(
    f'<rect x="{x}" y="{1080 - h}" width="{w}" height="{h}" fill="#3d0a14" opacity="0.8"/>'
    + "".join(f'<rect x="{x + 14 + i * 30}" y="{1080 - h + 24 + j * 44}" width="14" height="18" fill="#ffd36b" opacity="{0.9 if random.random() < 0.6 else 0.25}"/>' for i in range(max(1, (w - 20) // 30)) for j in range(max(1, (h - 40) // 44)))
    for x, w, h in [(0, 160, 300), (150, 120, 420), (260, 150, 250), (1530, 140, 380), (1660, 120, 290), (1770, 150, 460)]
)
t1 = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080">{DEFS}
  <rect width="1920" height="1080" fill="url(#bgWide)"/>
  {maze_lines(15, 8, 128, 0, 30, "#ffffff", 7, 0.1, entrance=False)}
  {skyline}
  <g transform="translate(1000 120) scale(1.55)">{HERO}</g>
  {sparkles([(1080, 150, 2), (1720, 230, 1.6), (980, 600, 1.2), (1790, 640, 1)])}
  <text x="120" y="330" font-family="DejaVu Sans" font-weight="bold" font-size="150" fill="#ffcf3a" stroke="#7a2a00" stroke-width="6">FIRE</text>
  <text x="120" y="480" font-family="DejaVu Sans" font-weight="bold" font-size="150" fill="#ffcf3a" stroke="#7a2a00" stroke-width="6">RESCUE</text>
  <rect x="120" y="510" width="420" height="120" rx="26" fill="#ff6a1a" stroke="#ffffff" stroke-width="6"/>
  <text x="330" y="600" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="92" fill="#ffffff" letter-spacing="18">MAZE</text>
  <rect x="120" y="680" width="1035" height="96" rx="24" fill="#141726" opacity="0.94"/>
  <text x="150" y="742" font-family="DejaVu Sans" font-weight="bold" font-size="44" fill="#ffffff">Rescue pets from the burning building!</text>
</svg>'''
(OUT / "thumb1.svg").write_text(t1)

# ---------------- Thumbnail 2: fire-safety cards ----------------
def card(x, y, title, sub, icon_svg, color):
    return f'''<g transform="translate({x} {y})">
    <rect width="400" height="430" rx="34" fill="#151826" opacity="0.92" stroke="{color}" stroke-width="8"/>
    <circle cx="200" cy="150" r="100" fill="{color}" opacity="0.18"/>
    <g transform="translate(200 150)">{icon_svg}</g>
    <text x="200" y="320" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="40" fill="{color}">{title}</text>
    <text x="200" y="378" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="30" fill="#ffffff">{sub}</text>
  </g>'''
smoke = '''<g fill="#c9cdd8"><circle cx="-40" cy="-40" r="34"/><circle cx="0" cy="-58" r="40"/><circle cx="44" cy="-40" r="32"/></g>
  <rect x="-70" y="-20" width="140" height="8" rx="4" fill="#ffffff" opacity="0.6"/>
  <g fill="#ffcf3a"><circle cx="0" cy="22" r="16"/><rect x="-24" y="38" width="48" height="16" rx="8"/></g>
  <path d="M-60 70 L60 70" stroke="#ffffff" stroke-width="6" stroke-linecap="round"/>'''
shield = '''<path d="M0 -80 L64 -54 L64 0 C64 46 30 72 0 86 C-30 72 -64 46 -64 0 L-64 -54 Z" fill="#3fbf6b" stroke="#ffffff" stroke-width="6"/>
  <path d="M-26 2 L-6 24 L30 -20" stroke="#ffffff" stroke-width="12" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'''
door = '''<rect x="-50" y="-80" width="100" height="160" rx="8" fill="#9a6a44" stroke="#ffffff" stroke-width="6"/>
  <circle cx="30" cy="4" r="8" fill="#ffcf3a"/>
  <path d="M58 -60 q 20 -14 0 -28 q -20 -14 0 -28" stroke="#ff7a1a" stroke-width="8" fill="none" stroke-linecap="round" transform="translate(16 40)"/>
  <path d="M-96 0 l 30 0" stroke="#ffffff" stroke-width="8" stroke-linecap="round"/>
  <path d="M-102 -10 a 14 14 0 1 0 0.1 0" fill="none"/>'''
elevator = '''<rect x="-60" y="-80" width="120" height="160" rx="10" fill="#8f97a6" stroke="#ffffff" stroke-width="6"/>
  <path d="M0 -80 L0 80" stroke="#5c6270" stroke-width="6"/>
  <path d="M-76 -76 L76 76 M76 -76 L-76 76" stroke="#ff3d3d" stroke-width="16" stroke-linecap="round"/>'''
t2 = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080">{DEFS}
  <rect width="1920" height="1080" fill="url(#bgWide)"/>
  {maze_lines(15, 8, 128, 0, 30, "#ffffff", 7, 0.08, entrance=False)}
  <text x="960" y="170" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="96" fill="#ffcf3a" stroke="#7a2a00" stroke-width="5">SURVIVE LIKE A FIREFIGHTER</text>
  <text x="960" y="250" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="44" fill="#ffffff">Learn real fire safety while you play</text>
  {card(90, 340, "CROUCH", "under smoke", smoke, "#cfd6e6")}
  {card(530, 340, "SHELTER", "close the door!", shield, "#5fe08a")}
  {card(970, 340, "FEEL DOORS", "hot = danger", door, "#ffb03a")}
  {card(1410, 340, "NO ELEVATORS", "take the stairs", elevator, "#ff6b6b")}
  <text x="960" y="900" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="48" fill="#ffffff">Collect rare pets  •  Upgrade your gear  •  Climb the leaderboard</text>
</svg>'''
(OUT / "thumb2.svg").write_text(t2)

# ---------------- Thumbnail 3: top-down maze + fire wave ----------------
cols, rows, cell = 13, 9, 84
mx, my = 140, 150
maze = maze_lines(cols, rows, cell, mx, my, "#ffffff", 8, 0.95)
pets = "".join(f'<circle cx="{mx + (c + 0.5) * cell}" cy="{my + (r + 0.5) * cell}" r="16" fill="{col}" stroke="#ffffff" stroke-width="4"/>'
               for c, r, col in [(2, 5, "#5aa0ff"), (6, 3, "#b45cff"), (10, 6, "#ffd23f"), (4, 7, "#9be36b"), (11, 2, "#ff4f7b"), (8, 7, "#5aa0ff")])
shelters = "".join(f'<g transform="translate({mx + (c + 0.5) * cell} {my + (r + 0.5) * cell}) scale(0.32)">{shield}</g>' for c, r in [(1, 2), (7, 5), (12, 4), (3, 3)])
t3 = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080">{DEFS}
  <rect width="1920" height="1080" fill="#1a1d2c"/>
  <rect x="{mx - 30}" y="{my - 30}" width="{cols * cell + 60}" height="{rows * cell + 60}" rx="30" fill="#3a1f24"/>
  <rect x="{mx}" y="{my}" width="{cols * cell}" height="{rows * cell}" fill="#5b2a26"/>
  <rect x="{mx}" y="{my}" width="{cols * cell}" height="{int(rows * cell * 0.42)}" fill="url(#wave)"/>
  <path d="M{mx} {my + int(rows * cell * 0.42)} L{mx + cols * cell} {my + int(rows * cell * 0.42)}" stroke="#fff1a8" stroke-width="10"/>
  {"".join(f'<path transform="translate({mx + 60 + i * 130} {my + int(rows * cell * 0.42) + 30})" d="M-22 0 L0 26 L22 0 Z" fill="#ffd84a"/>' for i in range(8))}
  {maze}{shelters}{pets}
  <g transform="translate({mx + (cols // 2 + 0.5) * cell} {my + rows * cell + 70})"><circle r="40" fill="#ffcf3a" stroke="#ffffff" stroke-width="6"/>
  <text y="16" text-anchor="middle" font-family="DejaVu Sans" font-weight="bold" font-size="40" fill="#7a3d00">GO</text></g>
  <text x="1380" y="330" font-family="DejaVu Sans" font-weight="bold" font-size="86" fill="#ffcf3a" stroke="#7a2a00" stroke-width="4">OUTRUN</text>
  <text x="1380" y="430" font-family="DejaVu Sans" font-weight="bold" font-size="86" fill="#ff7a1a" stroke="#5a1500" stroke-width="4">THE FIRE</text>
  <text x="1380" y="530" font-family="DejaVu Sans" font-weight="bold" font-size="86" fill="#ffffff">WAVE!</text>
  <rect x="1360" y="590" width="500" height="230" rx="28" fill="#141726" stroke="#ffcf3a" stroke-width="5"/>
  <text x="1392" y="660" font-family="DejaVu Sans" font-weight="bold" font-size="34" fill="#ffffff">New maze every time</text>
  <text x="1392" y="720" font-family="DejaVu Sans" font-weight="bold" font-size="34" fill="#5fe08a">Find the shelters</text>
  <text x="1392" y="780" font-family="DejaVu Sans" font-weight="bold" font-size="34" fill="#ffd23f">Save every pet</text>
</svg>'''
(OUT / "thumb3.svg").write_text(t3)
print("ok")
