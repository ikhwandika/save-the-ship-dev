"""Build, rig, texture, and export the full-body Abyssal Kraken (Step 5A) in Blender 5.3.

Usage:
  blender -b --factory-startup --python-exit-code 1 -P build_abyssal_kraken.py
"""

import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(SCRIPT_DIR, "textures")
EXPORT_DIR = os.path.join(SCRIPT_DIR, "export")
QA_DIR = os.path.join(SCRIPT_DIR, "qa_renders")

SHIP_GLB_PATH = os.path.join(EXPORT_DIR, "SS_Mayday_Modular.glb")
BLEND_PATH = os.path.join(SCRIPT_DIR, "abyssal_kraken_full.blend")
GLB_PATH = os.path.join(EXPORT_DIR, "AbyssalKraken_FullBody.glb")
FBX_PATH = os.path.join(EXPORT_DIR, "AbyssalKraken_FullBody.fbx")
QA_SHEET_PATH = os.path.join(QA_DIR, "kraken_vs_mayday_qa.png")

os.makedirs(TEX_DIR, exist_ok=True)
os.makedirs(EXPORT_DIR, exist_ok=True)
os.makedirs(QA_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def save_image(name: str, arr: np.ndarray, filepath: str, is_data: bool = False):
    h, w, _ = arr.shape
    img = bpy.data.images.new(name, width=w, height=h, alpha=False)
    img.pixels.foreach_set(arr.ravel())
    if is_data:
        img.colorspace_settings.name = "Non-Color"
    else:
        img.colorspace_settings.name = "sRGB"
    img.filepath_raw = filepath
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def generate_kraken_textures():
    """Generate 3 procedural 1024x1024 PBR texture sets (Skin, Suckers, Eye)."""
    size = 1024
    yy, xx = np.mgrid[0:size, 0:size]
    u = xx / float(size)
    v = yy / float(size)

    # 1. M_Kraken_Skin: deep abyssal dark teal/indigo-charcoal with mottling & bioluminescent ridges
    wave1 = np.sin(u * 2.0 * math.pi * 6.0 + np.sin(v * 2.0 * math.pi * 4.0) * 1.4)
    wave2 = np.cos(v * 2.0 * math.pi * 10.0 + np.sin(u * 2.0 * math.pi * 7.0) * 1.2)
    mottle = 0.5 + 0.25 * wave1 + 0.25 * wave2
    ridge = np.clip(np.sin(u * 2.0 * math.pi * 18.0 + wave1 * 0.8), 0.0, 1.0) ** 3

    skin_r = np.clip(0.018 + 0.032 * mottle + 0.02 * ridge, 0.0, 1.0)
    skin_g = np.clip(0.048 + 0.075 * mottle + 0.09 * ridge, 0.0, 1.0)
    skin_b = np.clip(0.068 + 0.095 * mottle + 0.13 * ridge, 0.0, 1.0)
    skin_col = np.ones((size, size, 4), dtype=np.float32)
    skin_col[:, :, 0] = skin_r
    skin_col[:, :, 1] = skin_g
    skin_col[:, :, 2] = skin_b

    # Wet leathery oceanic hide: roughness 0.38..0.62
    skin_rgh_val = np.clip(0.38 + 0.24 * (1.0 - mottle) - 0.08 * ridge, 0.34, 0.65)
    skin_rgh = np.ones((size, size, 4), dtype=np.float32)
    skin_rgh[:, :, :3] = skin_rgh_val[:, :, None]

    # Tangent-space OpenGL normal map (flat = 0.5, 0.5, 1.0)
    height = 0.5 * mottle + 0.5 * ridge
    dh_du = np.gradient(height, axis=1) * 4.5
    dh_dv = np.gradient(height, axis=0) * 4.5
    nx = -dh_du
    ny = -dh_dv
    nz = np.ones_like(height)
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    skin_nrm = np.ones((size, size, 4), dtype=np.float32)
    skin_nrm[:, :, 0] = np.clip((nx / nlen) * 0.5 + 0.5, 0.0, 1.0)
    skin_nrm[:, :, 1] = np.clip((ny / nlen) * 0.5 + 0.5, 0.0, 1.0)
    skin_nrm[:, :, 2] = np.clip((nz / nlen) * 0.5 + 0.5, 0.0, 1.0)

    img_skin_col = save_image("T_Kraken_Skin_Color", skin_col, os.path.join(TEX_DIR, "T_Kraken_Skin_Color.png"), is_data=False)
    img_skin_rgh = save_image("T_Kraken_Skin_Roughness", skin_rgh, os.path.join(TEX_DIR, "T_Kraken_Skin_Roughness.png"), is_data=True)
    img_skin_nrm = save_image("T_Kraken_Skin_Normal", skin_nrm, os.path.join(TEX_DIR, "T_Kraken_Skin_Normal.png"), is_data=True)

    # 2. M_Kraken_Suckers: fleshy abyssal plum / pale-coral inner cups & dark chitin
    suck_wave = 0.5 + 0.5 * np.sin(u * 2.0 * math.pi * 8.0) * np.cos(v * 2.0 * math.pi * 8.0)
    suck_col = np.ones((size, size, 4), dtype=np.float32)
    suck_col[:, :, 0] = np.clip(0.32 + 0.22 * suck_wave, 0.0, 1.0)
    suck_col[:, :, 1] = np.clip(0.16 + 0.14 * suck_wave, 0.0, 1.0)
    suck_col[:, :, 2] = np.clip(0.24 + 0.14 * suck_wave, 0.0, 1.0)

    suck_rgh_val = np.clip(0.30 + 0.22 * (1.0 - suck_wave), 0.28, 0.55)
    suck_rgh = np.ones((size, size, 4), dtype=np.float32)
    suck_rgh[:, :, :3] = suck_rgh_val[:, :, None]

    img_suck_col = save_image("T_Kraken_Suckers_Color", suck_col, os.path.join(TEX_DIR, "T_Kraken_Suckers_Color.png"), is_data=False)
    img_suck_rgh = save_image("T_Kraken_Suckers_Roughness", suck_rgh, os.path.join(TEX_DIR, "T_Kraken_Suckers_Roughness.png"), is_data=True)

    # 3. M_Kraken_Eye: glowing crimson-amber iris with vertical black abyssal slit pupil
    dx = (u - 0.5) * 2.0
    dy = (v - 0.5) * 2.0
    rad = np.sqrt(dx * dx + dy * dy)
    slit = np.sqrt((dx * 5.5) ** 2 + (dy * 1.1) ** 2)
    iris_mask = np.clip(1.0 - rad / 0.98, 0.0, 1.0)
    slit_mask = np.where(slit < 0.42, 0.0, 1.0)

    eye_col = np.ones((size, size, 4), dtype=np.float32)
    eye_col[:, :, 0] = np.clip((0.95 * iris_mask + 0.18) * slit_mask, 0.02, 1.0)
    eye_col[:, :, 1] = np.clip((0.36 * iris_mask + 0.04) * slit_mask, 0.01, 1.0)
    eye_col[:, :, 2] = np.clip((0.06 * iris_mask + 0.02) * slit_mask, 0.01, 1.0)

    eye_rgh = np.ones((size, size, 4), dtype=np.float32) * 0.10
    eye_rgh[:, :, 3] = 1.0

    img_eye_col = save_image("T_Kraken_Eye_Color", eye_col, os.path.join(TEX_DIR, "T_Kraken_Eye_Color.png"), is_data=False)
    img_eye_rgh = save_image("T_Kraken_Eye_Roughness", eye_rgh, os.path.join(TEX_DIR, "T_Kraken_Eye_Roughness.png"), is_data=True)

    return {
        "skin": (img_skin_col, img_skin_rgh, img_skin_nrm),
        "suckers": (img_suck_col, img_suck_rgh),
        "eye": (img_eye_col, img_eye_rgh),
    }


def create_pbr_materials(tex):
    def make_mat(name, col_img, rgh_img, nrm_img=None, emissive_strength=0.0):
        mat = bpy.data.materials.new(name=name)
        nt = mat.node_tree
        bsdf = None
        for n in nt.nodes:
            if n.type == "BSDF_PRINCIPLED":
                bsdf = n
                break
        if bsdf is None:
            bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")

        tex_c = nt.nodes.new("ShaderNodeTexImage")
        tex_c.image = col_img
        tex_c.location = (-450, 260)
        nt.links.new(tex_c.outputs["Color"], bsdf.inputs["Base Color"])

        tex_r = nt.nodes.new("ShaderNodeTexImage")
        tex_r.image = rgh_img
        tex_r.location = (-450, -20)
        nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

        if nrm_img is not None:
            tex_n = nt.nodes.new("ShaderNodeTexImage")
            tex_n.image = nrm_img
            tex_n.location = (-680, -320)
            nrm_node = nt.nodes.new("ShaderNodeNormalMap")
            nrm_node.location = (-360, -320)
            nrm_node.inputs["Strength"].default_value = 0.75
            nt.links.new(tex_n.outputs["Color"], nrm_node.inputs["Color"])
            nt.links.new(nrm_node.outputs["Normal"], bsdf.inputs["Normal"])

        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.35

        if emissive_strength > 0.0:
            if "Emission Color" in bsdf.inputs:
                nt.links.new(tex_c.outputs["Color"], bsdf.inputs["Emission Color"])
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emissive_strength

        return mat

    mat_skin = make_mat("M_Kraken_Skin", *tex["skin"], emissive_strength=0.0)
    mat_suckers = make_mat("M_Kraken_Suckers", *tex["suckers"], emissive_strength=0.0)
    mat_eye = make_mat("M_Kraken_Eye", *tex["eye"], emissive_strength=2.2)
    return mat_skin, mat_suckers, mat_eye


def import_ship_reference(col_ref):
    if not os.path.exists(SHIP_GLB_PATH):
        print(f"WARNING: Ship reference GLB not found at {SHIP_GLB_PATH}")
        return
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=SHIP_GLB_PATH)
    after = set(bpy.data.objects)
    new_objs = list(after - before)
    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))
    for ob in new_objs:
        for c in list(ob.users_collection):
            c.objects.unlink(ob)
        col_ref.objects.link(ob)
        if ob.type == "MESH":
            for corner in ob.bound_box:
                wc = ob.matrix_world @ Vector(corner)
                min_v.x = min(min_v.x, wc.x)
                min_v.y = min(min_v.y, wc.y)
                min_v.z = min(min_v.z, wc.z)
                max_v.x = max(max_v.x, wc.x)
                max_v.y = max(max_v.y, wc.y)
                max_v.z = max(max_v.z, wc.z)
    print(f"Imported REF_SS_Mayday ({len(new_objs)} objects): bounds X=[{min_v.x:.1f}, {max_v.x:.1f}] Y=[{min_v.y:.1f}, {max_v.y:.1f}] Z=[{min_v.z:.1f}, {max_v.z:.1f}]")


def add_lofted_tube(bm: bmesh.types.BMesh, points, radii, n_sides: int = 10, mat_index: int = 0, aspect_xy=(1.0, 1.0), ridge_amp: float = 0.0):
    """Build a smooth watertight parallel-transport tube along 3D points (quads/tris only)."""
    pts = [Vector(p) for p in points]
    n_pts = len(pts)
    assert n_pts >= 2

    tangents = []
    for i in range(n_pts):
        if i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == n_pts - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        if t.length < 1e-6:
            t = Vector((0, 0, 1))
        tangents.append(t)

    up_ref = Vector((0, 0, 1)) if abs(tangents[0].z) < 0.9 else Vector((1, 0, 0))
    n0 = tangents[0].cross(up_ref).normalized()
    b0 = tangents[0].cross(n0).normalized()

    frames = [(n0, b0)]
    for i in range(1, n_pts):
        t_prev = tangents[i - 1]
        t_curr = tangents[i]
        rot = t_prev.rotation_difference(t_curr)
        n_curr = (rot @ frames[-1][0]).normalized()
        b_curr = t_curr.cross(n_curr).normalized()
        frames.append((n_curr, b_curr))

    rings = []
    for i, (p, r, (n, b)) in enumerate(zip(pts, radii, frames)):
        ring = []
        for s in range(n_sides):
            ang = 2.0 * math.pi * s / n_sides
            ridge = 1.0 + ridge_amp * (1.0 if s == 0 else 0.0)
            rx = r * aspect_xy[0] * ridge * math.cos(ang)
            ry = r * aspect_xy[1] * math.sin(ang)
            v = bm.verts.new(p + n * rx + b * ry)
            ring.append(v)
        rings.append(ring)

    # Side quads
    for i in range(n_pts - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(n_sides):
            sn = (s + 1) % n_sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_index

    # Watertight end caps (triangle fan to center vert)
    v_start = bm.verts.new(pts[0] - tangents[0] * (radii[0] * 0.35))
    for s in range(n_sides):
        sn = (s + 1) % n_sides
        f = bm.faces.new((v_start, rings[0][sn], rings[0][s]))
        f.material_index = mat_index

    v_end = bm.verts.new(pts[-1] + tangents[-1] * (radii[-1] * 0.45))
    for s in range(n_sides):
        sn = (s + 1) % n_sides
        f = bm.faces.new((v_end, rings[-1][s], rings[-1][sn]))
        f.material_index = mat_index

    return frames


def add_sucker_cup(bm: bmesh.types.BMesh, center: Vector, normal: Vector, radius: float, mat_index: int = 1):
    """Add a compact watertight 6-sided sucker cup protruding slightly from the tentacle."""
    n = normal.normalized()
    ref = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    u = n.cross(ref).normalized()
    v = n.cross(u).normalized()

    sides = 6
    base_ring = []
    rim_ring = []
    for s in range(sides):
        ang = 2.0 * math.pi * s / sides
        dir_xy = u * math.cos(ang) + v * math.sin(ang)
        base_ring.append(bm.verts.new(center - n * (radius * 0.25) + dir_xy * (radius * 0.85)))
        rim_ring.append(bm.verts.new(center + n * (radius * 0.55) + dir_xy * radius))

    v_bot = bm.verts.new(center - n * (radius * 0.3))
    v_dimple = bm.verts.new(center + n * (radius * 0.25))

    for s in range(sides):
        sn = (s + 1) % sides
        f1 = bm.faces.new((base_ring[s], base_ring[sn], rim_ring[sn], rim_ring[s]))
        f1.material_index = mat_index
        f2 = bm.faces.new((v_bot, base_ring[sn], base_ring[s]))
        f2.material_index = mat_index
        f3 = bm.faces.new((v_dimple, rim_ring[s], rim_ring[sn]))
        f3.material_index = mat_index


def add_fin_blade(bm: bmesh.types.BMesh, root: Vector, tip: Vector, up_vec: Vector, width_base: float, thickness: float, mat_index: int = 0):
    """Watertight tapered cephalopod lateral mantle fin."""
    fwd = (tip - root).normalized()
    up = up_vec.normalized()
    side = fwd.cross(up).normalized()
    up = side.cross(fwd).normalized()

    pts = [
        root,
        root.lerp(tip, 0.35) + up * 2.5,
        root.lerp(tip, 0.72) + up * 4.5,
        tip + up * 3.0,
    ]
    w_list = [width_base, width_base * 1.15, width_base * 0.75, 0.8]
    t_list = [thickness, thickness * 0.8, thickness * 0.45, 0.35]

    rings = []
    for p, w, t in zip(pts, w_list, t_list):
        ring = [
            bm.verts.new(p + up * w),
            bm.verts.new(p + side * t),
            bm.verts.new(p - up * w * 0.6),
            bm.verts.new(p - side * t),
        ]
        rings.append(ring)

    for i in range(len(rings) - 1):
        for s in range(4):
            sn = (s + 1) % 4
            f = bm.faces.new((rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s]))
            f.material_index = mat_index

    v0 = bm.verts.new(pts[0] - fwd * 1.2)
    v1 = bm.verts.new(pts[-1] + fwd * 1.8)
    for s in range(4):
        sn = (s + 1) % 4
        f_a = bm.faces.new((v0, rings[0][sn], rings[0][s]))
        f_a.material_index = mat_index
        f_b = bm.faces.new((v1, rings[-1][s], rings[-1][sn]))
        f_b.material_index = mat_index


def catmull_rom_sample(ctrl_pts, n_samples: int):
    """Smoothly resample a polyline using centripetal-like Catmull-Rom interpolation."""
    pts = [Vector(p) for p in ctrl_pts]
    if len(pts) < 2:
        return pts
    ext = [pts[0] + (pts[0] - pts[1])] + pts + [pts[-1] + (pts[-1] - pts[-2])]
    out = []
    segs = len(pts) - 1
    for i in range(n_samples):
        u = (i / float(n_samples - 1)) * segs
        seg = min(int(u), segs - 1)
        t = u - seg
        p0, p1, p2, p3 = ext[seg], ext[seg + 1], ext[seg + 2], ext[seg + 3]
        t2 = t * t
        t3 = t2 * t
        pos = 0.5 * (
            (2.0 * p1)
            + (-p0 + p2) * t
            + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
            + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
        )
        out.append(pos)
    return out


def build_kraken_meshes(col_kraken, mat_skin, mat_suckers, mat_eye):
    """Build Kraken_Body, Kraken_Eye_L, Kraken_Eye_R and return (objects, bone_specs, tentacle_curves)."""
    bm = bmesh.new()

    # 1. Massive Submerged Lower Body + Towering Head + Bulbous Mantle off Starboard Bow (X=+44, Y=-26)
    body_spine = [
        Vector((44.0, -28.0, -18.0)),
        Vector((44.0, -27.5, -6.0)),
        Vector((43.5, -27.0, 6.0)),
        Vector((42.5, -26.5, 16.0)),   # Neck / Collar
        Vector((40.0, -26.0, 24.0)),   # Head center (staring across Bow Deck Y=-26..-32)
        Vector((42.5, -25.5, 32.0)),   # Mantle Lower
        Vector((46.5, -24.5, 42.0)),   # Mantle Mid (bulbous peak)
        Vector((51.0, -23.5, 51.0)),   # Mantle Top
        Vector((55.0, -22.5, 57.5)),   # Mantle Apex
    ]
    body_radii = [12.5, 13.8, 13.0, 10.6, 12.2, 13.6, 14.5, 9.8, 3.2]
    add_lofted_tube(bm, body_spine, body_radii, n_sides=24, mat_index=0, aspect_xy=(1.0, 1.15), ridge_amp=0.14)

    # Heavy Brow Ridges & Chitinous Beak/Maw facing -X (toward ship Bow Deck)
    brow_l = [Vector((35.5, -32.5, 28.0)), Vector((30.0, -33.0, 29.5)), Vector((26.5, -30.5, 28.5))]
    add_lofted_tube(bm, brow_l, [3.0, 2.4, 1.3], n_sides=10, mat_index=0)
    brow_r = [Vector((35.5, -19.5, 28.0)), Vector((30.0, -19.0, 29.5)), Vector((26.5, -21.5, 28.5))]
    add_lofted_tube(bm, brow_r, [3.0, 2.4, 1.3], n_sides=10, mat_index=0)

    # Maw / Beak Ring facing inward (-X)
    beak_pts = [Vector((36.0, -26.0, 18.5)), Vector((30.5, -26.0, 19.0)), Vector((27.5, -26.0, 19.5))]
    add_lofted_tube(bm, beak_pts, [5.5, 4.2, 2.0], n_sides=10, mat_index=1)

    # Lateral Mantle Fins
    add_fin_blade(
        bm,
        root=Vector((47.5, -34.0, 44.0)),
        tip=Vector((52.0, -49.0, 52.0)),
        up_vec=Vector((0.2, 0.0, 1.0)),
        width_base=5.2,
        thickness=1.2,
        mat_index=0,
    )
    add_fin_blade(
        bm,
        root=Vector((47.5, -15.0, 44.0)),
        tip=Vector((52.0, -1.0, 52.0)),
        up_vec=Vector((0.2, 0.0, 1.0)),
        width_base=5.2,
        thickness=1.2,
        mat_index=0,
    )

    # 2. Six Massive Coiling Tentacles wrapping BOTH sides of S.S. MAYDAY (clear of Deckhouse interior)
    tentacle_defs = {
        "Tentacle_BowStbd": {
            "ctrl": [
                (38.0, -32.0, 4.0),
                (35.0, -39.0, 14.0),
                (30.0, -46.0, 23.5),
                (21.0, -48.5, 28.5),
                (12.0, -47.0, 25.5),
                (6.0, -44.0, 19.5),
            ],
            "r0": 4.8, "r1": 1.1,
        },
        "Tentacle_BowPort": {
            "ctrl": [
                (35.0, -34.0, -4.0),
                (18.0, -68.0, -8.0),
                (0.0, -80.0, -2.0),
                (-22.0, -68.0, 8.0),
                (-31.0, -48.0, 20.5),
                (-20.0, -44.0, 21.0),
            ],
            "r0": 4.6, "r1": 1.05,
        },
        "Tentacle_MidStbd": {
            "ctrl": [
                (41.0, -20.0, 2.0),
                (37.5, -10.0, 9.0),
                (34.5, -2.0, 16.5),
                (30.5, 4.0, 20.5),
                (24.5, 6.0, 18.5),
                (22.0, 2.0, 15.0),
            ],
            "r0": 4.4, "r1": 1.0,
        },
        "Tentacle_MidPort": {
            "ctrl": [
                (38.0, -22.0, -10.0),
                (16.0, -12.0, -14.0),
                (-16.0, -8.0, -13.0),
                (-34.5, -2.0, 5.0),
                (-31.5, 2.0, 19.5),
                (-23.5, 4.0, 19.0),
            ],
            "r0": 4.4, "r1": 1.0,
        },
        "Tentacle_SternStbd": {
            "ctrl": [
                (42.0, -14.0, -2.0),
                (40.0, 10.0, 6.0),
                (36.0, 32.0, 16.0),
                (29.0, 44.0, 25.0),
                (18.0, 45.0, 23.0),
                (12.0, 42.0, 18.0),
            ],
            "r0": 4.6, "r1": 1.05,
        },
        "Tentacle_SternPort": {
            "ctrl": [
                (38.0, -12.0, -12.0),
                (26.0, 42.0, -10.0),
                (0.0, 79.0, -4.0),
                (-26.0, 64.0, 8.0),
                (-31.5, 46.0, 20.0),
                (-19.5, 44.0, 20.0),
            ],
            "r0": 4.5, "r1": 1.0,
        },
    }

    tentacle_samples = {}
    for t_name, t_def in tentacle_defs.items():
        pts = catmull_rom_sample(t_def["ctrl"], 28)
        radii = [t_def["r0"] + (t_def["r1"] - t_def["r0"]) * ((i / float(len(pts) - 1)) ** 0.85) for i in range(len(pts))]
        frames = add_lofted_tube(bm, pts, radii, n_sides=14, mat_index=0, ridge_amp=0.10)
        tentacle_samples[t_name] = pts

        # Add ventral sucker cups along the inner-facing side of the tentacle
        for idx in range(3, len(pts) - 2, 2):
            p = pts[idx]
            r = radii[idx]
            # Point sucker normal roughly toward ship centerline (X=0)
            to_ship = Vector((-p.x * 0.6, 0.0, 0.4)).normalized()
            add_sucker_cup(bm, p + to_ship * (r * 0.85), to_ship, radius=r * 0.36, mat_index=1)

    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    # Triangulate cleanly for Roblox & exact tri budget control (0 n-gons)
    bmesh.ops.triangulate(bm, faces=bm.faces)

    mesh_body = bpy.data.meshes.new("Kraken_Body_Mesh")
    bm.to_mesh(mesh_body)
    bm.free()

    ob_body = bpy.data.objects.new("Kraken_Body", mesh_body)
    col_kraken.objects.link(ob_body)
    ob_body.data.materials.append(mat_skin)
    ob_body.data.materials.append(mat_suckers)

    # Smooth shading
    for p in ob_body.data.polygons:
        p.use_smooth = True

    # UV Unwrap Kraken_Body cleanly into 0..1
    uv_layer = ob_body.data.uv_layers.new(name="UVMap")
    for poly in ob_body.data.polygons:
        for li in poly.loop_indices:
            v = ob_body.data.vertices[ob_body.data.loops[li].vertex_index].co
            # Cylindrical-ish deterministic UV wrapped cleanly into [0.02, 0.98]
            u_coord = ((math.atan2(v.y + 26.0, v.x - 44.0) / (2.0 * math.pi)) + 0.5) * 0.96 + 0.02
            v_coord = (abs(math.sin(v.z * 0.03 + v.y * 0.015))) * 0.96 + 0.02
            uv_layer.data[li].uv = (u_coord, v_coord)

    # 3. Eyes: Kraken_Eye_L & Kraken_Eye_R (separate named MeshParts so MonsterEventService flares them!)
    eye_specs = [
        ("Kraken_Eye_L", Vector((27.2, -31.5, 25.0))),
        ("Kraken_Eye_R", Vector((27.2, -20.5, 25.0))),
    ]
    eye_objs = []
    for e_name, e_pos in eye_specs:
        ebm = bmesh.new()
        bmesh.ops.create_icosphere(ebm, subdivisions=2, radius=2.6)
        for v in ebm.verts:
            v.co.x *= 0.85
            v.co.z *= 1.15
            v.co += e_pos
        bmesh.ops.recalc_face_normals(ebm, faces=ebm.faces)
        emesh = bpy.data.meshes.new(e_name + "_Mesh")
        ebm.to_mesh(emesh)
        ebm.free()
        eob = bpy.data.objects.new(e_name, emesh)
        col_kraken.objects.link(eob)
        eob.data.materials.append(mat_eye)
        for p in eob.data.polygons:
            p.use_smooth = True
        e_uv = eob.data.uv_layers.new(name="UVMap")
        for poly in eob.data.polygons:
            for li in poly.loop_indices:
                co = eob.data.vertices[eob.data.loops[li].vertex_index].co - e_pos
                e_uv.data[li].uv = (
                    max(0.02, min(0.98, 0.5 + (co.y / 6.0))),
                    max(0.02, min(0.98, 0.5 + (co.z / 6.8))),
                )
        eye_objs.append((eob, e_pos))

    return ob_body, eye_objs, tentacle_samples


def build_armature_and_skin(col_kraken, ob_body, eye_objs, tentacle_samples):
    """Create KrakenRig with PivotRoot at (0,0,0), 47 deform bones, <=4 weights/vert, and Idle Coil action."""
    arm_data = bpy.data.armatures.new("KrakenRig_Data")
    arm_ob = bpy.data.objects.new("KrakenRig", arm_data)
    col_kraken.objects.link(arm_ob)

    bpy.context.view_layer.objects.active = arm_ob
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def add_bone(name, head, tail, parent=None, deform=True):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.parent = parent
        b.use_deform = deform
        return b

    # PivotRoot at origin (0,0,0) - NO weights on PivotRoot!
    b_pivot = add_bone("PivotRoot", (0, 0, 0), (0, 0, 6), parent=None, deform=False)
    b_body = add_bone("Body_Root", (44, -27, -6), (43.5, -27, 10), parent=b_pivot, deform=True)
    b_head = add_bone("Head", (43.5, -27, 10), (40.5, -26, 25), parent=b_body, deform=True)
    b_m1 = add_bone("Mantle_Lower", (40.5, -26, 25), (44.0, -25, 35), parent=b_head, deform=True)
    b_m2 = add_bone("Mantle_Mid", (44.0, -25, 35), (49.0, -24, 46), parent=b_m1, deform=True)
    b_m3 = add_bone("Mantle_Top", (49.0, -24, 46), (55.0, -22.5, 57.5), parent=b_m2, deform=True)

    b_jaw = add_bone("Jaw_Beak", (37, -26, 19), (28, -26, 19.5), parent=b_head, deform=True)
    b_eye_l = add_bone("Eye_L", (31.0, -31.5, 25.0), (26.0, -31.5, 25.0), parent=b_head, deform=True)
    b_eye_r = add_bone("Eye_R", (31.0, -20.5, 25.0), (26.0, -20.5, 25.0), parent=b_head, deform=True)
    b_fin_l = add_bone("Fin_L", (47.5, -34.0, 44.0), (52.0, -49.0, 52.0), parent=b_m2, deform=True)
    b_fin_r = add_bone("Fin_R", (47.5, -15.0, 44.0), (52.0, -1.0, 52.0), parent=b_m2, deform=True)

    tentacle_bone_chains = {}
    for t_name, pts in tentacle_samples.items():
        # Sample 6 bones along the 28-point tentacle curve
        idxs = [0, 4, 9, 14, 19, 24, 27]
        parent_b = b_body
        chain = []
        for k in range(6):
            p0 = pts[idxs[k]]
            p1 = pts[idxs[k + 1]]
            bn = f"{t_name}_{k + 1}"
            b = add_bone(bn, p0, p1, parent=parent_b, deform=True)
            chain.append((bn, p0, p1))
            parent_b = b
        tentacle_bone_chains[t_name] = chain

    bpy.ops.object.mode_set(mode="OBJECT")

    # Parent meshes to Armature with Armature modifier
    for mesh_ob in [ob_body] + [eob for eob, _ in eye_objs]:
        mesh_ob.parent = arm_ob
        mod = mesh_ob.modifiers.new(name="Armature", type="ARMATURE")
        mod.object = arm_ob

    # Eye vertex groups: 100% rigid to Eye_L / Eye_R
    for (eob, _), bn in zip(eye_objs, ["Eye_L", "Eye_R"]):
        vg = eob.vertex_groups.new(name=bn)
        vg.add([v.index for v in eob.data.vertices], 1.0, "REPLACE")

    # Body + Tentacles vertex groups via spatial segment distance (<= 4 weights, normalized, 0 on PivotRoot)
    deform_segments = [
        ("Body_Root", Vector((44, -27, -18)), Vector((43.5, -27, 14)), 14.0),
        ("Head", Vector((43.5, -27, 14)), Vector((40.5, -26, 26)), 14.0),
        ("Mantle_Lower", Vector((40.5, -26, 26)), Vector((44.0, -25, 36)), 14.0),
        ("Mantle_Mid", Vector((44.0, -25, 36)), Vector((49.0, -24, 48)), 15.0),
        ("Mantle_Top", Vector((49.0, -24, 48)), Vector((55.0, -22.5, 58)), 12.0),
        ("Jaw_Beak", Vector((36.5, -26, 18.5)), Vector((27.0, -26, 19.5)), 6.5),
        ("Fin_L", Vector((47.5, -34.0, 44.0)), Vector((52.0, -49.0, 52.0)), 8.0),
        ("Fin_R", Vector((47.5, -15.0, 44.0)), Vector((52.0, -1.0, 52.0)), 8.0),
    ]
    for t_name, chain in tentacle_bone_chains.items():
        for bn, p0, p1 in chain:
            deform_segments.append((bn, p0, p1, 6.5))

    vg_map = {}
    for bn, _, _, _ in deform_segments:
        if bn not in vg_map:
            vg_map[bn] = ob_body.vertex_groups.new(name=bn)

    def pt_seg_dist(p: Vector, a: Vector, b: Vector) -> float:
        ab = b - a
        ab_len2 = ab.length_squared
        if ab_len2 < 1e-8:
            return (p - a).length
        t = max(0.0, min(1.0, (p - a).dot(ab) / ab_len2))
        proj = a + ab * t
        return (p - proj).length

    for v in ob_body.data.vertices:
        co = v.co
        scored = []
        for bn, a, b, rad in deform_segments:
            d = pt_seg_dist(co, a, b)
            # Tight falloff so tentacles don't pull unrelated body parts
            w = math.exp(-((d / (rad * 0.45)) ** 2))
            if w > 0.01:
                scored.append((w, bn))
        if not scored:
            scored = [(1.0, "Body_Root")]
        scored.sort(key=lambda x: x[0], reverse=True)
        top4 = scored[:4]
        total_w = sum(w for w, _ in top4)
        for w, bn in top4:
            vg_map[bn].add([v.index], w / total_w, "REPLACE")

    # Author a subtle Kraken_Coil_Idle looping Action (frames 1..60 @ 24fps)
    bpy.context.scene.render.fps = 24
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = 60

    action = bpy.data.actions.new(name="Kraken_Coil_Idle")
    arm_ob.animation_data_create()
    arm_ob.animation_data.action = action

    for frame in (1, 16, 31, 46, 60):
        bpy.context.scene.frame_set(frame)
        phase = (frame - 1) / 59.0 * 2.0 * math.pi
        for pb in arm_ob.pose.bones:
            pb.rotation_mode = "XYZ"
            if pb.name in ("Head", "Mantle_Lower", "Mantle_Mid"):
                pb.rotation_euler = Euler((math.sin(phase) * 0.04, 0.0, math.cos(phase) * 0.03), "XYZ")
                pb.keyframe_insert(data_path="rotation_euler", frame=frame)
            elif pb.name in ("Fin_L", "Fin_R"):
                sign = 1.0 if pb.name == "Fin_L" else -1.0
                pb.rotation_euler = Euler((0.0, sign * math.sin(phase) * 0.14, 0.0), "XYZ")
                pb.keyframe_insert(data_path="rotation_euler", frame=frame)
            elif pb.name.startswith("Tentacle_") and (pb.name.endswith("_3") or pb.name.endswith("_4") or pb.name.endswith("_5")):
                pb.rotation_euler = Euler((math.sin(phase + hash(pb.name) % 5) * 0.09, 0.0, math.cos(phase) * 0.07), "XYZ")
                pb.keyframe_insert(data_path="rotation_euler", frame=frame)

    bpy.context.scene.frame_set(1)
    return arm_ob


def export_kraken_only(col_kraken):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in col_kraken.objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = bpy.data.objects["KrakenRig"]

    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
        export_animations=True,
    )
    print(f"Exported GLB: {GLB_PATH} ({os.path.getsize(GLB_PATH)} bytes)")

    bpy.ops.export_scene.fbx(
        filepath=FBX_PATH,
        use_selection=True,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_UNITS",
        bake_space_transform=False,
        object_types={"ARMATURE", "MESH"},
        use_mesh_modifiers=True,
        mesh_smooth_type="FACE",
        use_triangles=True,
        add_leaf_bones=False,
        primary_bone_axis="Y",
        secondary_bone_axis="X",
        bake_anim=True,
        path_mode="COPY",
        embed_textures=True,
    )
    print(f"Exported FBX: {FBX_PATH} ({os.path.getsize(FBX_PATH)} bytes)")


def render_qa_comparison(col_qa):
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except Exception:
        scene.render.engine = "BLENDER_WORKBENCH"

    world = bpy.data.worlds.new("KrakenQAWorld")
    scene.world = world
    wn = world.node_tree
    wn.nodes.clear()
    bg = wn.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.14, 0.22, 0.30, 1.0)
    bg.inputs["Strength"].default_value = 1.15
    wout = wn.nodes.new("ShaderNodeOutputWorld")
    wn.links.new(bg.outputs["Background"], wout.inputs["Surface"])

    sun_data = bpy.data.lights.new("QAKeySun", type="SUN")
    sun_data.energy = 3.5
    sun_data.color = (0.95, 0.96, 1.0)
    sun = bpy.data.objects.new("QAKeySun", sun_data)
    sun.rotation_euler = (math.radians(45), math.radians(-20), math.radians(-40))
    col_qa.objects.link(sun)

    fill_data = bpy.data.lights.new("QAFillSun", type="SUN")
    fill_data.energy = 1.6
    fill_data.color = (0.55, 0.78, 0.95)
    fill = bpy.data.objects.new("QAFillSun", fill_data)
    fill.rotation_euler = (math.radians(60), 0, math.radians(135))
    col_qa.objects.link(fill)

    # Ocean plane for waterline reference (Z = 0)
    obm = bmesh.new()
    bmesh.ops.create_grid(obm, x_segments=4, y_segments=4, size=220)
    omesh = bpy.data.meshes.new("QA_OceanPlane")
    obm.to_mesh(omesh)
    obm.free()
    ocean_ob = bpy.data.objects.new("QA_OceanPlane", omesh)
    col_qa.objects.link(ocean_ob)
    omat = bpy.data.materials.new("M_QA_Ocean")
    bsdf = next(n for n in omat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.04, 0.14, 0.24, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.25
    ocean_ob.data.materials.append(omat)

    w, h = 1024, 680
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.image_settings.file_format = "PNG"

    cam_data = bpy.data.cameras.new("KrakenQACam")
    cam = bpy.data.objects.new("KrakenQACam", cam_data)
    col_qa.objects.link(cam)
    scene.camera = cam

    views = [
        ("bow_front", 32, Vector((-18, -145, 36)), Vector((12, -20, 22))),
        ("side_profile", 34, Vector((-165, -5, 34)), Vector((15, -5, 22))),
        ("deck_pov", 26, Vector((-12, -52, 22)), Vector((38, -26, 26))),
        ("top_34", 36, Vector((130, -135, 118)), Vector((8, -5, 16))),
    ]
    imgs = []
    for tag, lens, loc, target in views:
        cam_data.lens = lens
        cam.location = loc
        cam.rotation_euler = (target - loc).to_track_quat("-Z", "Y").to_euler()
        p = os.path.join(QA_DIR, f"kraken_{tag}.png")
        scene.render.filepath = p
        bpy.ops.render.render(write_still=True)
        imgs.append(p)

    loaded = [bpy.data.images.load(p) for p in imgs]
    sheet = np.zeros((h * 2, w * 2, 4), dtype=np.float32)
    for img_b, (ox, oy) in zip(loaded, [(0, h), (w, h), (0, 0), (w, 0)]):
        px = np.array(img_b.pixels[:], dtype=np.float32).reshape((h, w, 4))
        sheet[oy:oy + h, ox:ox + w, :] = px
    out_img = bpy.data.images.new("kraken_vs_mayday_qa", width=w * 2, height=h * 2, alpha=False)
    out_img.pixels.foreach_set(sheet.ravel())
    out_img.filepath_raw = QA_SHEET_PATH
    out_img.file_format = "PNG"
    out_img.save()
    print(f"Rendered QA Comparison Sheet: {QA_SHEET_PATH}")


def main():
    clear_scene()
    col_ref = bpy.data.collections.new("REF_SS_Mayday")
    col_kraken = bpy.data.collections.new("AbyssalKraken_FullBody")
    col_qa = bpy.data.collections.new("QA_Studio")
    bpy.context.scene.collection.children.link(col_ref)
    bpy.context.scene.collection.children.link(col_kraken)
    bpy.context.scene.collection.children.link(col_qa)

    import_ship_reference(col_ref)
    tex = generate_kraken_textures()
    mat_skin, mat_suckers, mat_eye = create_pbr_materials(tex)
    ob_body, eye_objs, tentacle_samples = build_kraken_meshes(col_kraken, mat_skin, mat_suckers, mat_eye)
    arm_ob = build_armature_and_skin(col_kraken, ob_body, eye_objs, tentacle_samples)

    total_tris = len(ob_body.data.polygons) + sum(len(e.data.polygons) for e, _ in eye_objs)
    print("=== ABYSSAL KRAKEN STEP 5A REPORT ===")
    print(f"  Kraken_Body tris: {len(ob_body.data.polygons)}")
    for eob, _ in eye_objs:
        print(f"  {eob.name} tris: {len(eob.data.polygons)}")
    print(f"  TOTAL_TRIS: {total_tris}")
    print(f"  TOTAL_BONES: {len(arm_ob.data.bones)}")
    print(f"  MATERIALS: {len(bpy.data.materials)} (M_Kraken_Skin, M_Kraken_Suckers, M_Kraken_Eye)")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    export_kraken_only(col_kraken)
    render_qa_comparison(col_qa)


if __name__ == "__main__":
    main()
