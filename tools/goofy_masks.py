"""Interchangeable face pieces for the novelty masks."""
from itertools import combinations, product


SHELLS = ("goofball", "lunchbox")
SLOTS = {
    "brows": ("alarm", "unibrow", "confused"),
    "nose": ("squeaker", "pickle", "button"),
    "mouth": ("bucktooth", "duckbill", "gasp"),
}
PRESETS = {
    "blinker": ("goofball", ("alarm", "squeaker", "bucktooth"), ("#594084", "#ffffff", "#f9b6ee", "#ed4079", "#262039")),
    "foreman": ("lunchbox", ("unibrow", "button", "gasp"), ("#55764a", "#fff4cf", "#332322", "#f17d39", "#3b2832")),
    "gulper": ("goofball", ("confused", "button", "duckbill"), ("#835752", "#fff5dd", "#413139", "#e46f59", "#ffae3b")),
    "mix": ("lunchbox", ("alarm", "pickle", "bucktooth"), ("#25646d", "#fff2da", "#f4a2bd", "#b9d468", "#192d37")),
}
DEFAULT_COLORS = {
    "shell": "#66498e", "eyes": "#fff8df", "brows": "#301c2e", "nose": "#ed4079", "mouth": "#44233b",
}


def customize_appearance(appearance, preset):
    style, choices, colors = PRESETS[preset]
    appearance["options"]["mask"] = style
    appearance["mask_parts"] = dict(zip(SLOTS, choices))
    appearance["mask_colors"] = dict(zip(DEFAULT_COLORS, colors))


def add_goofy_masks(kit):
    existing = kit.mesh_table
    kit.FIXED_COLORS.update({"goofy_" + role: value for role, value in DEFAULT_COLORS.items()})
    kit.FIXED_COLORS["goofy_pupil"] = "#17222c"
    kit.FIXED_COLORS["goofy_tooth"] = "#fff5ce"
    e = kit.ellipsoid

    def shell(style):
        lunchbox = style == "lunchbox"
        radii = (.312, .306, .308) if lunchbox else (.299, .317, .307)
        parts = [e((0, .063, 0), radii, "goofy_shell", ev=.62 if lunchbox else 1.03,
                   eh=.68 if lunchbox else .9, nu=32, nv=20,
                   fn=lambda p: type(p)((p.x, max(p.y, -.156), p.z)))]
        for x, y, radius, drift in ((-.114, .154, .065, -.016), (.111, .139, .055, .020)):
            parts += [
                e((x, y, -.277), (radius, .052, .044), "goofy_eyes"),
                e((x + drift, y + .005, -.317), (.019, .024, .011), "goofy_pupil"),
            ]
        return parts

    def brows(choice):
        if choice == "unibrow":
            return [e((0, .242, -.239), (.178, .026, .053), "goofy_brows", ev=.5, rot=(0, 0, -6))]
        a, b, left, right = (24, -21, .242, .238) if choice == "alarm" else (5, -27, .231, .268)
        return [e((x, height, -.243), (.061, .016, .045), "goofy_brows", ev=.5, rot=(0, 0, yaw))
                for x, height, yaw in ((-.110, left, a), (.110, right, b))]

    def nose(choice):
        radii, tilt = {
            "squeaker": ((.049, .044, .052), 0),
            "pickle": ((.042, .024, .066), -19),
            "button": ((.033, .032, .039), 0),
        }[choice]
        return [e((0, .066, -.317), radii, "goofy_nose", ev=.83, rot=(0, 0, tilt))]

    def mouth(choice):
        if choice == "gasp":
            return [e((0, -.046, -.296), (.052, .045, .039), "goofy_mouth")]
        if choice == "duckbill":
            return [
                e((0, -.031, -.320), (.099, .026, .051), "goofy_mouth", ev=.55),
                e((0, -.059, -.323), (.080, .012, .037), "goofy_mouth", ev=.55),
            ]
        return [
            e((0, -.047, -.293), (.095, .041, .044), "goofy_mouth", ev=.55, rot=(0, 0, -8)),
            e((-.020, -.041, -.333), (.017, .023, .013), "goofy_tooth", ev=.33),
            e((.018, -.042, -.332), (.016, .021, .013), "goofy_tooth", ev=.33),
        ]

    def mesh_table(rest):
        pieces = [(f"mask__{style}", "headwear_fit_id", lambda style=style: shell(style), {}) for style in SHELLS]
        for slot, generate in (("brows", brows), ("nose", nose), ("mouth", mouth)):
            for option in SLOTS[slot]:
                pieces.append((f"mask_{slot}__{option}", "headwear_fit_id",
                               lambda option=option, generate=generate: generate(option), {}))
        return existing(rest) + pieces

    kit.mesh_table = mesh_table


def fit_parts(character, appearance, style):
    if style not in SHELLS:
        return []
    parts = []
    for slot, options in SLOTS.items():
        choice = appearance.get("mask_parts", {}).get(slot)
        if choice in options:
            parts.append(f"mask_{slot}__{choice}")
    for name in parts:
        character.meshes[name].hide_viewport = character.meshes[name].hide_render = False
    for role, default in DEFAULT_COLORS.items():
        character.set_color("goofy_" + role, appearance.get("mask_colors", {}).get(role, default))
    character.resolved["visible"].extend(parts)
    return parts


def check_combinations(kit, character, bvh):
    """All accessories share one rigid joint, so accessory intersections are pose-invariant."""
    objects = {}
    for slot, options in SLOTS.items():
        for value in options:
            name = f"mask_{slot}__{value}"
            obj = character.meshes[name]
            obj.hide_viewport = False
            objects[name] = obj
    kit.refresh(1)
    import bpy
    dg = bpy.context.evaluated_depsgraph_get()
    trees = {name: bvh(obj, dg) for name, obj in objects.items()}
    pairs = []
    total = 0
    for left, right in combinations(SLOTS, 2):
        for a, b in product(SLOTS[left], SLOTS[right]):
            first, second = f"mask_{left}__{a}", f"mask_{right}__{b}"
            total += 1
            if trees[first].overlap(trees[second]):
                pairs.append([first, second])
    return total, pairs


def update_catalog(catalog, describe):
    catalog["goofy_shells"] = list(SHELLS)
    catalog["mask_parts"] = {slot: ["none", *options] for slot, options in SLOTS.items()}
    catalog["mask_colors"] = DEFAULT_COLORS
    for style in SHELLS:
        part_id = "mask__" + style
        catalog["option_parts"]["mask"][style] = [part_id]
        catalog["parts"].append(describe(part_id, "mask", style, None, "headwear_fit_id", "m_" + part_id))
    for slot, variants in SLOTS.items():
        catalog["slots"]["mask_" + slot] = "Mask " + slot
        for value in variants:
            part_id = f"mask_{slot}__{value}"
            catalog["parts"].append(describe(part_id, "mask_" + slot, value, None, "headwear_fit_id", "m_" + part_id))
