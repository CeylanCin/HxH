# 3D two-bone leg IK for the default R15 dummy, in HumanoidRootPart space (X right, Y up, Z back).
import math
import numpy as np
L1, L2 = 0.92, 1.01          # hip-knee, knee-ankle (measured on the default R15 dummy)
ROOT_JOINT = np.array([0.0, -1.0, 0.0])
HIP_X = 0.5
ANKLE_HEIGHT = -3.19 + 0.262  # ankle point when the sole is on the ground

def rx(a): c, s = math.cos(a), math.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def ry(a): c, s = math.cos(a), math.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def rz(a): c, s = math.cos(a), math.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]])
def angles(x, y, z):  # CFrame.Angles(x, y, z) in degrees
    return rx(math.radians(x)) @ ry(math.radians(y)) @ rz(math.radians(z))
def euler(R):  # inverse of angles(): R = Rx Ry Rz
    b = math.asin(max(-1, min(1, R[0, 2])))
    a = math.atan2(-R[1, 2], R[2, 2])
    c = math.atan2(-R[0, 1], R[0, 0])
    return tuple(round(math.degrees(v), 1) for v in (a, b, c))

def leg(side, hips, drop, foot, shift=(0.0, 0.0)):
    """hips = (pitch, yaw, roll) of LowerTorso; foot = (x, forward, yawDeg, lift) in root space.
    shift = (x, z) sideways / back displacement of the hips (RootOffset), so a sway keeps the feet planted.
    Returns thigh, knee, foot pose angles (relative to their parents)."""
    x, fwd, fyaw, lift = (list(foot) + [0, 0])[:4]
    R_lt = angles(*hips)
    joint = ROOT_JOINT + np.array([shift[0], -drop, shift[1]])
    hip = joint + R_lt @ np.array([HIP_X if side == "Right" else -HIP_X, 0, 0])
    ankle = np.array([x, ANKLE_HEIGHT + lift, -fwd])
    d_vec = ankle - hip
    d = min(np.linalg.norm(d_vec), L1 + L2 - 1e-3)
    u = d_vec / np.linalg.norm(d_vec)
    hint = ry(math.radians(fyaw)) @ np.array([0, 0, -1.0])  # knee points the way the foot points
    w = hint - np.dot(hint, u) * u
    w /= np.linalg.norm(w)
    beta = math.acos(max(-1, min(1, (L1*L1 + d*d - L2*L2) / (2*L1*d))))
    knee = hip + L1 * (math.cos(beta) * u + math.sin(beta) * w)
    y_t = (hip - knee) / np.linalg.norm(hip - knee)
    z_t = -(w - np.dot(w, y_t) * y_t); z_t /= np.linalg.norm(z_t)
    x_t = np.cross(y_t, z_t)
    R_thigh = np.column_stack([x_t, y_t, z_t])
    shin_dir = (hip + d * u) - knee
    shin_dir /= np.linalg.norm(shin_dir)
    # knee bends about the thigh's X axis
    local = R_thigh.T @ shin_dir           # shin direction in the thigh frame, rest = (0,-1,0)
    knee_angle = -math.atan2(local[2], -local[1])
    R_shin = R_thigh @ rx(knee_angle)
    R_foot = ry(math.radians(fyaw))
    thigh = euler(R_lt.T @ R_thigh)
    kneeX = round(math.degrees(knee_angle), 1)
    footE = euler(R_shin.T @ R_foot)
    return thigh, (kneeX, 0, 0), footE
