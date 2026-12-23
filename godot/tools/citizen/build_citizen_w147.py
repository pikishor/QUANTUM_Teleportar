#!/usr/bin/env python3
"""w147-models-anim: the street crowd's people. Bakes, into one json that bake_citizen_w147.gd turns into Godot resources:
  - three meshes (hi / near / far) of ONE clothed human on the 20-bone crowd skeleton: head, neck and hands of the Quaternius Universal Base Characters male body (CC0), jacket, trousers and shoes
    derived from the same body (smoothed, let out, hemmed, decimated per region), hair cuts, and the optional archetype pieces (hood, coat tail, backpack, hat, tray, ...) of the old citizen.glb,
    rebound to the skeleton. Everything is still ONE surface: the shader shows the pieces an archetype wears.
  - a bone-animation table (rows = frames, 3 texels per bone = a 3x4 skinning matrix) from the Quaternius Universal Animation Library (CC0): walk, stroll, run, panic, idle, talk, phone, folded arms,
    sit, sit-talk, sit-drink, sit-phone, cower, umbrella and tray carries. The legs of every gait are FOOT LOCKED: from heel strike to toe-off the contact point of the sole (heel, then ball) is one
    fixed point of the ground (leg IK), so a crowd person whose phase advances by distance / stride does not slide at all.

  <venv python with bpy, numpy> build_citizen_w147.py <repo root> <UAL1 .glb> <UAL2 .glb> <out.json>      (run by tools/citizen/build.sh)
"""
import json
import math
import os
import struct
import sys

import numpy as np

ROOT = sys.argv[1]
sys.path.insert(0, os.path.join(ROOT, "godot/tools/hero"))
import build_clips as BC  # noqa: E402
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

KIT = os.path.join(ROOT, "art_sources/quaternius_universal_base_characters")
SCALE = 0.972                                      # the kit's man is 1.81 m, the crowd's person 1.76 m
F = np.diag([-1.0, 1.0, -1.0])                     # kit (faces +Z) -> model (faces -Z)
BONES = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r",
         "thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r"]
BI = {b: i for i, b in enumerate(BONES)}
PARENT = {"pelvis": None, "spine_01": "pelvis", "spine_02": "spine_01", "spine_03": "spine_02", "neck_01": "spine_03", "Head": "neck_01",
          "clavicle_l": "spine_03", "upperarm_l": "clavicle_l", "lowerarm_l": "upperarm_l", "hand_l": "lowerarm_l",
          "clavicle_r": "spine_03", "upperarm_r": "clavicle_r", "lowerarm_r": "upperarm_r", "hand_r": "lowerarm_r",
          "thigh_l": "pelvis", "calf_l": "thigh_l", "foot_l": "calf_l", "ball_l": "foot_l", "thigh_r": "pelvis", "calf_r": "thigh_r", "foot_r": "calf_r", "ball_r": "foot_r"}
BC.DEF.update({"DEF-shoulder.L": "clavicle_l", "DEF-upper_arm.L": "upperarm_l", "DEF-forearm.L": "lowerarm_l", "DEF-hand.L": "hand_l",
               "DEF-shoulder.R": "clavicle_r", "DEF-upper_arm.R": "upperarm_r", "DEF-forearm.R": "lowerarm_r", "DEF-hand.R": "hand_r"})


# ================================================================ gltf mesh reading
def read_gltf(path):
    if path.endswith(".glb"):
        g, blob = BC.load_glb(path)
        return g, [blob]
    g = json.load(open(path))
    return g, [open(os.path.join(os.path.dirname(path), b["uri"]), "rb").read() for b in g["buffers"]]


def acc(g, blobs, i):
    a = g["accessors"][i]
    bv = g["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    dt = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
    sz = np.dtype(dt).itemsize
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    st = bv.get("byteStride", n * sz)
    raw = np.frombuffer(blobs[bv["buffer"]], np.uint8, count=st * (a["count"] - 1) + n * sz, offset=off)
    idx = (np.arange(a["count"])[:, None] * st + np.arange(n * sz)[None, :]).reshape(-1)
    v = np.frombuffer(raw[idx].tobytes(), dt).reshape(a["count"], n)
    if a.get("normalized"):
        v = v.astype(float) / np.iinfo(np.dtype(dt)).max
    return v


REMAP = {"root": "pelvis", "clavicle_l": "spine_03", "clavicle_r": "spine_03"}


def to_bone(name):
    if name in BI:
        return BI[name]
    if name in REMAP:
        return BI[REMAP[name]]
    s = name[-2:]
    if name.startswith("ball"):
        return BI["ball" + s]
    return BI["hand" + s]                           # the fingers move with the hand


def load_skinned(path, want=None):
    """model-space vertices, triangles, weights[n, 20] of the meshes of a kit file."""
    g, blobs = read_gltf(path)
    V, T, Wt = [], [], []
    base = 0
    for nd in g["nodes"]:
        if "mesh" not in nd or "skin" not in nd:
            continue
        m = g["meshes"][nd["mesh"]]
        if want and not any(w in m["name"] for w in want):
            continue
        joints = [to_bone(g["nodes"][j]["name"]) for j in g["skins"][nd["skin"]]["joints"]]
        for pr in m["primitives"]:
            at = pr["attributes"]
            v = acc(g, blobs, at["POSITION"]).astype(float)
            j = acc(g, blobs, at["JOINTS_0"])
            w = acc(g, blobs, at["WEIGHTS_0"]).astype(float)
            W20 = np.zeros((len(v), len(BONES)))
            for c in range(4):
                np.add.at(W20, (np.arange(len(v)), np.array(joints)[j[:, c]]), w[:, c])
            W20 /= np.maximum(W20.sum(1, keepdims=True), 1e-9)
            t = acc(g, blobs, pr["indices"]).reshape(-1, 3).astype(int)
            V.append(v @ F * SCALE)
            T.append(t + base)
            Wt.append(W20)
            base += len(v)
    return np.concatenate(V), np.concatenate(T), np.concatenate(Wt)


BODY = os.path.join(KIT, "Superhero_Male_FullBody.gltf")
RESTK = BC.hero_rest(BODY)
REST = {b: F @ RESTK[b] * SCALE for b in PARENT}
REST["leaf_l"] = F @ RESTK["ball_leaf_l"] * SCALE
REST["leaf_r"] = F @ RESTK["ball_leaf_r"] * SCALE




def slim(V):
    """an ordinary man instead of a superhero: narrower shoulders, thinner arms and thighs (points in the bind pose; the joints move with them)."""
    V = np.array(V, float)
    one = V.ndim == 1
    V = np.atleast_2d(V)
    up = V[:, 1] > 1.2
    ax = np.abs(V[:, 0])
    k = np.clip((ax - 0.09) / 0.1, 0, 1)
    arm = np.clip((ax - 0.17) / 0.08, 0, 1) * up * np.clip((0.68 - ax) / 0.05, 0, 1)
    V[:, 1] = np.where(up, 1.414 + (V[:, 1] - 1.414) * (1 - 0.13 * arm), V[:, 1])
    V[:, 2] = np.where(up, 0.066 + (V[:, 2] - 0.066) * (1 - 0.13 * arm), V[:, 2])
    V[:, 0] = np.where(up, np.sign(V[:, 0]) * (ax - 0.020 * k), V[:, 0])
    return V[0] if one else V


for _b in list(REST):
    REST[_b] = slim(REST[_b])


# ================================================================ clips
def rx(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def between(a, b):
    a = a / np.linalg.norm(a)
    b = b / np.linalg.norm(b)
    v = np.cross(a, b)
    c = float(a @ b)
    if c > 0.99999:
        return np.eye(3)
    if c < -0.99999:
        return -np.eye(3) + 2 * np.outer([0, 1, 0], [0, 1, 0])
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


class Src:
    def __init__(self):
        self.l = {1: BC.Lib(sys.argv[2], 1), 2: BC.Lib(sys.argv[3], 2)}

    def clip(self, name, lib, n):
        """n frames of {bone: global delta rotation (model frame)} and the pelvis offset from rest (model frame, metres); the loop's last frame is not repeated."""
        L = self.l[lib]
        an = next(a for a in L.g["animations"] if a["name"] == name)
        sm = L.sample(an)
        dur = max(float(e["t"][-1]) for e in sm.values())
        nodes = {b: L.node_of(b) for b in PARENT}
        rest = L.rest_globals(list(nodes.values()))
        pr = rest[nodes["pelvis"]][1]
        k = REST["pelvis"][1] / pr[1]
        out = []
        for f in range(n):
            gl = L.globals_at(sm, dur * f / n, list(nodes.values()))
            Q = {b: F @ gl[nodes[b]][0] @ rest[nodes[b]][0].T @ F for b in PARENT}
            out.append((Q, F @ (gl[nodes["pelvis"]][1] - pr) * k))
        return out, dur


def fk(Q, hips):
    P = {"pelvis": REST["pelvis"] + hips}
    for b in PARENT:
        p = PARENT[b]
        if p is not None:
            P[b] = P[p] + Q[p] @ (REST[b] - REST[p])
    for s in "lr":
        P["leaf_" + s] = P["ball_" + s] + Q["ball_" + s] @ (REST["leaf_" + s] - REST["ball_" + s])
        P["heel_" + s] = P["foot_" + s] + Q["foot_" + s] @ (heel_rest(s) - REST["foot_" + s])
    return P


def heel_rest(s):
    a = REST["foot_" + s]
    return np.array([a[0], REST["ball_" + s][1], a[2] + 0.035])


def leg_ik(Q, P, s, ankle):
    """Turn the thigh and calf (global rotations) so that the ankle lands on `ankle`, the knee staying in its own bending plane."""
    h = P["thigh_" + s]
    a = np.linalg.norm(REST["calf_" + s] - REST["thigh_" + s])
    b = np.linalg.norm(REST["foot_" + s] - REST["calf_" + s])
    d = ankle - h
    L = np.linalg.norm(d)
    Lc = min(L, (a + b) * 0.9995)
    u = d / L
    k0 = P["calf_" + s] - h
    pole = k0 - u * (k0 @ u)
    if np.linalg.norm(pole) < 0.02:
        pole = pole + np.array([0, 0, -0.05]) - u * (np.array([0, 0, -0.05]) @ u)
    pole /= np.linalg.norm(pole)
    ca = (a * a + Lc * Lc - b * b) / (2 * a * Lc)
    ca = max(-1.0, min(1.0, ca))
    knee = h + u * (a * ca) + pole * (a * math.sqrt(1 - ca * ca))
    ank = h + u * Lc
    Q["thigh_" + s] = between(Q["thigh_" + s] @ (REST["calf_" + s] - REST["thigh_" + s]), knee - h) @ Q["thigh_" + s]
    Q["calf_" + s] = between(Q["calf_" + s] @ (REST["foot_" + s] - REST["calf_" + s]), ank - knee) @ Q["calf_" + s]


def smooth(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def lock_gait(frames, stride, zscale, contact_eps, name, drop=0.0):
    """Foot lock. Per foot: the stance frames are the ones whose lowest sole point is near the clip's floor; in stance the contact point (heel until the foot is flat, then the ball) is one fixed
    point of the ground, i.e. in the body frame it moves back (+Z) by stride / n per frame. The swing carries the correction over. Returns frames, share of the cycle each foot is down."""
    n = len(frames)
    fr = [({b: q.copy() for b, q in Q.items()}, h + np.array([0, -drop, 0])) for Q, h in frames]
    Ps = [fk(Q, h) for Q, h in fr]
    v = stride / n
    duty = []
    for s in "lr":
        ry = REST["ball_" + s][1]                                              # height of heel / ball points when the sole is on the floor
        heel = np.array([P["heel_" + s] for P in Ps])
        ball = np.array([P["ball_" + s] for P in Ps])
        low = np.minimum(heel[:, 1], ball[:, 1])
        fl = low.min()
        down = low < fl + contact_eps
        # the longest circular run of contact frames
        best = (0, 0)
        for i in range(n):
            if down[i] and not down[i - 1]:
                k = 0
                while k < n and down[(i + k) % n]:
                    k += 1
                if k > best[0]:
                    best = (k, i)
        k, i0 = best
        duty.append(k / n)
        ids = [(i0 + j) % n for j in range(k)]
        flat = min(range(k), key=lambda j: abs(heel[ids[j], 1] - ball[ids[j], 1]) + 0.0001 * abs(j - k * 0.4))
        mid = k // 2
        fid = ids[flat]
        # the ball's fixed point, as the body frame position at stance frame `mid`
        z_mid = float(np.mean([ball[ids[j], 2] * zscale - v * (j - mid) for j in range(max(0, flat - 1), min(k, flat + 2))]))
        x0 = ball[fid, 0]
        off_hb = REST["ball_" + s] - heel_rest(s)
        tgt = {}
        for j, f in enumerate(ids):
            zb = z_mid + v * (j - mid)
            Q = fr[f][0]
            if heel[f, 1] < ball[f, 1] - 0.004 and j <= flat:                    # heel phase: the heel stands where the flat foot will have it
                hp = np.array([x0 - off_hb[0], ry, zb - off_hb[2]])
                ank = hp - Q["foot_" + s] @ (heel_rest(s) - REST["foot_" + s])
            else:                                                             # flat and toe-off: the ball stands
                bp = np.array([x0, ry, zb])
                ank = bp - Q["foot_" + s] @ (REST["ball_" + s] - REST["foot_" + s])
                Q["ball_" + s] = rx(0.0) @ np.eye(3)                          # the toes stay flat on the ground
            tgt[f] = ank
        c0 = tgt[ids[-1]] - Ps[ids[-1]]["foot_" + s] * np.array([1, 1, zscale])
        c1 = tgt[ids[0]] - Ps[ids[0]]["foot_" + s] * np.array([1, 1, zscale])
        m = n - k
        for j in range(m):
            f = (ids[-1] + 1 + j) % n
            u = smooth((j + 1) / (m + 1))
            a = Ps[f]["foot_" + s] * np.array([1, 1, zscale]) + c0 * (1 - u) + c1 * u
            Q = fr[f][0]
            # never under the floor in the swing
            lo = min((a + Q["foot_" + s] @ (heel_rest(s) - REST["foot_" + s]))[1], (a + Q["foot_" + s] @ (REST["ball_" + s] - REST["foot_" + s]))[1])
            if lo < ry + 0.012:
                a = a + np.array([0, ry + 0.012 - lo, 0]) * smooth(min(j + 1, m - j) / 2.0)
            tgt[f] = a
        for f in range(n):
            Q, h = fr[f]
            leg_ik(Q, fk(Q, h), s, tgt[f])
    # how far the legs are from their targets is reported by the caller through measure()
    print("  %-10s stride %.2f duty %.2f %.2f" % (name, stride, duty[0], duty[1]))
    return fr


def measure(fr, stride):
    """worst world drift (m) of a point of either sole while it is on the ground"""
    n = len(fr)
    worst = 0.0
    for s in "lr":
        for pt in ("heel_", "ball_"):
            ry = REST["ball_" + s][1]
            run = []
            for f in range(2 * n):
                P = fk(*fr[f % n])[pt + s]
                if P[1] < ry + 0.003:
                    run.append(P[2] - stride / n * f)
                    worst = max(worst, max(run) - min(run))
                else:
                    run = []
    return worst


def plant_feet(frames, spots):
    """standing / sitting clips: both feet stay on fixed spots with the sole flat (no shuffle, no float)."""
    out = []
    for Q, h in frames:
        Q = {b: q.copy() for b, q in Q.items()}
        for s in "lr":
            y = spots[s][1]
            Q["foot_" + s] = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
            Q["ball_" + s] = Q["foot_" + s].copy()
            leg_ik(Q, fk(Q, h), s, np.array([spots[s][0][0], REST["foot_" + s][1], spots[s][0][1]]))
        out.append((Q, h))
    return out


def arm_dirs(Q, s, up, fore, hand=None, chest="spine_03"):
    """set an arm by directions given in the chest frame (model axes: -Z front, +Y up; x is mirrored for the left arm: + = outwards)."""
    sx = -1.0 if s == "l" else 1.0
    C = Q[chest]
    rd = REST["lowerarm_" + s] - REST["upperarm_" + s]
    fd = REST["hand_" + s] - REST["lowerarm_" + s]
    u = np.array([up[0] * sx, up[1], up[2]])
    f = np.array([fore[0] * sx, fore[1], fore[2]])
    Q["upperarm_" + s] = C @ between(rd, u)
    Q["lowerarm_" + s] = C @ between(fd, f)
    h = f if hand is None else np.array([hand[0] * sx, hand[1], hand[2]])
    Q["hand_" + s] = C @ between(fd, h)


def arms_from(base, other, sides="lr", spine=False):
    """legs and trunk of `base`, the arms of `other` relative to the chest (cycled)."""
    out = []
    for i, (Q, h) in enumerate(base):
        Q = {b: q.copy() for b, q in Q.items()}
        O = other[i * len(other) // len(base)][0]
        D = Q["spine_03"] @ O["spine_03"].T
        if spine:
            for b in ("neck_01", "Head"):
                Q[b] = D @ O[b]
        for s in sides:
            for b in ("clavicle_", "upperarm_", "lowerarm_", "hand_"):
                Q[b + s] = D @ O[b + s]
        out.append((Q, h))
    return out


def level(frames, yaw_only=False):
    return frames


def build_clips():
    S = Src()
    clips = []

    def add(name, fr, dur, stride=0.0):
        # hips never drift: the mean of the standing person is over the origin
        clips.append((name, fr, dur, stride))

    walk, d = S.clip("Walk_Loop", 1, 32)
    formal, _ = S.clip("Walk_Formal_Loop", 1, 32)
    jog, dj = S.clip("Jog_Fwd_Loop", 1, 24)
    idle, di = S.clip("Idle_Loop", 1, 30)
    talk, dt = S.clip("Idle_Talking_Loop", 1, 44)
    phone, dp = S.clip("Idle_TalkingPhone_Loop", 2, 44)
    fold, df = S.clip("Idle_FoldArms_Loop", 2, 30)
    sit, ds = S.clip("Sitting_Idle_Loop", 1, 24)
    sitt, dst = S.clip("Sitting_Talking_Loop", 1, 44)
    crouch, dc = S.clip("Crouch_Idle_Loop", 1, 36)
    carry, dca = S.clip("Walk_Carry_Loop", 2, 32)
    drink, dd = S.clip("Consume", 2, 40)
    yes, dy = S.clip("Yes", 2, 40)

    def upright(fr, a, nod=0.0):
        """straighten the trunk of a gait clip (the library's walk leans well forward)."""
        out = []
        for Q, h in fr:
            Q = {b: q.copy() for b, q in Q.items()}
            for b, k in (("spine_01", 0.45), ("spine_02", 0.8), ("spine_03", 1.0), ("neck_01", 1.0), ("Head", 1.0)):
                Q[b] = rx(a * k + (nod if b in ("neck_01", "Head") else 0.0)) @ Q[b]
            for s in "lr":
                for b in ("clavicle_", "upperarm_", "lowerarm_", "hand_"):
                    Q[b + s] = rx(a * 0.8) @ Q[b + s]
            out.append((Q, h))
        return out
    walk = upright(walk, 0.13, 0.05)
    formal = upright(formal, 0.12, 0.05)
    jog = upright(jog, 0.10, 0.08)

    # --- gaits (foot locked; the walk's natural stride 1.46 m on these legs; the strollers take 1.05 m, the runners 3.3 m)
    W = lock_gait(walk, 1.38, 0.95, 0.045, "walk")
    G = lock_gait(formal, 1.02, 0.72, 0.045, "stroll")
    J = lock_gait(jog, 3.2, 0.62, 0.05, "run")
    for nm, fr, st in (("walk", W, 1.38), ("stroll", G, 1.02), ("run", J, 3.2)):
        print("  %-10s worst sole drift on the ground %.1f mm" % (nm, 1000 * measure(fr, st)))
    add("walk", W, d, 1.38)
    add("stroll", G, d, 1.02)
    add("run", J, dj, 3.2)
    pan = []
    for i, (Q, h) in enumerate(J):                                            # panic: running with the hands up and flapping
        Q = {b: q.copy() for b, q in Q.items()}
        a = 2 * math.pi * i / len(J)
        for s, ph in (("l", 0.0), ("r", 1.9)):
            w = 0.35 * math.sin(2 * a + ph)
            arm_dirs(Q, s, (0.75, 0.45 + w, -0.45), (0.15 + 0.3 * w, 1.0, -0.2))
        pan.append((Q, h))
    add("panic", pan, dj, 3.2)

    # --- standing
    def spots(fr, w=1.0):
        P = [fk(Q, h) for Q, h in fr]
        c = np.mean([(p["foot_l"] + p["foot_r"]) / 2 for p in P], axis=0)
        r = {}
        for s in "lr":
            q = np.mean([p["foot_" + s] for p in P], axis=0)
            toe = np.mean([p["ball_" + s] - p["foot_" + s] for p in P], axis=0)
            r[s] = ((q[0] * w, q[2]), math.atan2(-toe[0], -toe[2]))
        return r, c

    def stand(fr, sink=0.0):
        sp, c = spots(fr)
        # centre the stance on the origin, soles flat
        out = [(Q, h - np.array([0.0, sink, c[2]])) for Q, h in fr]
        # people stand on narrower feet than the library's fighter
        sp = {s: (((-1 if s == "l" else 1) * min(abs(sp[s][0][0]) * 0.62, 0.125) + 0.0, (sp[s][0][1] - c[2]) * 0.6), max(-0.3, min(0.3, sp[s][1]))) for s in sp}
        # up on nearly straight legs: the hips rise until the longer leg is at 98.5 % of its length (a crouched clip keeps its crouch)
        a = np.linalg.norm(REST["calf_l"] - REST["thigh_l"]) + np.linalg.norm(REST["foot_l"] - REST["calf_l"])
        lift = 1.0
        for Q, h in out:
            P = fk(Q, h)
            for s in "lr":
                t = np.array([sp[s][0][0], REST["foot_" + s][1], sp[s][0][1]]) - P["thigh_" + s]
                flat = t[0] ** 2 + t[2] ** 2
                lift = min(lift, math.sqrt(max((0.985 * a) ** 2 - flat, 0.0)) + t[1])
        lift = max(0.0, lift) if lift < 0.15 else 0.0
        return plant_feet([(Q, h + np.array([0, lift, 0])) for Q, h in out], sp)

    add("idle", stand(idle), di)
    add("talk", stand(talk), dt)
    add("phone", stand(phone), dp)
    add("fold", stand(fold), df)
    add("nod", stand(arms_from(idle, yes, "lr", True)), dy)
    cow = []
    for i, (Q, h) in enumerate(crouch):
        Q = {b: q.copy() for b, q in Q.items()}
        t = 2 * math.pi * i / len(crouch)
        for s, ph in (("l", 0.0), ("r", 1.7)):
            w = 0.05 * math.sin(6 * t + ph)
            arm_dirs(Q, s, (0.75, 0.55 + w, -0.65), (-0.75, 0.75, 0.15 + w))
        Q["Head"] = Q["Head"] @ rx(-0.45)
        cow.append((Q, h))
    add("cower", stand(cow), dc)

    # --- umbrella: the right hand holds the shaft in front of the chest; tray: both hands under it
    def umb(fr):
        out = []
        for Q, h in fr:
            Q = {b: q.copy() for b, q in Q.items()}
            Q2 = dict(Q)
            Q2["spine_03"] = np.eye(3)
            arm_dirs(Q, "r", (0.15, -0.95, -0.12), (-0.62, 0.55, -0.62), (-0.3, 0.9, -0.35))
            out.append((Q, h))
        return out
    add("walk_umb", umb(W), d, 1.38)
    add("idle_umb", umb(stand(idle)), di)
    tray = []
    for Q, h in stand(idle):
        Q = {b: q.copy() for b, q in Q.items()}
        for s in "lr":
            arm_dirs(Q, s, (0.12, -0.95, -0.3), (-0.05, 0.08, -1.0))
        tray.append((Q, h))
    add("tray", tray, di)
    wt = []
    for Q, h in W:
        Q = {b: q.copy() for b, q in Q.items()}
        for s in "lr":
            arm_dirs(Q, s, (0.12, -0.95, -0.3), (-0.05, 0.08, -1.0))
        wt.append((Q, h))
    add("walk_tray", wt, d, 1.38)

    # --- sitting: the pelvis over the seat (the person's origin), feet flat in front
    def seat(fr):
        px = np.mean([fk(Q, h)["pelvis"] for Q, h in fr], axis=0)
        sp, c = spots(fr, 0.8)
        out = [(Q, h - np.array([px[0], px[1] - SEAT_Y, px[2]])) for Q, h in fr]
        sp = {s: ((sp[s][0][0] - px[0], sp[s][0][1] - px[2] + 0.04), sp[s][1]) for s in sp}
        return plant_feet(out, sp)
    add("sit", seat(sit), ds)
    add("sit_talk", seat(sitt), dst)
    long_sit = [sit[i % len(sit)] for i in range(40)]
    # a coffee: rest, hand to the mouth, sip, back (the arms of "Consume" with the seated legs, the right hand)
    add("sit_drink", seat(arms_from([sit[(i * 24 // 40) % 24] for i in range(40)], drink, "r", True)), 4.0)
    add("sit_phone", seat(arms_from([sit[(i * 24 // 44) % 24] for i in range(44)], phone, "lr", True)), dp)
    return clips


SEAT_Y = 0.555                                     # pelvis joint over a 0.46 m seat


# ================================================================ meshes
def new_bm(V, T, W20):
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in V]
    for t in T:
        if len(set(t)) == 3:
            try:
                bm.faces.new([vs[i] for i in t])
            except ValueError:
                pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
    bm.normal_update()
    return bm


def region(V, T, pred):
    c = V[T].mean(1)
    return T[pred(c)]


def compact(V, T):
    u, inv = np.unique(T.reshape(-1), return_inverse=True)
    return V[u], inv.reshape(-1, 3)


def bm_np(bm):
    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    bmesh.ops.triangulate(bm, faces=bm.faces)
    V = np.array([v.co[:] for v in bm.verts])
    T = np.array([[v.index for v in f.verts] for f in bm.faces])
    return V, T


def soften(bm, it, fac=0.5, keep_border=True):
    vs = [v for v in bm.verts if not (keep_border and v.is_boundary)]
    for _ in range(it):
        bmesh.ops.smooth_vert(bm, verts=vs, factor=fac, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.normal_update()


def inflate(bm, fn):
    bm.normal_update()
    mv = [(v, v.normal.copy() * fn(np.array(v.co[:]))) for v in bm.verts]
    for v, d in mv:
        v.co += d
    bm.normal_update()


def decimate(V, T, tris):
    if len(T) <= tris:
        return V, T
    me = bpy.data.meshes.new("d")
    me.from_pydata([tuple(v) for v in V], [], [tuple(t) for t in T.tolist()])
    ob = bpy.data.objects.new("d", me)
    bpy.context.scene.collection.objects.link(ob)
    md = ob.modifiers.new("dec", "DECIMATE")
    md.ratio = tris / len(T)
    md.use_symmetry = True
    md.symmetry_axis = "X"
    md.use_collapse_triangulate = True
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    m2 = ev.to_mesh()
    V2 = np.array([v.co[:] for v in m2.vertices])
    T2 = np.array([p.vertices[:] for p in m2.polygons])
    ev.to_mesh_clear()
    bpy.data.objects.remove(ob)
    return V2, T2


class Mesh:
    def __init__(self):
        self.p = []            # (V, T, surf, piece, tag, W20)

    def add(self, V, T, surf, piece, tag, W20):
        self.p.append((np.asarray(V, float), np.asarray(T, int), surf, piece, tag, W20))


BV, BT, BW = load_skinned(BODY, ["Sphere"])
BV = slim(BV)
EV, ET, EW = load_skinned(BODY, ["Face.001"])


def weights_near(V, src_v=None, src_w=None):
    sv = BV if src_v is None else src_v
    sw = BW if src_w is None else src_w
    out = np.zeros((len(V), len(BONES)))
    for i in range(0, len(V), 256):
        d = ((V[i:i + 256, None, :] - sv[None, :, :]) ** 2).sum(2)
        k = np.argsort(d, axis=1)[:, :6]
        w = 1.0 / (np.take_along_axis(d, k, 1) + 1e-5)
        w /= w.sum(1, keepdims=True)
        out[i:i + 256] = (sw[k] * w[:, :, None]).sum(1)
    return out


def rigid(V, bone):
    w = np.zeros((len(V), len(BONES)))
    w[:, BI[bone]] = 1.0
    return w


Y_HEM = 0.86
Y_WAIST = 0.93
WRIST = 0.70 * SCALE
ANKLE = 0.105


def hem(v, t, axis, at, tol):
    """straighten a cut edge: the border vertices near the cut line move onto it."""
    e = {}
    for a, b, c in t.tolist():
        for x, y in ((a, b), (b, c), (c, a)):
            k = (min(x, y), max(x, y))
            e[k] = e.get(k, 0) + 1
    v = v.copy()
    for (x, y), n in e.items():
        if n == 1:
            for i in (x, y):
                if abs(v[i, axis] - at) < tol:
                    v[i, axis] = at
    return v


def small_head(k=6):
    """the far mesh's head and neck: a closed loft through the outline of the real one (decimating 1000 triangles to 26 tore the skull off)."""
    P = BV[(BV[:, 1] > 1.40) & (np.abs(BV[:, 0]) < 0.105)]
    top = P[:, 1].max()
    rg = []
    for y in (1.47, 1.56, 1.655, top - 0.035):
        q = P[np.abs(P[:, 1] - y) < 0.014]
        if y < 1.5:                                                          # the neck, not the shoulders behind it
            rg.append(ring(y, 0.056, 0.058, cz=0.022, k=k))
            continue
        rx, z0, z1 = np.percentile(np.abs(q[:, 0]), 97), q[:, 2].min(), q[:, 2].max()
        rg.append(ring(y, max(rx, 0.045) * 1.04, (z1 - z0) / 2 * 1.02, cz=(z0 + z1) / 2, k=k))
    V, T = loft(rg)
    V = np.concatenate([V, [[0.0, top, float(rg[-1][:, 2].mean())]]])
    b = (len(rg) - 1) * k
    T = np.concatenate([T, [[b + i, b + (i + 1) % k, len(V) - 1] for i in range(k)]])
    print("small head: top %.3f tris %d" % (top, len(T)), [(round(float(r[:, 1].mean()), 3), round(float(r[:, 0].max()), 3), round(float(r[:, 2].min()), 3), round(float(r[:, 2].max()), 3)) for r in rg])
    return V, orient(V, T, (0, 1.6, 0))


def clothed(tris):
    """The dressed body: head, hands, jacket, trousers, shoes. `tris` = {head, hands, jacket, legs, shoes, eyes}."""
    m = Mesh()
    ax = lambda c: np.abs(c[:, 0])
    # ---- head and neck: skin
    T = region(BV, BT, lambda c: (c[:, 1] > 1.44) & (ax(c) < 0.105 + 0.0 * c[:, 1]) & ((c[:, 1] > 1.47) | (ax(c) < 0.07)))
    v, t = compact(BV, T)
    bm = new_bm(v, t, None)
    v, t = decimate(*bm_np(bm), tris["head"]) if tris["head"] > 60 else small_head()
    m.add(v, t, 0.0, 0, 0.0, weights_near(v))
    if tris["eyes"]:
        v, t = decimate(EV, ET, tris["eyes"])
        m.add(v, t, 0.05, 0, 0.0, rigid(v, "Head"))
    # ---- hands
    for sx in (-1, 1):
        T = region(BV, BT, lambda c: c[:, 0] * sx > WRIST - 0.012)
        v, t = compact(BV, T)
        bm = new_bm(v, t, None)
        v, t = decimate(*bm_np(bm), tris["hands"])
        m.add(v, t, 0.0, 0, 0.6 if sx < 0 else 0.8, weights_near(v))
    # ---- jacket: trunk and sleeves, smoothed out of the muscles, let out, a hem over the trousers and a stand-up collar
    T = region(BV, BT, lambda c: (c[:, 1] > Y_HEM) & (ax(c) < WRIST) & ~((c[:, 1] > 1.475) & (ax(c) < 0.085)) & ((ax(c) < 0.24) | (c[:, 1] > 1.2)))
    v, t = compact(BV, T)
    bm = new_bm(v, t, None)
    soften(bm, tris["soft"], 0.5)

    def jf(p):
        a = abs(p[0])
        if a > 0.2:                                                           # sleeves: loose at the upper arm, a wide cuff
            return 0.017 + 0.016 * smooth((a - 0.52) / 0.12)
        return 0.021 + 0.018 * smooth((1.16 - p[1]) / 0.26)                   # the trunk: straight down from the chest, not into the waist
    inflate(bm, jf)
    v, t = bm_np(bm)
    trunk = np.abs(v[:, 0]) < 0.2
    wst = np.clip((1.2 - v[:, 1]) / 0.12, 0, 1) * np.clip((v[:, 1] - 0.95) / 0.1 + 0.4, 0, 1)
    v[trunk, 0] *= 1.0 + 0.10 * wst[trunk]                                       # the waist of a jacket is straighter than a bodybuilder's
    sh = np.clip((np.abs(v[:, 0]) - 0.1) / 0.1, 0, 1) * np.clip((v[:, 1] - 1.36) / 0.06, 0, 1)
    v[:, 1] -= 0.012 * sh
    v, t = decimate(v, t, tris["jacket"])
    v = hem(v, t, 1, Y_HEM, 0.045)
    v = hem(v, t, 0, WRIST, 0.04)
    v = hem(v, t, 0, -WRIST, 0.04)
    m.add(v, t, 1.0, 0, 0.0, weights_near(v))
    # ---- trousers
    T = region(BV, BT, lambda c: (c[:, 1] < Y_WAIST) & (c[:, 1] > ANKLE - 0.02) & (ax(c) < 0.3))
    v, t = compact(BV, T)
    bm = new_bm(v, t, None)
    soften(bm, tris["soft"] // 2, 0.5)

    def lf(p):
        return 0.012 + 0.02 * smooth((0.5 - p[1]) / 0.3)
    inflate(bm, lf)
    v, t = decimate(*bm_np(bm), tris["legs"])
    v = hem(v, t, 1, ANKLE - 0.02, 0.04)
    m.add(v, t, 0.5, 0, 0.0, weights_near(v))
    # ---- shoes: the foot, rounder, with a sole that reaches the ground
    for sx in (-1, 1):
        T = region(BV, BT, lambda c: (c[:, 1] < ANKLE + 0.03) & (c[:, 0] * sx > 0) & (ax(c) < 0.3))
        v, t = compact(BV, T)
        bm = new_bm(v, t, None)
        soften(bm, 6, 0.5)
        inflate(bm, lambda p: 0.011)
        v, t = decimate(*bm_np(bm), tris["shoes"])
        lo = v[:, 1] < 0.03
        v[lo, 1] = np.maximum(0.0, (v[lo, 1] - v[:, 1].min()) * 0.5)
        m.add(v, t, 0.3, 0, 0.2 if sx < 0 else 0.4, weights_near(v))
    return m


def loft(rings, caps=(False, False)):
    """rings: list of [k, 3] arrays"""
    k = len(rings[0])
    V = np.concatenate(rings)
    T = []
    for r in range(len(rings) - 1):
        for i in range(k):
            a, b = r * k + i, r * k + (i + 1) % k
            c, d = a + k, b + k
            T += [[a, b, c], [b, d, c]]
    for e, on in enumerate(caps):
        if on:
            base = 0 if e == 0 else (len(rings) - 1) * k
            idx = list(range(k))
            for i in range(1, k - 1):
                T.append([base, base + i + 1, base + i] if e == 0 else [base, base + i, base + i + 1])
    return V, np.array(T)


def orient(V, T, centre=None):
    """faces outward from the axis (closed-ish convex parts)"""
    c = V.mean(0) if centre is None else np.asarray(centre)
    a, b, d = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    n = np.cross(b - a, d - a)
    flip = ((n * ((a + b + d) / 3 - c)).sum(1) < 0)
    T = T.copy()
    T[flip] = T[flip][:, ::-1]
    return T


def ring(y, rx_, rz, cx=0.0, cz=0.0, k=8, a0=0.0, a1=2 * math.pi, closed=True):
    m = k if closed else k - 1
    a = a0 + (a1 - a0) * np.arange(k) / m
    return np.stack([cx + rx_ * np.sin(a), np.full(k, y), cz - rz * np.cos(a)], 1)


HEAD_C = np.array([0.0, 1.655, -0.0])              # middle of the skull (set from the mesh below)


def scalp(tris, grow, y_front, y_back, side):
    """a hair cut: the skull above a hairline, let out."""
    def pred(c):
        k = np.clip((c[:, 2] + 0.09) / 0.16, 0, 1)                            # 0 at the forehead, 1 at the nape
        line = y_front * (1 - k) + y_back * k
        line = np.where(np.abs(c[:, 0]) > 0.062, np.maximum(line, side), line)
        return (c[:, 1] > line) & (np.abs(c[:, 0]) < 0.105) & (c[:, 1] > 1.5)
    T = region(BV, BT, pred)
    v, t = compact(BV, T)
    bm = new_bm(v, t, None)
    soften(bm, 3, 0.4)
    inflate(bm, lambda p: grow * (0.45 + 0.55 * smooth((p[1] - y_front + 0.02) / 0.07)))
    return decimate(*bm_np(bm), tris)


def hair(m, tris_short, tris_long, piece=15):
    if tris_short:
        v, t = scalp(tris_short, 0.020, 1.715, 1.60, 1.675)
        m.add(v, t, 0.3, piece, 0.0, rigid(v, "Head"))
    if tris_long:                                                             # long hair: a fuller cap that falls to the collar at the back and the sides
        v, t = scalp(tris_long, 0.030, 1.72, 1.53, 1.60)
        drop = (v[:, 1] < 1.62) & (v[:, 2] > 0.0)
        v[drop, 2] += 0.012
        lowest = np.clip((1.6 - v[:, 1]) / 0.07, 0, 1) * (v[:, 2] > -0.01)
        v[:, 1] -= 0.075 * lowest
        v[:, 0] *= 1.0 + 0.12 * lowest
        m.add(v, t, 0.3, 16, 0.0, rigid(v, "Head"))


def old_pieces(which, drop=()):
    """the archetype pieces of the old citizen.glb (own work, tools/blender/model_citizen.py), rebound to the skeleton."""
    g, blobs = read_gltf(os.path.join(ROOT, "godot/assets/models/citizen.glb"))
    node = next(n for n in g["nodes"] if n["name"] == which)
    pr = g["meshes"][node["mesh"]]["primitives"][0]
    v = acc(g, blobs, pr["attributes"]["POSITION"]).astype(float)
    c = acc(g, blobs, pr["attributes"]["COLOR_0"]).astype(float)
    if c.max() > 1.5:
        c = c / 65535.0
    t = acc(g, blobs, pr["indices"]).reshape(-1, 3).astype(int)
    pid = np.round(c[:, 1] * 20).astype(int)
    out = []
    key = [(int(pid[i]), round(float(c[i, 0]), 2), round(float(c[i, 3]), 1), round(float(c[i, 2]), 2)) for i in range(len(v))]
    for k in sorted(set(key)):
        piece, surf, tag, sh = k
        if (piece == 0 and tag < 0.95) or piece in drop:
            continue
        sel = np.array([kk == k for kk in key])
        T = t[sel[t[:, 0]]]
        V, T = compact(v, T)
        out.append((V, T, surf, piece, tag, sh))
    return out


PIECE_BONE = {1: "Head", 2: "pelvis", 3: "spine_03", 4: "Head", 5: "spine_03", 6: "Head", 7: "spine_03", 8: "Head", 9: "Head", 10: "spine_02", 11: "spine_03", 13: "Head", 14: "spine_03", 0: "spine_02"}


def add_pieces(m, which, drop=()):
    hy = BV[np.abs(BV[:, 0]) < 0.12][:, 1].max()
    for V, T, surf, piece, tag, sh in old_pieces(which, drop):
        V = V.copy()
        if PIECE_BONE[piece] == "Head" and piece != 0:                         # the old skull was centred at (0, 1.62, 0), radii 0.105 x 0.125 x 0.115
            V = (V - [0, 1.62, 0]) * [0.98, 1.0, 1.0] + [0, 1.655, 0.004]
        if piece == 3:
            V[:, 2] += 0.045
        if piece == 10:
            V[:, 1] -= 0.02
        if piece == 5:
            V = (V - [0, 1.5, 0]) * [1.12, 1.0, 1.2] + [0, 1.5, 0.015]
        if piece == 11:
            V = V + np.stack([-np.sign(V[:, 0]) * 0.075, np.full(len(V), -0.012), np.full(len(V), 0.045)], 1)
        if piece in (7, 14):
            V = (V - [0, 1.4, 0]) * [1.08, 1.0, 1.25] + [0, 1.42, 0.0]
        w = rigid(V, PIECE_BONE[piece])
        if piece == 2:                                                        # (the far mesh keeps the old closed coat tail)
            V = V * [1.0, 1.0, 1.25] + [0, 0, 0.03]
            k = np.clip((0.95 - V[:, 1]) / 0.45, 0, 1) * 0.75
            lw = np.clip(0.5 - V[:, 0] / 0.2, 0, 1)
            w[:] = 0
            w[:, BI["pelvis"]] = 1 - k
            w[:, BI["thigh_l"]] = k * lw
            w[:, BI["thigh_r"]] = k * (1 - lw)
        if piece == 0:                                                        # umbrella: held by the right hand's side
            V = V + [0.10, 0.0, -0.17]
        m.p.append((V, T, surf, piece, tag, w, sh))


def new_pieces(m, lod):
    """own work: jacket collar, a cup in the drinker's hand and a phone are drawn by the hi mesh only."""
    # coat tail (archetypes with a long coat): hangs around the hips from under the jacket, open in front, pushed by the thighs; the lining shows inside
    if lod < 2:
        k = 12 if lod == 0 else 8
        gap = 0.16
        ys = [(0.92, 0.192, 0.160, 0.030), (0.62, 0.225, 0.195, 0.030), (0.36, 0.255, 0.225, 0.030)] if lod == 0 else [(0.92, 0.192, 0.160, 0.030), (0.36, 0.255, 0.225, 0.030)]
        rg = [ring(y, a, b, cz=c, k=k, a0=gap * (1 + i * 0.35), a1=2 * math.pi - gap * (1 + i * 0.35), closed=False) for i, (y, a, b, c) in enumerate(ys)]
        V = np.concatenate(rg)
        T = []
        for q in range(len(rg) - 1):
            for i in range(k - 1):
                a = q * k + i
                T += [[a, a + 1, a + k], [a + 1, a + k + 1, a + k]]
        T = orient(V, np.array(T), (0, 0.6, 0.03))
        kk = np.clip((0.93 - V[:, 1]) / 0.40, 0, 1) * 0.8
        lw = np.clip(0.5 - V[:, 0] / 0.16, 0, 1)                                # model x < 0 = left
        w = np.zeros((len(V), len(BONES)))
        w[:, BI["pelvis"]] = 1 - kk
        w[:, BI["thigh_l"]] = kk * lw
        w[:, BI["thigh_r"]] = kk * (1 - lw)
        m.p.append((V, T, 1.0, 2, 0.9, w, 0.9))
        m.p.append((V * [0.985, 1.0, 0.985], T[:, ::-1], 0.3, 2, 0.9, w, 0.5))
    if lod == 0:
        # a coffee cup (12) and a phone (17) in the right hand: the shader shows them with the clips that use them
        hd = REST["hand_r"]
        c = ring(0.0, 0.036, 0.036, k=8)
        d = ring(0.0, 0.028, 0.028, k=8)
        # the hand's frame in the bind pose: +X along the fingers, -Y the palm; the cup stands along -Z (the thumb's side)
        up = np.array([hd[0] + 0.095, hd[1] - 0.045, hd[2]])
        R0 = np.stack([d[:, 0], d[:, 2], np.full(8, 0.045)], 1) + up
        R1 = np.stack([c[:, 0], c[:, 2], np.full(8, -0.055)], 1) + up
        V, T = loft([R0, R1], (True, True))
        T = orient(V, T)
        m.p.append((V, T, 0.7, 12, 0.8, rigid(V, "hand_r"), 1.0))
        b = np.array([[x, y, z] for x in (-0.075, 0.075) for y in (-0.006, 0.006) for z in (-0.037, 0.037)]) + [hd[0] + 0.085, hd[1] - 0.034, hd[2]]
        T = np.array([[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]])
        m.p.append((b, orient(b, T), 0.15, 17, 0.8, rigid(b, "hand_r"), 1.0))
        # stand-up collar around the neck
        r0 = ring(1.462, 0.088, 0.085, cz=0.022, k=12)
        r1 = ring(1.515, 0.078, 0.076, cz=0.018, k=12)
        r1[:, 1] -= 0.028 * np.clip(-(r1[:, 2]) / 0.06, 0, 1)
        r2 = ring(1.512, 0.069, 0.067, cz=0.018, k=12)
        r2[:, 1] -= 0.028 * np.clip(-(r2[:, 2]) / 0.06, 0, 1)
        r3 = ring(1.462, 0.069, 0.067, cz=0.018, k=12)
        V, T = loft([r0, r1, r2, r3])
        a = orient(V[:24], T[:24], (0, 1.49, 0.02))
        T = np.concatenate([a, T[24:48], T[48:]])
        # inner faces look at the neck
        for i in range(24, len(T)):
            p = V[T[i]].mean(0)
            n = np.cross(V[T[i][1]] - V[T[i][0]], V[T[i][2]] - V[T[i][0]])
            want = np.array([-(p[0]), 0.3 if i < 48 else 0.0, -(p[2] - 0.018)])
            if i < 48:
                want = np.array([0, 1.0, 0])
            if n @ want < 0:
                T[i] = T[i][::-1]
        m.add(V, T, 1.0, 0, 0.0, weights_near(V))


def finish(m, name, bvh):
    """merge the parts: smooth normals per part, two strongest bones, baked occlusion."""
    V, N, S, B, I = [], [], [], [], []
    base = 0
    tr = 0
    for part in m.p:
        v, t, surf, piece, tag, w = part[:6]
        sh = part[6] if len(part) > 6 else None
        n = np.zeros_like(v)
        fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        # weld equal positions for the normals
        key = np.unique(np.round(v, 4), axis=0, return_inverse=True)[1].reshape(-1)
        acc_n = np.zeros((key.max() + 1, 3))
        for c in range(3):
            np.add.at(acc_n, key[t[:, c]], fn)
        n = acc_n[key]
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        o = np.argsort(-w, axis=1)[:, :2]
        wa = np.take_along_axis(w, o, 1)
        k = wa[:, 0] / np.maximum(wa.sum(1), 1e-9)
        k = np.where(k > 0.96, 1.0, k)
        ao = np.ones(len(v)) if sh is None else np.full(len(v), sh)
        if piece in (0, 15, 16, 18) and tag < 0.95 and sh is None:
            ao = np.array([occlusion(bvh, v[i], n[i]) for i in range(len(v))])
        V.append(v)
        N.append(n)
        S.append(np.stack([np.full(len(v), surf), np.full(len(v), piece / 20.0), ao, np.full(len(v), tag)], 1))
        B.append(np.stack([o[:, 0], o[:, 1], k * 255.0, np.zeros(len(v))], 1))
        I.append(t[:, ::-1] + base)                                            # Godot: clockwise fronts
        base += len(v)
        tr += len(t)
    V, N, S, B, I = [np.concatenate(x) for x in (V, N, S, B, I)]
    print("  parts", [(p[2], p[3], round(p[4], 1), len(p[1])) for p in m.p])
    print("MESH %-6s tris %d verts %d  y %.3f..%.3f" % (name, tr, len(V), V[:, 1].min(), V[:, 1].max()))
    return {"v": np.round(V, 4).reshape(-1).tolist(), "n": np.round(N, 3).reshape(-1).tolist(), "s": np.round(S, 4).reshape(-1).tolist(),
            "b": np.round(B).astype(int).reshape(-1).tolist(), "i": I.reshape(-1).astype(int).tolist()}


DIRS = []
for _i in range(40):
    _y = 1 - 2 * (_i + 0.5) / 40
    _r = math.sqrt(1 - _y * _y)
    _a = _i * 2.39996
    DIRS.append(Vector((_r * math.cos(_a), _y, _r * math.sin(_a))))


def occlusion(bvh, p, n):
    nn = Vector(n)
    o = Vector(p) + nn * 0.012
    hit = 0.0
    tot = 0.0
    for d in DIRS:
        k = d.dot(nn)
        if k <= 0.05:
            continue
        tot += k
        h = bvh.ray_cast(o, d, 0.35)
        if h[0] is not None:
            hit += k * (1.0 - h[3] / 0.35)
    return round(1.0 - 0.75 * hit / max(tot, 1e-6), 3)


def main():
    clips = build_clips()
    rows = []
    table = {}
    at = 0
    for name, fr, dur, stride in clips:
        n = len(fr)
        table[name] = {"row": at, "n": n, "dur": round(dur, 4), "stride": round(stride, 4)}
        for f in range(n + 1):                                                # the first frame again: the filter wraps
            Q, h = fr[f % n]
            P = fk(Q, h)
            for b in BONES:
                R = Q[b]
                T = P[b] - R @ REST[b]
                for r in range(3):
                    rows += [R[r, 0], R[r, 1], R[r, 2], T[r]]
        at += n + 1
    bv = BVHTree.FromPolygons([tuple(v) for v in BV], [tuple(t) for t in BT.tolist()])
    hi = clothed({"head": 620, "hands": 110, "jacket": 620, "legs": 420, "shoes": 90, "eyes": 40, "soft": 14})
    hair(hi, 150, 190)
    new_pieces(hi, 0)
    add_pieces(hi, "Citizen", (2,))
    near = clothed({"head": 130, "hands": 14, "jacket": 170, "legs": 112, "shoes": 22, "eyes": 0, "soft": 16})
    hair(near, 32, 36)
    new_pieces(near, 1)
    add_pieces(near, "Citizen", (0, 2, 4, 5))
    add_pieces(near, "CitizenFar", (1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 13, 14))      # its light umbrella and crest
    far = clothed({"head": 26, "hands": 6, "jacket": 76, "legs": 58, "shoes": 8, "eyes": 0, "soft": 18})
    hair(far, 22, 0, 18)                                                     # 18: one cut for everybody
    add_pieces(far, "CitizenFar")
    data = {"bones": BONES, "rest": {b: np.round(REST[b], 5).tolist() for b in REST}, "clips": table, "rows": at, "anim": np.round(np.array(rows), 5).tolist(),
            "meshes": {"hi": finish(hi, "hi", bv), "near": finish(near, "near", bv), "far": finish(far, "far", bv)}}
    json.dump(data, open(sys.argv[4], "w"), separators=(",", ":"))
    print("rows", at, table)


if __name__ == "__main__":
    main()
