# Two-target arm solver for the default R15 dummy, in UpperTorso space (X right, Y up, Z back).
# Given where the elbow and the fist should be, returns the UpperArm angles and the elbow bend
# (CFrame.Angles X, Y, Z in degrees, relative to the parent part) that put them there.
#
# Why it exists: at rest the R15 upper arm hangs OUTWARD (shoulder joint to elbow is
# (-0.50, -0.77, 0) on the left arm) and the elbow bends forward about the forearm's own X axis.
# "Upper arm X + elbow X ~ 180" therefore gives vertical forearms at shoulder width, beside the
# head, not a guard in front of it. Measured in Studio on 2026-10-24 (rig attachments).
import math
import numpy as np
from ik3d import euler

SHOULDER = {"Left": np.array([-0.972, 0.598, 0.0]), "Right": np.array([0.972, 0.598, 0.0])}
UPPER_REST = {"Left": np.array([-0.501, -0.774, 0.0]), "Right": np.array([0.501, -0.774, 0.0])}  # shoulder -> elbow at rest
FOREARM = 0.807 + 0.145  # elbow -> wrist, plus wrist -> middle of the fist


def rotation_from_pairs(a1, a2, b1, b2):
    """Rotation R with R a1 = b1 and R a2 = b2 (both pairs must have the same angle)."""
    def frame(x, y):
        x = x / np.linalg.norm(x)
        z = np.cross(x, y)
        z /= np.linalg.norm(z)
        return np.column_stack([x, np.cross(z, x), z])
    return frame(b1, b2) @ frame(a1, a2).T


def arm(side, elbow, fist):
    """elbow, fist: target points in UpperTorso space. Returns (upperArm XYZ, elbow X, fist error)."""
    s = SHOULDER[side]
    elbow = np.array(elbow, float)
    fist = np.array(fist, float)
    rest = UPPER_REST[side]
    d1 = elbow - s
    # Keep the real upper arm length: slide the elbow along the requested direction.
    d1 = d1 / np.linalg.norm(d1) * np.linalg.norm(rest)
    elbow = s + d1
    d2 = fist - elbow
    d2 /= np.linalg.norm(d2)
    u0 = rest / np.linalg.norm(rest)
    cos_target = float(np.dot(d1 / np.linalg.norm(d1), d2))
    # Forearm in the upper arm's frame after bending the elbow by t about X: (0, -cos t, -sin t).
    best = None
    for tenth in range(0, 1800):
        t = math.radians(tenth / 10)
        f = np.array([0.0, -math.cos(t), -math.sin(t)])
        err = abs(float(np.dot(u0, f)) - cos_target)
        if best is None or err < best[0]:
            best = (err, t, f)
    _, t, f = best
    r = rotation_from_pairs(u0, f, d1 / np.linalg.norm(d1), d2)
    reached = elbow + d2 * FOREARM
    return euler(r), round(math.degrees(t), 1), float(np.linalg.norm(reached - fist))


if __name__ == "__main__":
    for side, e, h in (("Left", (-0.70, 0.12, -0.70), (-0.32, 1.0, -1.05)),
                       ("Right", (0.72, 0.08, -0.62), (0.34, 0.95, -0.95))):
        print(side, arm(side, e, h))
