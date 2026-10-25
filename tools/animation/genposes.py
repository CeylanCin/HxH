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
from armik import arm

def body(drop, hips, torso, head, larm, lelbow, rarm, relbow, left, right, lhand=(-10, 0, 0), rhand=(-10, 0, 0), shift=(0, 0)):
    """shift = (x, z) displacement of the hips in root space (+x right, +z back): a sway with planted feet."""
    p = {"RootOffset": (shift[0], -drop, shift[1]), "LowerTorso": hips, "UpperTorso": torso, "Head": head,
         "LeftUpperArm": larm, "LeftLowerArm": (lelbow, 0, 0), "LeftHand": lhand,
         "RightUpperArm": rarm, "RightLowerArm": (relbow, 0, 0), "RightHand": rhand}
    for side, spec in (("Left", left), ("Right", right)):
        if spec[0] == "plant":
            t, k, f = leg(side, hips, drop, spec[1:], shift)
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

# Block (combat phase 2, owner design): a boxing high guard. Elbows tucked in front of the ribs,
# forearms up, both fists in front of the chin and mouth, chin tucked down behind them, a forward
# lean. The arms are an upper-body slot (BlockHold) so walking keeps the legs; the crouched legs
# are a separate stance slot (BlockStance) that only plays while standing still.
# Arms are solved from target points (UpperTorso space, X right, Y up, Z back) with armik.py:
# the R15 upper arm hangs outward at rest, so hand-picked "X + elbow ~ 180" angles put the
# forearms beside the head instead of in front of it (first attempt, rejected in Studio).
def guard_upper(torso, head, lelbow, lfist, relbow, rfist):
    la, le, _ = arm("Left", lelbow, lfist)
    ra, re, _ = arm("Right", relbow, rfist)
    return upper(torso, head, la, le, ra, re)

P["BlockGuardA"] = guard_upper((-18, 6, 0), (-2, 4, 0), (-0.62, 0.22, -0.78), (-0.42, 1.17, -1.02), (0.64, 0.18, -0.72), (0.44, 1.13, -0.96))
P["BlockGuardB"] = guard_upper((-20, 7, 0), (-1, 4, 0), (-0.62, 0.17, -0.80), (-0.43, 1.12, -1.04), (0.64, 0.13, -0.74), (0.45, 1.08, -0.98))
# A blocked hit knocks the guard back into the face: torso straightens, head snaps back, fists pushed in.
P["BlockRecoil"] = guard_upper((-8, 2, 0), (10, 0, 0), (-0.58, 0.32, -0.60), (-0.38, 1.27, -0.80), (0.60, 0.28, -0.55), (0.40, 1.23, -0.76))
P["BlockRecoilHold"] = guard_upper((-13, 4, 0), (4, 2, 0), (-0.60, 0.27, -0.70), (-0.40, 1.22, -0.92), (0.62, 0.23, -0.64), (0.42, 1.18, -0.87))

def stance(drop, hips, left, right):
    """Hips and legs only (the block stance): the upper body comes from the guard slot."""
    p = {"RootOffset": (0, -drop, 0), "LowerTorso": hips}
    for side, spec in (("Left", left), ("Right", right)):
        t, k, f = leg(side, hips, drop, spec[1:])
        p[side + "UpperLeg"], p[side + "LowerLeg"], p[side + "Foot"] = t, k, f
    return p

# Squarer than the fighting stance (hips turned less), knees bent a little more.
SL, SR = ("plant", -0.5, 0.45, -8), ("plant", 0.6, -0.5, -32)
P["BlockStanceA"] = stance(0.3, (-4, -14, 0), SL, SR)
P["BlockStanceB"] = stance(0.34, (-5, -13, 0), SL, SR)

# Guard broken: the arms are knocked wide open, the body staggers back a step on bent knees, then
# sways and hangs open (clearly punishable) until it recovers into the fighting guard at the end.
KL, KR = ("plant", -0.5, 0.2, -10), ("plant", 0.65, -1.0, -30)
P["GuardBrokenSnap"] = body(0.34, (14, -8, 4), (22, -10, 8), (26, -6, 0), (62, 0, -74), 30, (60, 0, 72), 34, KL, KR)
P["GuardBrokenSway"] = body(0.4, (10, 6, -3), (16, 8, -6), (18, 6, 0), (42, 0, -58), 50, (46, 0, 55), 45, KL, KR)
P["GuardBrokenHold"] = body(0.37, (9, -2, 2), (13, -4, 3), (13, -2, 0), (36, 0, -46), 56, (38, 0, 45), 55, KL, KR)

# M2 heavy attack (combat phase 3 animations): a committed right HAYMAKER (a wide overhand-style
# straight thrown from far behind the body). The windup coils the whole body away until the right
# arm points straight back from the target (torso turned about -90, arm out sideways), in a deep
# wide stance. A slight rise at the end of the windup is the visible tension. Then the hips and
# torso whip through about 85 degrees, the arm sweeps round in a long arc and ends straight at
# shoulder height, in a deep lunge with the rear heel lifting and the head counter-turned.
# The recovery is slow: a heavy exhale, not a snap back to guard.
ML, MR = ("plant", -0.65, 0.55, -10), ("plant", 0.8, -0.8, -50)
P["M2Windup"] = body(0.52, (-6, -62, 0), (-12, -26, 4), (8, 70, 0), (55, 0, 20), 112, (30, 0, 86), 35, ML, MR)
P["M2WindupPeak"] = body(0.44, (-8, -68, 0), (-14, -30, 6), (8, 74, 0), (52, 0, 18), 110, (24, 0, 95), 18, ML, MR)
P["M2Impact"] = body(0.68, (-6, 36, 0), (-8, 50, 0), (10, -84, 0), (38, 0, 48), 132, (96, 0, 80), 0,
                     ("plant", -0.75, 1.05, -20), ("plant", 0.45, -1.3, 8, 0.26), rhand=(0, 0, 0))
P["M2Follow"] = body(0.7, (-8, 40, 0), (-10, 52, 0), (10, -88, 0), (38, 0, 50), 132, (96, 0, 86), 0,
                     ("plant", -0.75, 1.05, -20), ("plant", 0.45, -1.35, 14, 0.28), rhand=(0, 0, 0))
P["M2Recoil"] = body(0.48, (-9, 28, 0), (-18, 14, 0), (10, -32, 0), (55, 0, 26), 118, (62, 0, 52), 62,
                     ("plant", -0.6, 0.95, -12), ("plant", 0.7, -0.6, -30, 0.05))
P["M2Heave"] = body(0.42, (-6, 4, 0), (-26, 6, 0), (16, -4, 0), (42, 0, 24), 102, (34, 0, 30), 82, WL, WR)

# KnockedBack (M2 victim): launched backwards. Flight: the body arches back, the head snaps back, the
# arms are thrown out and the legs trail (raw angles, nothing is planted while airborne). Brace: it
# lands on bent knees, still leaning back with the arms open (planted by IK), held to the end.
P["KnockedBackLaunch"] = body(0.1, (22, 0, 0), (16, 0, 0), (16, 0, 0), (-10, 0, -92), 22, (-10, 0, 92), 22,
                              ("raw", (-10, 0, -8), -34, (30, 0, 0)), ("raw", (-20, 0, 8), -50, (34, 0, 0)))
P["KnockedBackFlight"] = body(0.1, (28, 0, 0), (22, 0, 0), (20, 0, 0), (-18, 0, -100), 14, (-18, 0, 100), 14,
                              ("raw", (-12, 0, -10), -40, (36, 0, 0)), ("raw", (-26, 0, 10), -58, (40, 0, 0)))
KBL, KBR = ("plant", -0.5, 0.1, -10), ("plant", 0.6, -1.1, -30)
P["KnockedBackBrace"] = body(0.46, (14, -8, 3), (18, -8, 4), (12, 0, 0), (30, 0, -78), 34, (30, 0, 78), 34, KBL, KBR)

# Weave (combat phase 4 animations): ONE slip to one side that stays. The hips shift sideways with the
# feet planted (shift = RootOffset X; the leg IK follows), the torso tilts the same way and the head
# counter-tilts, so the head travels far more than the hips and clears the line by about a stud; the
# guard stays up. The slot (WindowSeconds, 0.20 s) ends on this pose and a hold slot keeps it for as long
# as the state lasts: there is no way back inside the animation (owner drawing, 2026-10-25: right and left
# weave). Each side is generated on its own, not mirrored: a mirror would turn the orthodox stance into a
# southpaw one. R = to the character's right (+X), L = to its left.
P["WeaveSlip"] = body(0.42, (-4, -25, -9), (-8, 14, -24), (6, 10, 17), GL, GLE, GR, GRE, LF, RF, shift=(0.55, 0))
P["WeaveSlipL"] = body(0.42, (-4, -25, 9), (-8, 14, 24), (6, 10, -17), GL, GLE, GR, GRE, LF, RF, shift=(-0.55, 0))

# WeaveMiss (a weave that dodged nothing) continues from the evaded pose (its first key is WeaveSlip /
# WeaveSlipL, so there is no jump): over-balanced by its own slip, the weight lurches further to the same
# side and forward, the foot on that side has to catch it with a wide step, the guard collapses (arms swung
# out and low) and the head hangs forward: clearly open to a punish. Then a slow, hunched recovery. The lean
# toward the slip side only fades (Catch and Hold keep a little of it, never a lean the other way), so the
# miss never swings back across the centre.
P["WeaveMissLurch"] = body(0.34, (6, -10, -6), (-22, 6, -18), (22, 0, 8), (30, 0, -30), 40, (24, 0, 36), 50,
                           ("plant", -0.45, 0.6, -10), ("plant", 1.05, -0.2, -30), shift=(0.7, 0))
P["WeaveMissCatch"] = body(0.5, (10, -18, -3), (-28, 10, -6), (24, 4, 0), (38, 0, -22), 45, (34, 0, 26), 60,
                           ("plant", -0.5, 0.75, -10), ("plant", 0.7, -0.45, -35), shift=(0.35, 0))
P["WeaveMissHold"] = body(0.38, (4, -20, -1), (-18, 12, -2), (14, 10, 0), (46, 0, -8), 70, (42, 0, 8), 80, LF, RF,
                          shift=(0.1, 0))
P["WeaveMissLurchL"] = body(0.34, (6, -10, 6), (-22, 6, 18), (22, 0, -8), (30, 0, -30), 40, (24, 0, 36), 50,
                            ("plant", -1.05, 0.5, -10), ("plant", 0.6, -0.55, -45), shift=(-0.7, 0))
P["WeaveMissCatchL"] = body(0.5, (10, -18, 3), (-28, 10, 6), (24, 4, 0), (38, 0, -22), 45, (34, 0, 26), 60,
                            ("plant", -0.75, 0.75, -10), ("plant", 0.5, -0.45, -40), shift=(-0.35, 0))
P["WeaveMissHoldL"] = body(0.38, (4, -20, 1), (-18, 12, 2), (14, 10, 0), (46, 0, -8), 70, (42, 0, 8), 80, LF, RF,
                           shift=(-0.1, 0))

# Staggered (the attacker whose blow was weaved): the striking arm is thrown past the target and swept
# on, the hips and torso twisted far off the line of the strike, and the body falls forward into a
# stumbling step. It is shaped for the most common right-handed strike (cross, hook, M2).
P["StaggeredOver"] = body(0.42, (-8, 40, 0), (-8, 70, -8), (14, -50, 0), (40, 0, 40), 120, (104, 0, 104), 0,
                          ("plant", -0.45, 0.6, 15), ("plant", 0.6, -0.1, 30, 0.1), rhand=(0, 0, 0))
P["StaggeredStumble"] = body(0.5, (-14, 30, 0), (-30, 40, 4), (22, -16, 0), (50, 0, -30), 60, (62, 0, 95), 22,
                             ("plant", -0.4, 0.7, 20), ("plant", 0.55, 0.0, 10))
P["StaggeredBrace"] = body(0.4, (-6, 6, 0), (-24, 8, 0), (14, 0, 0), (48, 0, 10), 82, (46, 0, -10), 92,
                           ("plant", -0.5, 0.7, -10), ("plant", 0.6, -0.5, -40))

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
