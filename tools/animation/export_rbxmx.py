#!/usr/bin/env python3
"""Export the combat animation slots as .rbxmx KeyframeSequences (one file per slot and rig scale).

The ONLY source of data is src/shared/Nen/Config.luau (Config.Combat.Animations Slots and Poses, and the
move durations in Config.Combat.M1 / M2). This file is a Python port of buildSequence / resolvePose /
poseCFrame in src/client/NenClient/CombatAnimations.luau: when you change one, change the other.
See ANIMATION_GUIDE.md "Live animations".

Usage:
    python tools/animation/export_rbxmx.py                      # export every slot at every configured scale
    python tools/animation/export_rbxmx.py --slot Weave --scale 1.0
    python tools/animation/export_rbxmx.py --dump Weave 1.35    # canonical text of one sequence (for diffs)

Settings (scales, creator) live in tools/animation/animation_config.json. No secrets here.
"""

import argparse
import hashlib
import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONFIG_LUAU = ROOT / "src" / "shared" / "Nen" / "Config.luau"
TOOL_CONFIG = Path(__file__).resolve().parent / "animation_config.json"
DEFAULT_OUT = Path(__file__).resolve().parent / "export"

# Roblox enum values (checked in Studio 2026-10-25).
PRIORITY = {"Idle": 0, "Movement": 1, "Action": 2, "Action2": 3, "Action3": 4, "Action4": 5, "Core": 1000}
EASING_STYLE = {"Linear": 0, "Constant": 1, "Elastic": 2, "Cubic": 3, "Bounce": 4, "CubicV2": 5}
EASING_DIRECTION = {"In": 0, "Out": 1, "InOut": 2}

# R15 rig topology, same as CombatAnimations.luau PARENT. Order matters only for deterministic output.
PARENT = {
    "LowerTorso": "HumanoidRootPart",
    "UpperTorso": "LowerTorso",
    "Head": "UpperTorso",
    "RightUpperArm": "UpperTorso", "RightLowerArm": "RightUpperArm", "RightHand": "RightLowerArm",
    "LeftUpperArm": "UpperTorso", "LeftLowerArm": "LeftUpperArm", "LeftHand": "LeftLowerArm",
    "RightUpperLeg": "LowerTorso", "RightLowerLeg": "RightUpperLeg", "RightFoot": "RightLowerLeg",
    "LeftUpperLeg": "LowerTorso", "LeftLowerLeg": "LeftUpperLeg", "LeftFoot": "LeftLowerLeg",
}
ROOT_PART = "HumanoidRootPart"
ROOT_JOINT = "LowerTorso"  # RootOffset (hip drop) moves this part's pose, exactly like the runtime builder
AUTHORED_HIP_HEIGHT = 2  # Studio default of a KeyframeSequence; the runtime placeholders keep it too


# ---------------------------------------------------------------- minimal Luau table reader

class Vec3(tuple):
    pass


class LuauReader:
    """Reads the subset of Luau that Config.luau uses for plain data: tables, strings, numbers,
    booleans, Vector3.new(...) and Vector3.zero. Anything else raises, so a new construct is noticed."""

    NUMBER = re.compile(r"-?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?")
    IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")

    def __init__(self, text, pos):
        self.t = text
        self.i = pos

    def skip(self):
        t = self.t
        while self.i < len(t):
            if t[self.i].isspace():
                self.i += 1
            elif t.startswith("--[[", self.i):
                self.i = t.index("]]", self.i) + 2
            elif t.startswith("--", self.i):
                j = t.find("\n", self.i)
                self.i = len(t) if j < 0 else j + 1
            else:
                break

    def expect(self, ch):
        self.skip()
        if self.t[self.i] != ch:
            raise ValueError(f"expected {ch!r} at {self.line()}: {self.t[self.i:self.i + 30]!r}")
        self.i += 1

    def line(self):
        return self.t.count("\n", 0, self.i) + 1

    def value(self):
        self.skip()
        t, c = self.t, self.t[self.i]
        if c == "{":
            return self.table()
        if c == '"':
            j = self.i + 1
            while t[j] != '"':
                j += 2 if t[j] == "\\" else 1
            s = t[self.i + 1:j]
            self.i = j + 1
            return s
        m = self.NUMBER.match(t, self.i)
        if m:
            self.i = m.end()
            return float(m.group())
        m = self.IDENT.match(t, self.i)
        if m:
            name = m.group()
            if name in ("true", "false"):
                self.i = m.end()
                return name == "true"
            if t.startswith("Vector3.zero", self.i):
                self.i += len("Vector3.zero")
                return Vec3((0.0, 0.0, 0.0))
            if t.startswith("Vector3.new", self.i):
                self.i += len("Vector3.new")
                self.expect("(")
                parts = []
                for n in range(3):
                    parts.append(self.value())
                    self.skip()
                    if n < 2:
                        self.expect(",")
                self.expect(")")
                return Vec3(parts)
        raise ValueError(f"unsupported Luau at line {self.line()}: {t[self.i:self.i + 40]!r}")

    def table(self):
        self.expect("{")
        keyed, listed = {}, []
        while True:
            self.skip()
            if self.t[self.i] == "}":
                self.i += 1
                break
            m = self.IDENT.match(self.t, self.i)
            after = self.t[m.end():m.end() + 8].lstrip() if m else ""
            if self.t[self.i] == "[":
                self.i += 1
                key = self.value()
                self.expect("]")
                self.expect("=")
                keyed[key] = self.value()
            elif m and after.startswith("=") and not after.startswith("=="):
                self.i = m.end()
                self.expect("=")
                keyed[m.group()] = self.value()
            else:
                listed.append(self.value())
            self.skip()
            if self.t[self.i] in ",;":
                self.i += 1
        if keyed and listed:
            raise ValueError(f"mixed table near line {self.line()}")
        return listed if listed else keyed


def read_block(text, header):
    """Parses the table assigned by `header = {` (a line of Config.luau)."""
    m = re.search(r"^" + re.escape(header) + r"\s*=\s*", text, re.M)
    if not m:
        raise ValueError(f"{header} not found in Config.luau")
    return LuauReader(text, m.end()).value()


def load_config():
    text = CONFIG_LUAU.read_text(encoding="utf-8")
    anim = read_block(text, "Config.Combat.Animations")
    combat = read_block(text, "Config.Combat")
    return anim, combat


# ---------------------------------------------------------------- sequence building (port of CombatAnimations.luau)

def mirror_name(name):
    if name.startswith("Right"):
        return "Left" + name[5:]
    if name.startswith("Left"):
        return "Right" + name[4:]
    return name


def resolve_pose(anim, name, mirror):
    """Flattens a pose (following Base) into { joint: (angles, offset|None) }."""
    chain = []
    current = anim["Poses"].get(name)
    if current is None:
        raise KeyError(f"unknown combat pose {name}")
    while current is not None:
        chain.insert(0, current)
        base = current.get("Base")
        current = anim["Poses"][base] if base else None
    joints = {}
    for pose in chain:
        for key, value in pose.items():
            if key == "RootOffset":
                joints.setdefault(ROOT_JOINT, {"angles": Vec3((0.0, 0.0, 0.0)), "offset": None})
                joints[ROOT_JOINT]["offset"] = value
            elif key != "Base":
                existing = joints.get(key)
                joints[key] = {"angles": value, "offset": existing["offset"] if existing else None}
    if not mirror:
        return joints
    mirrored = {}
    for joint, data in joints.items():
        a, o = data["angles"], data["offset"]
        mirrored[mirror_name(joint)] = {
            "angles": Vec3((a[0], -a[1], -a[2])),
            "offset": Vec3((-o[0], o[1], o[2])) if o is not None else None,
        }
    return mirrored


def rotation_xyz(ax, ay, az):
    """CFrame.Angles(ax, ay, az) = Rx * Ry * Rz (radians), as a row-major 3x3."""
    cx, sx, cy, sy, cz, sz = math.cos(ax), math.sin(ax), math.cos(ay), math.sin(ay), math.cos(az), math.sin(az)
    return (
        (cy * cz, -cy * sz, sy),
        (cx * sz + sx * sy * cz, cx * cz - sx * sy * sz, -sx * cy),
        (sx * sz - cx * sy * cz, sx * cz + cx * sy * sz, cx * cy),
    )


def pose_cframe(data, scale):
    """12 CFrame components (X, Y, Z, R00..R22) of a joint pose; the offset is scaled with the rig."""
    offset = data["offset"] or (0.0, 0.0, 0.0)
    a = data["angles"]
    r = rotation_xyz(math.radians(a[0]), math.radians(a[1]), math.radians(a[2]))
    return (offset[0] * scale, offset[1] * scale, offset[2] * scale) + tuple(v for row in r for v in row)


IDENTITY = (0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0)


def phase_window(anim, combat, move, phase):
    if phase == "Stun":
        return 0.0, anim["StunSlotNominalSeconds"]
    if phase == "Loop":
        return 0.0, anim["LoopSlotNominalSeconds"]
    spec = move_spec(combat, move)
    if phase == "Startup":
        return 0.0, spec["Startup"]
    if phase == "Active":
        return spec["Startup"], spec["Active"]
    return spec["Startup"] + spec["Active"], spec["Recovery"]


def move_spec(combat, move):
    if move == "M2":
        return combat["M2"]
    m = re.fullmatch(r"M1_(\d+)", move)
    if not m:
        raise KeyError(f"{move} is not an attack move")
    return combat["M1"][int(m.group(1)) - 1]


def build_sequence(anim, combat, slot_name, scale):
    """Returns { Name, Loop, Priority, Keyframes: [ { Time, Poses: [ {Name, Parent, CFrame, Weight, Style, Direction} ] } ] }."""
    slot = anim["Slots"][slot_name]
    proc = slot["Procedural"]
    keys = proc["Keys"]
    mirror = proc.get("Mirror") is True
    resolved = [resolve_pose(anim, key["Pose"], mirror) for key in keys]
    animated = set()
    for r in resolved:
        animated.update(r.keys())
    needed = set()
    for joint in animated:
        part = joint
        while part:
            needed.add(part)
            part = PARENT.get(part)
    order = [ROOT_PART] + [p for p in PARENT if p in needed]  # parents come before children
    keyframes = []
    for index, key in enumerate(keys):
        start, span = phase_window(anim, combat, slot_name, key["Phase"])
        poses = []
        for part in order:
            if part not in needed:
                continue
            data = resolved[index].get(part)
            if part in animated:
                cframe = pose_cframe(data, scale) if data else IDENTITY
                weight = 1.0
            else:
                cframe, weight = IDENTITY, 0.0  # hierarchy only: lower-priority animations keep this joint
            poses.append({
                "Name": part, "Parent": PARENT.get(part), "CFrame": cframe, "Weight": weight,
                "Style": key.get("Ease") or anim["DefaultEase"],
                "Direction": key.get("Direction") or anim["DefaultDirection"],
            })
        keyframes.append({"Time": start + key["At"] * span, "Poses": poses})
    return {
        "Name": "Nen_" + slot_name,
        "Loop": slot.get("Loop") is True,
        "Priority": slot.get("Priority") or anim["Priority"],
        "Keyframes": keyframes,
    }


# ---------------------------------------------------------------- serialisation

def fmt(v):
    s = f"{v:.9g}"
    return "0" if s in ("-0", "0") else s


def to_rbxmx(sequence):
    out = ['<roblox version="4">']
    counter = [0]

    def ref():
        counter[0] += 1
        return f"RBX{counter[0]}"

    out.append(f'<Item class="KeyframeSequence" referent="{ref()}"><Properties>')
    out.append(f'<float name="AuthoredHipHeight">{AUTHORED_HIP_HEIGHT}</float>')
    out.append(f'<bool name="Loop">{"true" if sequence["Loop"] else "false"}</bool>')
    out.append(f'<string name="Name">{sequence["Name"]}</string>')
    out.append(f'<token name="Priority">{PRIORITY[sequence["Priority"]]}</token>')
    out.append("</Properties>")
    for kf in sequence["Keyframes"]:
        out.append(f'<Item class="Keyframe" referent="{ref()}"><Properties>')
        out.append('<string name="Name">Keyframe</string>')
        out.append(f'<float name="Time">{fmt(kf["Time"])}</float></Properties>')
        depth = []  # open Pose items, parents first in the list
        for pose in kf["Poses"]:
            while depth and depth[-1] != pose["Parent"]:
                depth.pop()
                out.append("</Item>")
            c = pose["CFrame"]
            names = ["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]
            frame = "".join(f"<{n}>{fmt(v)}</{n}>" for n, v in zip(names, c))
            out.append(f'<Item class="Pose" referent="{ref()}"><Properties>')
            out.append(f'<CoordinateFrame name="CFrame">{frame}</CoordinateFrame>')
            out.append(f'<token name="EasingDirection">{EASING_DIRECTION[pose["Direction"]]}</token>')
            out.append(f'<token name="EasingStyle">{EASING_STYLE[pose["Style"]]}</token>')
            out.append(f'<string name="Name">{pose["Name"]}</string>')
            out.append(f'<float name="Weight">{fmt(pose["Weight"])}</float></Properties>')
            depth.append(pose["Name"])
        out.extend("</Item>" for _ in depth)
        out.append("</Item>")
    out.append("</Item></roblox>")
    return ("\n".join(out) + "\n").encode("utf-8")


def canonical_text(sequence):
    """Plain-text dump used to diff this exporter against the runtime builder in Studio."""
    lines = [f'{sequence["Name"]} loop={sequence["Loop"]} priority={sequence["Priority"]}']
    for kf in sorted(sequence["Keyframes"], key=lambda k: k["Time"]):
        lines.append(f'KF t={kf["Time"]:.5f}')
        for p in sorted(kf["Poses"], key=lambda p: p["Name"]):
            comps = " ".join(f"{v:.4f}" if abs(v) > 5e-5 else "0.0000" for v in p["CFrame"])
            lines.append(f'  {p["Name"]} w={p["Weight"]:g} {p["Style"]}/{p["Direction"]} {comps}')
    return "\n".join(lines)


# ---------------------------------------------------------------- driver

def load_tool_config():
    cfg = json.loads(TOOL_CONFIG.read_text(encoding="utf-8"))
    return cfg


def manifest_path(cfg):
    """One id manifest per creator: an animation only plays in experiences owned by the same user or group."""
    creator = cfg["creator"]
    return TOOL_CONFIG.parent / f'animation_ids_{creator["type"]}_{creator["id"]}.json'


def bucket_key(scale):
    """The key used in Config AnimationIds, e.g. 1.35 -> "1.35". Must match CombatAnimations.bucketKey."""
    return f"{scale:.2f}"


def validate_scales(anim, scales):
    step, top = anim["RigScaleStep"], anim["RigScaleMax"]
    for s in scales:
        steps = s / step
        if abs(steps - round(steps)) > 1e-6 or not (step - 1e-9 <= s <= top + 1e-9):
            raise SystemExit(f"scale {s} is not a multiple of RigScaleStep {step} within [{step}, {top}]")


def export_all(out_dir, only_slot=None, only_scale=None):
    """Writes the .rbxmx files and returns [ { slot, bucket, scale, path, sha256 } ]."""
    anim, combat = load_config()
    cfg = load_tool_config()
    scales = [only_scale] if only_scale is not None else cfg["scales"]
    validate_scales(anim, scales)
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    results = []
    for slot_name in anim["Slots"]:
        if only_slot and slot_name != only_slot:
            continue
        for scale in scales:
            data = to_rbxmx(build_sequence(anim, combat, slot_name, scale))
            key = bucket_key(scale)
            path = out_dir / f"{slot_name}__{key}.rbxmx"
            path.write_bytes(data)
            results.append({
                "slot": slot_name, "bucket": key, "scale": scale, "path": path,
                "sha256": hashlib.sha256(data).hexdigest(),
            })
    return results


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--slot", help="export only this slot")
    ap.add_argument("--scale", type=float, help="export only this rig scale")
    ap.add_argument("--out", default=str(DEFAULT_OUT), help="output folder (default tools/animation/export)")
    ap.add_argument("--dump", nargs=2, metavar=("SLOT", "SCALE"), help="print the canonical text of one sequence")
    args = ap.parse_args()
    if args.dump:
        anim, combat = load_config()
        print(canonical_text(build_sequence(anim, combat, args.dump[0], float(args.dump[1]))))
        return 0
    results = export_all(args.out, args.slot, args.scale)
    unique = len({r["sha256"] for r in results})
    for r in results:
        print(f'{r["slot"]:<16} {r["bucket"]:>5}  {r["sha256"][:12]}  {r["path"].name}')
    print(f"{len(results)} files, {unique} distinct")
    return 0


if __name__ == "__main__":
    sys.exit(main())
