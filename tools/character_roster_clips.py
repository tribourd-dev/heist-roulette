"""Shared performance clips for the customization preview and gameplay."""
from math import pi, sin


CLIP_USES = {
    "preview_inspect": ("customization", "Looks down, checks both sides, returns to neutral."),
    "preview_equip": ("customization", "Brief nod and open-hand reveal."),
    "run": ("locomotion", "Fast in-place stride."),
    "sneak": ("locomotion", "Low, deliberate in-place steps."),
    "interact": ("interaction", "Reach, grip and retract with the right hand."),
    "tool_use": ("interaction", "Brace and make a short right-hand tool stroke."),
    "wave": ("emote", "Open-hand greeting."),
    "celebrate": ("emote", "Hands up with a grin and a double bounce."),
    "startled": ("reaction", "Recoil, wide eyes and a blink on recovery."),
}
EVENTS = {
    "preview_equip": {"reveal": 15},
    "interact": {"grip": 16},
    "tool_use": {"contact": 14},
}


def author_roster_clips(kit, character):
    author = kit.Author(character)
    begin, key, face, mitt = author.begin, author.k, author.face, author.mitt

    begin("preview_inspect", 72)
    for frame, pitch, yaw, gaze in ((12, 12, 0, (0, -1.1, 0)),
                                    (28, 5, -18, (1.1, -.6, 0)),
                                    (46, 0, 15, (-1.0, 0, 0)),
                                    (62, 0, 0, (0, 0, 0))):
        key("head", frame, rot=(pitch, yaw, 0))
        key("torso", frame, rot=(0, yaw * .28, 0))
        key("ctrl_gaze", frame, loc=gaze)
    face(28, mouth_skew=.44)
    face(46, mouth_smile=.25, mouth_skew=0)
    face(67, mouth_smile=0)

    begin("preview_equip", 36)
    key("head", 9, rot=(12, 0, 0), loc=(0, -.025, 0))
    key("head", 17, rot=(-9, 0, -4), loc=(0, .04, 0))
    key("head", 34, rot=(0, 0, 0), loc=(0, 0, 0))
    for side, sign in kit.SIDES:
        key("mitt_" + side, 17, loc=(sign * .13, .12, -.08), rot=(0, 0, sign * 25))
        key("mitt_" + side, 34, loc=(0, 0, 0), rot=(0, 0, 0))
        mitt(side, 17, open=.8)
        mitt(side, 34, open=0)
    face(17, mouth_smile=.7)
    face(34, mouth_smile=0)

    for name, length, stride, step, crouch, lean in (
        ("run", 16, .29, .16, 0, -14),
        ("sneak", 36, .17, .040, -.055, -6),
    ):
        begin(name, length, loop=True)
        for i in range(0, length + 1, length // 4):
            phase = sin(2 * pi * i / length)
            frame = 1 + i
            bob = abs(phase) * step * .34
            key("torso", frame, loc=(0, crouch + bob, 0), rot=(lean, 0, phase * 4))
            key("head", frame, loc=(0, crouch + bob, -.035), rot=(lean * .4, 0, -phase * 2))
            for side, sign in kit.SIDES:
                cycle = phase * sign
                key("foot_" + side, frame, loc=(0, max(0, cycle) * step, -cycle * stride))
                key("mitt_" + side, frame, loc=(sign * .045, crouch * .65, cycle * stride * .72),
                    rot=(cycle * 22, 0, sign * 8))

    begin("interact", 34)
    for frame, reach, lift, grip in ((8, .24, .12, 0), (16, .46, .24, 1),
                                     (24, .23, .14, 1), (34, 0, 0, 0)):
        key("mitt_r", frame, loc=(-reach * .24, lift, -reach), rot=(0, 0, reach * 40))
        key("head", frame, rot=(reach * 19, reach * 8, 0))
        mitt("r", frame, grip=grip, open=(1 - grip) * reach * 2)

    begin("tool_use", 30)
    for frame, reach, turn, grip in ((8, .16, -18, 1), (14, .44, 21, 1),
                                     (20, .28, 8, 1), (30, 0, 0, 0)):
        key("mitt_r", frame, loc=(-reach * .18, reach * .6, -reach), rot=(turn, 0, 0))
        key("torso", frame, rot=(-reach * 22, turn * .25, 0))
        key("head", frame, rot=(reach * 12, 0, 0))
        mitt("r", frame, grip=grip)

    begin("wave", 60)
    for frame, tilt in ((12, 20), (20, -24), (28, 24), (36, -24), (44, 20)):
        key("mitt_r", frame, loc=(.10, .49, -.14), rot=(0, -15, tilt))
        mitt("r", frame, open=1)
    key("mitt_r", 58, loc=(0, 0, 0), rot=(0, 0, 0))
    mitt("r", 58, open=0)
    face(12, mouth_smile=.75)
    face(58, mouth_smile=0)

    begin("celebrate", 56)
    for frame, lift, pose in ((8, -.06, .1), (17, .17, 1), (26, 0, .75),
                               (36, .12, 1), (46, 0, .35), (56, 0, 0)):
        key("torso", frame, loc=(0, lift, 0), scale=(1 - lift * .17, 1 + lift * .17, 1))
        key("head", frame, loc=(0, lift, 0), rot=(-pose * 12, 0, pose * 6))
        face(frame, mouth_open=pose * .38, mouth_smile=pose)
        for side, sign in kit.SIDES:
            key("foot_" + side, frame, loc=(0, max(0, lift), sign * lift * .2))
            key("mitt_" + side, frame, loc=(sign * pose * .12, max(0, lift) + pose * .42, -.13 * pose))
            mitt(side, frame, grip=pose * .8)

    begin("startled", 44)
    for frame, recoil, blink in ((5, 1, 0), (11, .8, 0), (19, .32, 0),
                                  (23, .23, 1), (28, .12, 0), (44, 0, 0)):
        key("head", frame, loc=(0, .072 * recoil, .11 * recoil), rot=(-18 * recoil, 0, 6 * recoil))
        key("torso", frame, rot=(14 * recoil, 0, 0))
        face(frame, blink_l=blink, blink_r=blink, mouth_open=recoil * .85)
        for side, sign in kit.SIDES:
            key("eye_" + side, frame, scale=1 + .16 * recoil)
            key("mitt_" + side, frame, loc=(sign * .14 * recoil, .15 * recoil, -.12 * recoil))
            mitt(side, frame, open=recoil)
    author.end()
    return author.clips
