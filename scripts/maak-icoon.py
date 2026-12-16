#!/usr/bin/env python3
"""Maakt het gelaagde Liquid Glass app-icoon (apple/Darts/AppIcon.icon) voor iOS 26/27.

Gebruik: python3 scripts/maak-icoon.py [apple/Darts/AppIcon.icon]
"""
import json
import math
import os
import sys

S = 1024
CX, CY = 496.0, 528.0
INV_SQRT2 = 1.0 / math.sqrt(2.0)


def dart_pt(u: float, v: float) -> tuple[float, float]:
    """Zet lokale pijlcoördinaten (u langs de pijl rechtsboven, v loodrecht linksboven) om naar canvas."""
    x = CX + (u - v) * INV_SQRT2
    y = CY - (u + v) * INV_SQRT2
    return (x, y)


def fmt(p: tuple[float, float]) -> str:
    return f"{p[0]:.2f},{p[1]:.2f}"


def svg_wrap(body: str) -> str:
    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">\n'
        f"{body}\n"
        "</svg>\n"
    )


def ring_path(cx: float, cy: float, r_out: float, r_in: float) -> str:
    """Maakt een strakke ring via evenodd-pad (buitencirkel en binnencirkel)."""
    return (
        f"M {cx - r_out:.2f},{cy:.2f} "
        f"A {r_out:.2f},{r_out:.2f} 0 1,0 {cx + r_out:.2f},{cy:.2f} "
        f"A {r_out:.2f},{r_out:.2f} 0 1,0 {cx - r_out:.2f},{cy:.2f} Z "
        f"M {cx - r_in:.2f},{cy:.2f} "
        f"A {r_in:.2f},{r_in:.2f} 0 1,1 {cx + r_in:.2f},{cy:.2f} "
        f"A {r_in:.2f},{r_in:.2f} 0 1,1 {cx - r_in:.2f},{cy:.2f} Z"
    )


def rounded_poly_path(points: list[tuple[float, float]], radius: float) -> str:
    """Sluit een lijst lokale (u, v)-punten af met gladde afgeronde hoeken."""
    n = len(points)
    parts: list[str] = []
    for i in range(n):
        p_prev = points[(i - 1) % n]
        p_curr = points[i]
        p_next = points[(i + 1) % n]

        v1 = (p_prev[0] - p_curr[0], p_prev[1] - p_curr[1])
        v2 = (p_next[0] - p_curr[0], p_next[1] - p_curr[1])
        l1 = math.hypot(*v1)
        l2 = math.hypot(*v2)
        r = min(radius, l1 * 0.45, l2 * 0.45)

        a = (p_curr[0] + v1[0] / l1 * r, p_curr[1] + v1[1] / l1 * r)
        b = (p_curr[0] + v2[0] / l2 * r, p_curr[1] + v2[1] / l2 * r)
        ca, cc, cb = dart_pt(*a), dart_pt(*p_curr), dart_pt(*b)

        parts.append(f"{'M' if i == 0 else 'L'} {fmt(ca)}")
        parts.append(f"Q {fmt(cc)} {fmt(cb)}")
    parts.append("Z")
    return " ".join(parts)


def symmetric_dart_shape(profile: list[tuple[float, float]], tip_round: float = 0.0, tail_round: float = 0.0) -> str:
    """Bouwt een symmetrische pijlcontour uit (u, halve_breedte)-punten met vloeiende overgangen."""
    upper = [(u, hw) for u, hw in profile]
    lower = [(u, -hw) for u, hw in reversed(profile)]

    parts: list[str] = []
    u0, w0 = upper[0]
    if tip_round > 0:
        p_top = dart_pt(u0 + tip_round, w0)
        p_tip = dart_pt(u0, 0.0)
        p_bot = dart_pt(u0 + tip_round, -w0)
        parts.append(f"M {fmt(p_bot)}")
        parts.append(f"Q {fmt(p_tip)} {fmt(p_top)}")
        start_idx = 1
    else:
        parts.append(f"M {fmt(dart_pt(*upper[0]))}")
        start_idx = 1

    for u, hw in upper[start_idx:]:
        parts.append(f"L {fmt(dart_pt(u, hw))}")

    un, wn = upper[-1]
    if tail_round > 0:
        p_tail = dart_pt(un + tail_round, 0.0)
        p_bot_end = dart_pt(un, -wn)
        parts.append(f"Q {fmt(p_tail)} {fmt(p_bot_end)}")
        lower_pts = lower[1:]
    else:
        lower_pts = lower

    end_slice = lower_pts[:-1] if tip_round > 0 else lower_pts
    for u, hw in end_slice:
        parts.append(f"L {fmt(dart_pt(u, hw))}")

    parts.append("Z")
    return " ".join(parts)


def make_barrel_path() -> str:
    """Sculpturale, slanke torpedo-houder met vloeiende Bézier-lijnen."""
    u_nose, w_nose = 84.0, 12.5
    u_peak, w_peak = 136.0, 35.5
    u_back, w_back = 244.0, 30.5
    u_end, w_end = 258.0, 23.0

    def pt(u: float, v: float) -> str:
        return fmt(dart_pt(u, v))

    return " ".join([
        f"M {pt(u_nose, w_nose)}",
        f"C {pt(102, 23)} {pt(116, 35.5)} {pt(u_peak, w_peak)}",
        f"C {pt(172, 35.5)} {pt(210, 33.5)} {pt(u_back, w_back)}",
        f"C {pt(251, 29.5)} {pt(255, 26)} {pt(u_end, w_end)}",
        f"L {pt(u_end, -w_end)}",
        f"C {pt(255, -26)} {pt(251, -29.5)} {pt(u_back, -w_back)}",
        f"C {pt(210, -33.5)} {pt(172, -35.5)} {pt(u_peak, -w_peak)}",
        f"C {pt(116, -35.5)} {pt(102, -23)} {pt(u_nose, -w_nose)}",
        "Z",
    ])


def make_grip_bands_svg() -> str:
    """Drie strakke, afgeronde gripringen netjes binnen het middendeel van de houder."""
    bands = [
        (138.0, 148.0, 29.5),
        (160.0, 170.0, 29.5),
        (182.0, 192.0, 28.5),
    ]
    paths = []
    for u0, u1, hw in bands:
        poly = [(u0, hw), (u1, hw), (u1, -hw), (u0, -hw)]
        d = rounded_poly_path(poly, radius=4.5)
        paths.append(f'  <path d="{d}" fill="#141A1E"/>')
    return svg_wrap("\n".join(paths))


def make_shaft_path() -> str:
    """Smaragdgroene schacht vanaf de houder tot en met de centrale vin-rib."""
    def pt(u: float, v: float) -> str:
        return fmt(dart_pt(u, v))

    return " ".join([
        f"M {pt(252, 22.5)}",
        f"C {pt(286, 20.0)} {pt(320, 15.5)} {pt(354, 12.0)}",
        f"L {pt(532, 9.0)}",
        f"Q {pt(552, 0.0)} {pt(532, -9.0)}",
        f"L {pt(354, -12.0)}",
        f"C {pt(320, -15.5)} {pt(286, -20.0)} {pt(252, -22.5)}",
        "Z",
    ])


def make_flights_svg() -> str:
    """Twee gestroomlijnde, geometrische robijnrode glasvinnen langs de schacht."""
    wing_top = [
        (334.0, 14.5),
        (414.0, 106.0),
        (522.0, 88.0),
        (532.0, 14.5),
    ]
    wing_bot = [(u, -v) for u, v in wing_top]
    d1 = rounded_poly_path(wing_top, radius=16.0)
    d2 = rounded_poly_path(wing_bot, radius=16.0)
    return svg_wrap(
        f'  <path d="{d1}" fill="#E63338"/>\n'
        f'  <path d="{d2}" fill="#E63338"/>'
    )


def make_needle_path() -> str:
    """Stevige metalen dartpunt die precies in het midden van de roos landt."""
    return symmetric_dart_shape(
        [(0.0, 4.5), (10.0, 5.5), (94.0, 12.8)],
        tip_round=6.0,
        tail_round=0.0,
    )


def build_assets(assets_dir: str) -> None:
    os.makedirs(assets_dir, exist_ok=True)
    files = {
        "buitenring.svg": svg_wrap(
            f'  <path d="{ring_path(CX, CY, 368.0, 272.0)}" fill-rule="evenodd" fill="#139151"/>'
        ),
        "glasschijf.svg": svg_wrap(
            f'  <circle cx="{CX:.2f}" cy="{CY:.2f}" r="272.00" fill="#FFFFFF"/>'
        ),
        "binnenring.svg": svg_wrap(
            f'  <path d="{ring_path(CX, CY, 176.0, 136.0)}" fill-rule="evenodd" fill="#149654"/>'
        ),
        "roos.svg": svg_wrap(
            f'  <circle cx="{CX:.2f}" cy="{CY:.2f}" r="66.00" fill="#E63237"/>'
        ),
        "pijl-punt.svg": svg_wrap(
            f'  <path d="{make_needle_path()}" fill="#54606A"/>'
        ),
        "pijl-houder.svg": svg_wrap(
            f'  <path d="{make_barrel_path()}" fill="#283138"/>'
        ),
        "pijl-grip.svg": make_grip_bands_svg(),
        "pijl-schacht.svg": svg_wrap(
            f'  <path d="{make_shaft_path()}" fill="#128C4F"/>'
        ),
        "pijl-vinnen.svg": make_flights_svg(),
    }
    for name, content in files.items():
        with open(os.path.join(assets_dir, name), "w", encoding="utf-8") as f:
            f.write(content)


def build_icon_json() -> dict:
    """Icon Composer-definitie (compatibel met Xcode 26 & 27, volledig Liquid Glass op iOS 26/27)."""
    return {
        "color-space-for-untagged-svg-colors": "display-p3",
        "fill-specializations": [
            {
                "value": {
                    "linear-gradient": [
                        "display-p3:0.97255,0.98824,0.98039,1.00000",
                        "display-p3:0.86667,0.92549,0.89412,1.00000",
                    ]
                }
            },
            {
                "appearance": "dark",
                "value": {
                    "linear-gradient": [
                        "display-p3:0.09412,0.12549,0.10980,1.00000",
                        "display-p3:0.04314,0.06275,0.05098,1.00000",
                    ]
                }
            },
            {
                "appearance": "tinted",
                "value": "automatic",
            },
        ],
        # Groepen van voor naar achter (index 0 ligt bovenop)
        "groups": [
            {
                "name": "PijlVinnen",
                "lighting": "individual",
                "specular": True,
                "shadow": {
                    "kind": "neutral",
                    "opacity": 0.45,
                },
                "translucency": {
                    "enabled": True,
                    "value": 0.45,
                },
                "layers": [
                    {
                        "name": "pijl-schacht",
                        "image-name": "pijl-schacht.svg",
                        "glass": True,
                        "fill-specializations": [
                            {
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.13333,0.69804,0.41961,1.00000",
                                        "display-p3:0.05098,0.47059,0.26275,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "dark",
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.20000,0.81569,0.50196,1.00000",
                                        "display-p3:0.09020,0.58039,0.34118,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "tinted",
                                "value": {
                                    "solid": "extended-gray:0.90000,1.00000"
                                }
                            },
                        ],
                    },
                    {
                        "name": "pijl-vinnen",
                        "image-name": "pijl-vinnen.svg",
                        "glass": True,
                        "fill-specializations": [
                            {
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.96863,0.30588,0.29804,1.00000",
                                        "display-p3:0.83137,0.14118,0.16863,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "dark",
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:1.00000,0.36078,0.34118,1.00000",
                                        "display-p3:0.86275,0.18039,0.20784,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "tinted",
                                "value": {
                                    "solid": "extended-gray:1.00000,1.00000"
                                }
                            },
                        ],
                    },
                ],
            },
            {
                "name": "PijlHouder",
                "lighting": "combined",
                "specular": True,
                "shadow": {
                    "kind": "neutral",
                    "opacity": 0.5,
                },
                "translucency": {
                    "enabled": False,
                    "value": 0.15,
                },
                "layers": [
                    {
                        "name": "pijl-grip",
                        "image-name": "pijl-grip.svg",
                        "glass": False,
                        "fill-specializations": [
                            {
                                "value": {
                                    "solid": "display-p3:0.08627,0.10588,0.12157,1.00000"
                                }
                            },
                            {
                                "appearance": "dark",
                                "value": {
                                    "solid": "display-p3:0.27843,0.32549,0.36471,1.00000"
                                }
                            },
                            {
                                "appearance": "tinted",
                                "value": {
                                    "solid": "extended-gray:0.62000,1.00000"
                                }
                            },
                        ],
                    },
                    {
                        "name": "pijl-houder",
                        "image-name": "pijl-houder.svg",
                        "glass": True,
                        "fill-specializations": [
                            {
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.32549,0.36863,0.40784,1.00000",
                                        "display-p3:0.13333,0.16078,0.18824,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "dark",
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.78431,0.83137,0.87059,1.00000",
                                        "display-p3:0.43922,0.49804,0.54902,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "tinted",
                                "value": {
                                    "solid": "extended-gray:0.94000,1.00000"
                                }
                            },
                        ],
                    },
                    {
                        "name": "pijl-punt",
                        "image-name": "pijl-punt.svg",
                        "glass": True,
                        "fill-specializations": [
                            {
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.56078,0.61176,0.65098,1.00000",
                                        "display-p3:0.27451,0.31765,0.35294,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "dark",
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.92157,0.94902,0.96863,1.00000",
                                        "display-p3:0.65882,0.71765,0.76078,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "tinted",
                                "value": {
                                    "solid": "extended-gray:1.00000,1.00000"
                                }
                            },
                        ],
                    },
                ],
            },
            {
                "name": "RoosEnBinnenring",
                "lighting": "individual",
                "specular": True,
                "shadow": {
                    "kind": "layer-color",
                    "opacity": 0.42,
                },
                "translucency": {
                    "enabled": True,
                    "value": 0.35,
                },
                "layers": [
                    {
                        "name": "roos",
                        "image-name": "roos.svg",
                        "glass": True,
                        "fill-specializations": [
                            {
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.96078,0.28235,0.27843,1.00000",
                                        "display-p3:0.83922,0.14118,0.16471,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "dark",
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.99216,0.34118,0.32941,1.00000",
                                        "display-p3:0.86275,0.17255,0.19608,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "tinted",
                                "value": {
                                    "solid": "extended-gray:1.00000,1.00000"
                                }
                            },
                        ],
                    },
                    {
                        "name": "binnenring",
                        "image-name": "binnenring.svg",
                        "glass": True,
                        "fill-specializations": [
                            {
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.14118,0.70196,0.42353,1.00000",
                                        "display-p3:0.06667,0.50980,0.29020,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "dark",
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.20000,0.80000,0.50196,1.00000",
                                        "display-p3:0.10196,0.60000,0.34902,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "tinted",
                                "value": {
                                    "solid": "extended-gray:0.78000,1.00000"
                                }
                            },
                        ],
                    },
                ],
            },
            {
                "name": "DartbordBasis",
                "lighting": "individual",
                "specular": True,
                "shadow": {
                    "kind": "layer-color",
                    "opacity": 0.35,
                },
                "translucency": {
                    "enabled": True,
                    "value": 0.42,
                },
                "layers": [
                    {
                        "name": "buitenring",
                        "image-name": "buitenring.svg",
                        "glass": True,
                        "fill-specializations": [
                            {
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.12941,0.67843,0.40784,1.00000",
                                        "display-p3:0.05490,0.47843,0.27059,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "dark",
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.18039,0.78039,0.48235,1.00000",
                                        "display-p3:0.08627,0.56078,0.32157,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "tinted",
                                "value": {
                                    "solid": "extended-gray:0.68000,1.00000"
                                }
                            },
                        ],
                    },
                    {
                        "name": "glasschijf",
                        "image-name": "glasschijf.svg",
                        "glass": True,
                        "opacity-specializations": [
                            {"value": 0.72},
                            {"appearance": "dark", "value": 0.52},
                            {"appearance": "tinted", "value": 0.28},
                        ],
                        "fill-specializations": [
                            {
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:1.00000,1.00000,1.00000,1.00000",
                                        "display-p3:0.90196,0.94902,0.92157,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "dark",
                                "value": {
                                    "linear-gradient": [
                                        "display-p3:0.20000,0.26275,0.23137,1.00000",
                                        "display-p3:0.11765,0.16078,0.14118,1.00000",
                                    ]
                                }
                            },
                            {
                                "appearance": "tinted",
                                "value": {
                                    "solid": "extended-gray:0.35000,1.00000"
                                }
                            },
                        ],
                    },
                ],
            },
        ],
        "supported-platforms": {
            "squares": "shared",
        },
    }


def main() -> None:
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "apple/Darts/AppIcon.icon"
    os.makedirs(out_dir, exist_ok=True)
    build_assets(os.path.join(out_dir, "Assets"))
    doc = build_icon_json()
    json_path = os.path.join(out_dir, "icon.json")
    with open(json_path, "w", encoding="utf-8") as f:
        json.dump(doc, f, indent=2, sort_keys=True)
        f.write("\n")
    print("Gelaagd Liquid Glass-icoon gemaakt:", out_dir)


if __name__ == "__main__":
    main()
