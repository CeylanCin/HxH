# Generates Config.Combat.Animations.Poses for the full-body M1 string.
# Planted feet are given in the character's own space (x right, forward, foot yaw, lift) and solved
# with a 3D two-bone IK on the default R15 dummy (ik3d.py), so they stay put while the hips turn.
# Kicking legs are given as direct angles ("raw").
#
# Usage (needs numpy):  python genposes.py <extra import path or .> <out Poses.lua> <out compact.txt>
# Then paste the Poses table from the .lua output over Config.Combat.Animations.Poses.
# The compact .txt is for quick previews in a Studio playtest. Not part of the game build.
#
# Reference (owner clips, 2026-10-24): punches come from a big coil (torso turned away, fist cocked
# by the ear), then a full turn into a side-on strike: straight arm at shoulder height, the other
# arm folded tight on the chest, a wide deep stance with the rear leg long.
import sys, os
sys.path.insert(0, sys.argv[1]); sys.path.insert(0, os.path.dirname(__file__))
from ik3d import leg

def body(drop, hips, torso, head, larm, lelbow, rarm, relbow, left, right, lhand=(-10, 0, 0), rhand=(-10, 0, 0)):
    p = {"RootOffset": (0, -drop, 0), "LowerTorso": hips, "UpperTorso": torso, "Head": head,
         "LeftUpperArm": larm, "LeftLowerArm": (lelbow, 0, 0), "LeftHand": lhand,
         "RightUpperArm": rarm, "RightLowerArm": (relbow, 0, 0), "RightHand": rhand}
    for side, spec in (("Left", left), ("Right", right)):
        if spec[0] == "plant":
            t, k, f = leg(side, hips, drop, spec[1:])
        else:
            t, k, f = spec[1], (spec[2], 0, 0), spec[3]
        p[side + "UpperLeg"], p[side + "LowerLeg"], p[side + "Foot"] = t, k, f
    return p

def upper(torso, head, larm, lelbow, rarm, relbow):
    """Upper body only (the combat idle): legs and hips stay with Roblox's walk and idle."""
    return {"UpperTorso": torso, "Head": head,
            "LeftUpperArm": larm, "LeftLowerArm": (lelbow, 0, 0), "LeftHand": (-10, 0, 0),
            "RightUpperArm": rarm, "RightLowerArm": (relbow, 0, 0), "RightHand": (-10, 0, 0)}

# Orthodox stance: left foot forward pointing almost at the target, right foot back and turned out.
LF = ("plant", -0.45, 0.6, -10)
RF = ("plant", 0.6, -0.55, -45)
# Tight boxing guard: both fists at the chin, elbows down.
GL, GLE, GR, GRE = (62, 0, 26), 118, (55, 0, -30), 128
P = {}
P["Guard"] = body(0.22, (-3, -25, 0), (-10, 14, 0), (6, 10, 0), GL, GLE, GR, GRE, LF, RF)
# A small dip after each move, so it settles into the guard instead of stopping dead.
P["Settle"] = body(0.27, (-5, -22, 0), (-13, 12, 0), (8, 9, 0), (60, 0, 24), 120, (53, 0, -28), 130, LF, RF)

# 1. Lunging left jab: coil right, then a long step in; the body turns side-on so the lead shoulder
#    points at the target, the lead arm shoots straight, the rear fist stays folded on the chest.
P["JabWindup"] = body(0.3, (-5, -40, 0), (-8, 6, 0), (8, 32, 0), (48, 0, 20), 125, (50, 0, -32), 130, LF, RF)
P["JabImpact"] = body(0.42, (-12, -58, 0), (-12, -12, 0), (14, 62, 0), (88, 0, -66), 2, (40, 0, -48), 132,
                      ("plant", -0.35, 1.4, -10), ("plant", 0.55, -0.8, -60), lhand=(0, 0, 0))
P["JabFollow"] = body(0.44, (-13, -62, 0), (-14, -14, 0), (14, 66, 0), (90, 0, -70), 0, (40, 0, -50), 132,
                      ("plant", -0.35, 1.45, -10), ("plant", 0.55, -0.8, -60), lhand=(0, 0, 0))
P["JabRecoil"] = body(0.34, (-8, -42, 0), (-12, 0, 0), (10, 40, 0), (72, 0, -20), 70, (45, 0, -38), 130,
                      ("plant", -0.4, 1.05, -10), ("plant", 0.58, -0.65, -52))

# 2. Right cross: the fist cocks back by the ear while the body coils away, then the hips and
#    shoulders turn all the way through: side-on the other way, rear heel up and pivoting.
P["CrossWindup"] = body(0.28, (-3, -48, 0), (-6, -16, 0), (6, 60, 0), (62, 0, 22), 112, (25, 0, 58), 140, LF, RF)
P["CrossImpact"] = body(0.38, (-10, 48, 0), (-14, 26, 0), (12, -70, 0), (38, 0, 48), 132, (88, 0, 70), 2,
                        ("plant", -0.45, 0.72, -15), ("plant", 0.5, -0.55, 5, 0.16), rhand=(0, 0, 0))
P["CrossFollow"] = body(0.4, (-11, 54, 0), (-15, 28, 0), (12, -74, 0), (38, 0, 50), 132, (90, 0, 74), 0,
                        ("plant", -0.45, 0.72, -15), ("plant", 0.5, -0.55, 10, 0.18), rhand=(0, 0, 0))
P["CrossRecoil"] = body(0.3, (-6, 15, 0), (-12, 14, 0), (8, -26, 0), (52, 0, 32), 122, (70, 0, 25), 75, LF,
                        ("plant", 0.55, -0.55, -25, 0.05))

# 3. Left roundhouse kick to the body: weight onto the rear leg, lead knee chambers, the hips turn
#    over on the pivoting support foot and the shin whips across; the upper body leans away.
P["KickLWindup"] = body(0.22, (6, -15, 0), (-4, 18, 0), (6, 4, 0), (35, 0, -20), 60, (58, 0, -22), 122,
                        ("raw", (72, 15, -12), -105, (25, 0, 0)), ("plant", 0.45, -0.2, -40))
P["KickLImpact"] = body(0.12, (8, -75, 0), (-4, 40, -24), (8, 22, 0), (15, 0, -35), 35, (62, 0, -18), 120,
                        ("raw", (28, 0, -80), -8, (10, 0, 0)), ("plant", 0.4, 0.0, -90))
P["KickLFollow"] = body(0.12, (8, -82, 0), (-4, 44, -26), (8, 26, 0), (12, 0, -38), 30, (62, 0, -18), 120,
                        ("raw", (24, 0, -84), -6, (10, 0, 0)), ("plant", 0.4, 0.0, -95))
P["KickLRecoil"] = body(0.2, (4, -35, 0), (-6, 25, -8), (6, 12, 0), (40, 0, -10), 80, (55, 0, -22), 122,
                        ("raw", (60, -10, -30), -95, (25, 0, 0)), ("plant", 0.45, -0.2, -55))

# 4. Right crouching body hook: coil low and away, then rip the hips through with a deep lean and
#    hook up under the ribs.
WL, WR = ("plant", -0.6, 0.95, -10), ("plant", 0.7, -0.7, -45)
P["BodyWindup"] = body(0.5, (-12, -45, 0), (-16, -14, -6), (24, 52, 0), (62, 0, 26), 118, (10, 0, 45), 100, WL, WR)
P["BodyImpact"] = body(0.56, (-14, 40, 0), (-26, 28, 12), (32, -62, 0), (40, 0, 40), 128, (45, 40, 55), 70,
                       ("plant", -0.6, 0.72, -10), ("plant", 0.6, -0.6, -5, 0.12), rhand=(0, 0, 0))
P["BodyFollow"] = body(0.56, (-14, 48, 0), (-28, 32, 12), (32, -68, 0), (40, 0, 40), 128, (52, 52, 52), 70,
                       ("plant", -0.6, 0.72, -10), ("plant", 0.6, -0.6, 0, 0.12), rhand=(0, 0, 0))
P["BodyRecoil"] = body(0.36, (-7, 0, 0), (-15, 10, 4), (12, -6, 0), (58, 0, 26), 118, (45, 10, 15), 105, LF, RF)

# 5. Finisher: high right roundhouse (rear leg). The knee chambers high, the hips turn all the way
#    over on the pivoting lead foot, the body leans back and away and the arms swing for balance.
P["KickRWindup"] = body(0.2, (4, 25, 0), (4, 5, 10), (4, -24, 0), (70, 0, 10), 90, (10, 0, 30), 35,
                        ("plant", -0.4, 0.3, 20), ("raw", (85, -10, 25), -110, (30, 0, 0)))
P["KickRImpact"] = body(0.06, (10, 88, 0), (6, -58, 32), (6, -28, 0), (55, 0, 25), 100, (-10, 0, 40), 20,
                        ("plant", -0.35, 0.2, 85), ("raw", (22, 0, 120), -4, (10, 0, 0)))
P["KickRFollow"] = body(0.06, (10, 95, 0), (6, -62, 34), (6, -30, 0), (55, 0, 25), 100, (-14, 0, 42), 20,
                        ("plant", -0.35, 0.2, 90), ("raw", (18, 0, 124), -4, (10, 0, 0)))
P["KickRRecoil"] = body(0.16, (6, 45, 0), (0, -20, 14), (6, -18, 0), (65, 0, 15), 95, (20, 0, 30), 60,
                        ("plant", -0.38, 0.25, 40), ("raw", (75, -10, 30), -110, (30, 0, 0)))
P["KickRLand"] = body(0.3, (-5, -10, 0), (-12, 8, 0), (8, 2, 0), (62, 0, 24), 116, (50, 0, -20), 120,
                      ("plant", -0.45, 0.5, 0), ("plant", 0.55, -0.4, -30))

# Reactions (right-side hit; HitStun_B mirrors them): knocked back a half step, head and chest snap
# back and turn away, knees give.
BL, BR = ("plant", -0.45, 0.25, -10), ("plant", 0.6, -0.85, -40)
P["FlinchSnap"] = body(0.24, (12, -20, 4), (16, -16, 7), (20, -12, 0), (35, 0, -24), 70, (25, 0, 30), 55, BL, BR)
P["FlinchHold"] = body(0.22, (8, -15, 3), (10, -11, 4), (10, -6, 0), (40, 0, -20), 85, (35, 0, 22), 75, BL, BR)
HL, HR = ("plant", -0.5, 0.15, -10), ("plant", 0.6, -1.05, -30)
P["HeavySnap"] = body(0.38, (16, 0, 0), (26, 8, 0), (30, 0, 0), (50, 0, -62), 30, (50, 0, 62), 30, HL, HR)
P["HeavyHold"] = body(0.34, (11, 0, 0), (17, 6, 0), (18, 0, 0), (45, 0, -50), 45, (45, 0, 50), 45, HL, HR)

# Combat idle (upper body only, loops between attacks): a slow breath in the guard.
P["GuardIdleA"] = upper((-8, 8, 0), (5, 6, 0), GL, GLE, GR, GRE)
P["GuardIdleB"] = upper((-11, 10, 0), (7, 5, 0), (60, 0, 25), 122, (53, 0, -29), 131)

def fmt(x):
    return "%g" % (x + 0.0 if x != 0 else 0)

def v3(t):
    return "Vector3.new(%s)" % ", ".join(fmt(x) for x in t)

ORDER = ["RootOffset", "LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand",
         "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
         "RightUpperLeg", "RightLowerLeg", "RightFoot"]
lines = ["\tPoses = {", "\t\tNeutral = {},"]
for name, p in P.items():
    lines.append("\t\t%s = {" % name)
    groups = [("RootOffset", "LowerTorso"), ("UpperTorso", "Head"),
              ("LeftUpperArm", "LeftLowerArm", "LeftHand"), ("RightUpperArm", "RightLowerArm", "RightHand"),
              ("LeftUpperLeg", "LeftLowerLeg", "LeftFoot"), ("RightUpperLeg", "RightLowerLeg", "RightFoot")]
    for group in groups:
        present = [j for j in group if j in p]
        if present:
            lines.append("\t\t\t" + " ".join("%s = %s," % (j, v3(p[j])) for j in present))
    lines.append("\t\t},")
lines.append("\t},")
open(sys.argv[2], "w", newline="\n").write("\n".join(lines) + "\n")

short = {"RootOffset": "RO", "LowerTorso": "LT", "UpperTorso": "UT", "Head": "H", "LeftUpperArm": "LUA", "LeftLowerArm": "LLA", "LeftHand": "LH",
         "RightUpperArm": "RUA", "RightLowerArm": "RLA", "RightHand": "RH", "LeftUpperLeg": "LUL", "LeftLowerLeg": "LLL", "LeftFoot": "LF",
         "RightUpperLeg": "RUL", "RightLowerLeg": "RLL", "RightFoot": "RF"}
rows = [name + ":" + ";".join(short[j] + "=" + ",".join(fmt(x) for x in p[j]) for j in ORDER if j in p) for name, p in P.items()]
open(sys.argv[3], "w", newline="\n").write("\n".join(rows))
print(len(P), "poses")
