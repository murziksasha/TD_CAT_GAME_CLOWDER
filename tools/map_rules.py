"""Geometry checks for alleys. The balance harness uses the same limits."""

import math

BAND_TARGETS = {"B": 1200.0, "B+": 1250.0, "I": 1100.0, "A": 1000.0, "E": 900.0}
LAND_FLOOR = 8 * math.pi * 20.0 ** 2


def route_length(points):
    return sum(
        math.hypot(b["x"] - a["x"], b["y"] - a["y"])
        for a, b in zip(points, points[1:])
    )


def segment_distance(point, a, b):
    dx, dy = b["x"] - a["x"], b["y"] - a["y"]
    denom = dx * dx + dy * dy
    if denom == 0:
        t = 0.0
    else:
        t = max(0.0, min(1.0, ((point[0] - a["x"]) * dx + (point[1] - a["y"]) * dy) / denom))
    return math.hypot(point[0] - (a["x"] + t * dx), point[1] - (a["y"] + t * dy))


def validate(data):
    """Return human-readable errors. An empty list means the alley matches the harness."""
    errors = []
    if not isinstance(data, dict):
        return ["map is not an object"]

    if data.get("map_revision") != 2:
        errors.append("map_revision must be 2")

    band = data.get("band")
    if band not in BAND_TARGETS:
        errors.append("band must be B, B+, I, A, or E")
        return errors

    if not str(data.get("lesson", "")).strip() and data.get("id") != "sunny_gutter":
        errors.append("lesson is empty")

    paths = data.get("paths") or []
    if not paths:
        errors.append("path needs at least two points")
        return errors

    measured = []
    for path in paths:
        points = path.get("points") or []
        if len(points) < 2:
            errors.append("path needs at least two points")
            continue
        measured.append(route_length(points))
    if not measured:
        return errors

    shortest = min(measured)
    target = BAND_TARGETS[band]
    if abs(shortest - target) > target * 0.05:
        errors.append("path length %.1f is outside %s (%.0f, plus or minus 5%%)" % (shortest, band, target))
    if abs(float(data.get("path_length", -1)) - shortest) >= 0.01:
        errors.append("path_length does not match the measured path")

    obstacles = data.get("obstacles") or []
    costs = sorted(o.get("cost") for o in obstacles)
    if len(obstacles) != 3 or costs != [50, 100, 150]:
        errors.append("needs three clutter pads costing 50, 100, and 150")
    if len({o.get("id") for o in obstacles}) != 3:
        errors.append("clutter ids must be unique")

    land_zones = data.get("placement_zones", {}).get("land", [])
    if not land_zones:
        errors.append("needs a land zone")
    else:
        area = sum(z.get("width", 0) * z.get("height", 0) for z in land_zones)
        if area < LAND_FLOOR:
            errors.append("land zone cannot hold eight cats")

    def clear_of_route(point):
        return all(
            segment_distance(point, a, b) >= 40.0
            for path in paths
            for a, b in zip(path["points"], path["points"][1:])
        )

    def clear_of_water(point):
        return all(
            math.hypot(point[0] - w["x"], point[1] - w["y"]) >= w.get("radius", 0) + 24.0
            for w in data.get("placement_zones", {}).get("water", [])
        )

    def clear_of_rect(point, obstacle):
        rect = obstacle["base"]
        return not (
            rect["x"] - 24 <= point[0] <= rect["x"] + rect["width"] + 24
            and rect["y"] - 24 <= point[1] <= rect["y"] + rect["height"] + 24
        )

    witnesses = []
    for x in range(30, 1250, 48):
        for y in range(30, 700, 48):
            point = (x, y)
            if clear_of_route(point) and clear_of_water(point) and all(clear_of_rect(point, o) for o in obstacles):
                if all(math.hypot(point[0] - q[0], point[1] - q[1]) >= 48 for q in witnesses):
                    witnesses.append(point)
    if len(witnesses) < 8:
        errors.append("fewer than eight clear spots for cats")

    for obstacle in obstacles:
        if "base" not in obstacle:
            errors.append("clutter is missing a base")
            continue
        rect = obstacle["base"]
        pad = (rect["x"] + rect["width"] / 2, rect["y"] + rect["height"] / 2)
        if not (clear_of_route(pad) and clear_of_water(pad)):
            errors.append("%s sits on the path or the water" % obstacle.get("id", "clutter"))

    return errors
