#!/usr/bin/env python3
"""Build a patient head mesh from the CC0 MakeHuman base mesh and macro targets.

usage: mh_build.py <mh_dir> <out.obj> <out.json> '<params json>'
params: {"gender": 0..1 (1 = male), "age": years, "eth": [african, asian, caucasian],
         "weight": -1..1, "ears": {"r-ear-lobe-incr": 0.5, ...}}
Output: subdivided head+neck mesh (OBJ, metres, facing +Z, right ear toward -X) and
metadata (eye centres, ear canal opening, ear outward direction).
"""
import json
import sys

import numpy as np


def load_obj(path):
    vs, vts, faces = [], [], []
    group = None
    for line in open(path):
        if line.startswith('v '):
            vs.append([float(x) for x in line.split()[1:4]])
        elif line.startswith('vt '):
            vts.append([float(x) for x in line.split()[1:3]])
        elif line.startswith('g '):
            group = line.split()[1]
        elif line.startswith('f '):
            parts = line.split()[1:]
            vi = [int(p.split('/')[0]) - 1 for p in parts]
            ti = [int(p.split('/')[1]) - 1 for p in parts]
            faces.append((group, vi, ti))
    return np.array(vs), np.array(vts), faces


def load_target(path):
    idx, d = [], []
    for line in open(path):
        if line.startswith('#') or not line.strip():
            continue
        p = line.split()
        idx.append(int(p[0]))
        d.append([float(p[1]), float(p[2]), float(p[3])])
    return np.array(idx, dtype=int), np.array(d)


def group_center(vs, faces, name):
    ids = set()
    for g, vi, _ in faces:
        if g == name:
            ids.update(vi)
    return vs[sorted(ids)].mean(axis=0)


def catmull_clark(V, F, T, FT):
    """One Catmull-Clark step on a mixed tri/quad mesh with face-varying UVs."""
    nv = len(V)
    face_pts = np.array([V[f].mean(axis=0) for f in F])
    face_uv = np.array([T[ft].mean(axis=0) for ft in FT])
    edge_faces = {}
    for fi, f in enumerate(F):
        for k in range(len(f)):
            a, b = f[k], f[(k + 1) % len(f)]
            edge_faces.setdefault((min(a, b), max(a, b)), []).append(fi)
    edge_index = {}
    edge_pts = []
    for e, fs in edge_faces.items():
        mid = (V[e[0]] + V[e[1]]) / 2
        if len(fs) == 2:
            p = (V[e[0]] + V[e[1]] + face_pts[fs[0]] + face_pts[fs[1]]) / 4
        else:
            p = mid
        edge_index[e] = nv + len(edge_pts)
        edge_pts.append(p)
    # move original vertices
    v_faces = [[] for _ in range(nv)]
    v_edges = [[] for _ in range(nv)]
    for fi, f in enumerate(F):
        for v in f:
            v_faces[v].append(fi)
    for e, fs in edge_faces.items():
        v_edges[e[0]].append(e)
        v_edges[e[1]].append(e)
    newV = V.copy()
    for v in range(nv):
        n = len(v_faces[v])
        if n == 0:
            continue
        boundary = [e for e in v_edges[v] if len(edge_faces[e]) == 1]
        if boundary:
            if len(boundary) == 2:
                o = [V[e[0] if e[1] == v else e[1]] for e in boundary]
                newV[v] = 0.75 * V[v] + 0.125 * (o[0] + o[1])
            continue
        Fa = face_pts[v_faces[v]].mean(axis=0)
        R = np.array([(V[e[0]] + V[e[1]]) / 2 for e in v_edges[v]]).mean(axis=0)
        newV[v] = (Fa + 2 * R + (n - 3) * V[v]) / n
    allV = np.vstack([newV, np.array(edge_pts), face_pts])
    fbase = nv + len(edge_pts)
    # UVs: face-varying, appended as we go
    uvs = list(T)
    newF, newFT = [], []
    for fi, (f, ft) in enumerate(zip(F, FT)):
        n = len(f)
        fp = fbase + fi
        fuv = len(uvs); uvs.append(face_uv[fi])
        e_uv = []
        for k in range(n):
            uvs.append((T[ft[k]] + T[ft[(k + 1) % n]]) / 2)
            e_uv.append(len(uvs) - 1)
        for k in range(n):
            a = f[k]
            e_next = edge_index[(min(a, f[(k + 1) % n]), max(a, f[(k + 1) % n]))]
            e_prev = edge_index[(min(a, f[k - 1]), max(a, f[k - 1]))]
            newF.append([a, e_next, fp, e_prev])
            newFT.append([ft[k], e_uv[k], fuv, e_uv[k - 1]])
    return allV, newF, np.array(uvs), newFT


def main():
    mh_dir, out_obj, out_json, params = sys.argv[1], sys.argv[2], sys.argv[3], json.loads(sys.argv[4])
    V, T, faces = load_obj(f'{mh_dir}/base.obj')
    age = params.get('age', 25)
    g = params.get('gender', 1.0)
    eth = params.get('eth', [0, 0, 1])
    # MakeHuman macro weights: child(11) -> young(25) -> old(90)
    if age <= 25:
        aw = {'child': max(0, (25 - age) / 14.0), 'young': min(1, (age - 11) / 14.0)}
    else:
        aw = {'young': max(0, 1 - (age - 25) / 65.0), 'old': min(1, (age - 25) / 65.0)}
    gw = {'female': 1 - g, 'male': g}
    names = ['african', 'asian', 'caucasian']
    D = np.zeros_like(V)
    for ei, en in enumerate(names):
        for gn, gv in gw.items():
            for an, av in aw.items():
                w = eth[ei] * gv * av
                if w <= 0:
                    continue
                idx, d = load_target(f'{mh_dir}/t/macrodetails/{en}-{gn}-{an}.target')
                D[idx] += d * w
    wt = params.get('weight', 0.0)
    if wt > 0:
        for gn, gv in gw.items():
            for an, av in aw.items():
                if an == 'child':
                    continue
                try:
                    idx, d = load_target(f'{mh_dir}/t/macrodetails/universal-{gn}-{an}-averagemuscle-maxweight.target')
                    D[idx] += d * wt * gv * av
                except FileNotFoundError:
                    pass
    for tn, w in params.get('ears', {}).items():
        for side in ('r', 'l'):
            idx, d = load_target(f'{mh_dir}/t/ears/{tn.replace("r-", side + "-", 1)}.target') if side == 'r' else (None, None)
            if idx is not None:
                D[idx] += d * w
    V = V + D

    eye_l = group_center(V, faces, 'joint-l-eye')
    eye_r = group_center(V, faces, 'joint-r-eye')
    # keep the head and neck of the body group
    body = [(vi, ti) for gname, vi, ti in faces if gname == 'body']
    head_y = min(eye_l[1], eye_r[1])
    cut = head_y - 2.3  # decimetres below the eyes
    keep = [(vi, ti) for vi, ti in body if V[vi][:, 1].min() > cut]
    used = sorted({v for vi, _ in keep for v in vi})
    remap = {v: i for i, v in enumerate(used)}
    Vh = V[used]
    F = [[remap[v] for v in vi] for vi, _ in keep]
    FT = [list(ti) for _, ti in keep]
    for _ in range(params.get('subdiv', 1)):
        Vh, F, T, FT = catmull_clark(Vh, F, T, FT)
    # MakeHuman units are decimetres; centre between the eyes, metres
    origin = (eye_l + eye_r) / 2
    Vm = (Vh - origin) * 0.1
    # right ear: base mesh right side is -X
    rear_idx, _ = load_target(f'{mh_dir}/t/ears/r-ear-flap-incr.target')
    ear_pts = (V[rear_idx] - origin) * 0.1
    ear_c = ear_pts.mean(axis=0)
    # canal opening: a bit forward and inward of the ear's centroid
    canal = ear_c + np.array([0.012, -0.004, 0.006])
    # normals
    N = np.zeros_like(Vm)
    for f in F:
        for k in range(1, len(f) - 1):
            a, b, c = Vm[f[0]], Vm[f[k]], Vm[f[k + 1]]
            n = np.cross(b - a, c - a)
            N[f[0]] += n; N[f[k]] += n; N[f[k + 1]] += n
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-12
    with open(out_obj, 'w') as o:
        o.write('# generated from the CC0 MakeHuman base mesh\n')
        for v in Vm:
            o.write(f'v {v[0]:.5f} {v[1]:.5f} {v[2]:.5f}\n')
        for t in T:
            o.write(f'vt {t[0]:.5f} {t[1]:.5f}\n')
        for n in N:
            o.write(f'vn {n[0]:.4f} {n[1]:.4f} {n[2]:.4f}\n')
        for f, ft in zip(F, FT):
            for k in range(1, len(f) - 1):
                idx = [0, k, k + 1]
                o.write('f ' + ' '.join(f'{f[i] + 1}/{ft[i] + 1}/{f[i] + 1}' for i in idx) + '\n')
    meta = {
        'eye_l': ((eye_l - origin) * 0.1).tolist(),
        'eye_r': ((eye_r - origin) * 0.1).tolist(),
        'ear_r': ear_c.tolist(),
        'canal_r': canal.tolist(),
        'verts': len(Vm), 'faces': len(F),
    }
    json.dump(meta, open(out_json, 'w'), indent=1)
    print(meta)


if __name__ == '__main__':
    main()
