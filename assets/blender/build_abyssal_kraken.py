"""Build, rig, texture, and export the reworked full-body Abyssal Kraken (Step 5A) in Blender 5.3.

Usage:
  blender -b --factory-startup --python-exit-code 1 -P build_abyssal_kraken.py
"""

import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(SCRIPT_DIR, "textures")
EXPORT_DIR = os.path.join(SCRIPT_DIR, "export")
QA_DIR = os.path.join(SCRIPT_DIR, "qa_renders")

SHIP_GLB_PATH = os.path.join(EXPORT_DIR, "SS_Mayday_Modular.glb")
BLEND_PATH = os.path.join(SCRIPT_DIR, "abyssal_kraken_full.blend")
GLB_PATH = os.path.join(EXPORT_DIR, "AbyssalKraken_FullBody.glb")
FBX_PATH = os.path.join(EXPORT_DIR, "AbyssalKraken_FullBody.fbx")
QA_SHEET_PATH = os.path.join(QA_DIR, "kraken_vs_mayday_qa.png")
FACE_ORIENT_PATH = os.path.join(QA_DIR, "kraken_face_orientation_qa.png")

os.makedirs(TEX_DIR, exist_ok=True)
os.makedirs(EXPORT_DIR, exist_ok=True)
os.makedirs(QA_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def save_image(name: str, arr: np.ndarray, filepath: str, is_data: bool = False):
    h, w, _ = arr.shape
    img = bpy.data.images.new(name, width=w, height=h, alpha=False)
    img.colorspace_settings.name = "Non-Color" if is_data else "sRGB"
    img.pixels.foreach_set(arr.ravel())
    img.update()
    img.filepath_raw = filepath
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def generate_kraken_textures():
    """Generate 3 high-contrast 1024x1024 PBR texture sets (Skin, Suckers, Eye)."""
    size = 1024
    yy, xx = np.mgrid[0:size, 0:size]
    u = xx / float(size)
    v = yy / float(size)

    # 1. M_Kraken_Skin: deep midnight-indigo / dark crimson-slate with subtle organic bioluminescent abyssal pores
    w1 = np.sin(u * 2.0 * math.pi * 5.0 + np.sin(v * 2.0 * math.pi * 3.0) * 1.3)
    w2 = np.cos(v * 2.0 * math.pi * 9.0 + np.sin(u * 2.0 * math.pi * 6.0) * 1.1)
    mottle = 0.5 + 0.25 * w1 + 0.25 * w2
    crimson_vein = np.clip(np.sin(u * 2.0 * math.pi * 12.0 + w1 * 1.1), 0.0, 1.0) ** 3
    bio_pore = np.clip(np.sin(u * 2.0 * math.pi * 16.0) * np.cos(v * 2.0 * math.pi * 16.0), 0.0, 1.0) ** 14

    # Deep abyssal indigo-teal base with bold dark crimson & subtle organic bioluminescent pores
    skin_r = np.clip(0.035 + 0.040 * mottle + 0.22 * crimson_vein + 0.01 * bio_pore, 0.0, 1.0)
    skin_g = np.clip(0.095 + 0.075 * mottle + 0.02 * crimson_vein + 0.15 * bio_pore, 0.0, 1.0)
    skin_b = np.clip(0.165 + 0.115 * mottle + 0.06 * crimson_vein + 0.22 * bio_pore, 0.0, 1.0)

    skin_col = np.ones((size, size, 4), dtype=np.float32)
    skin_col[:, :, 0] = skin_r
    skin_col[:, :, 1] = skin_g
    skin_col[:, :, 2] = skin_b

    # Leathery wet hide roughness: 0.56..0.72 (prevents washed-out sky mirror reflection)
    skin_rgh_val = np.clip(0.56 + 0.16 * (1.0 - mottle) - 0.04 * crimson_vein, 0.52, 0.75)
    skin_rgh = np.ones((size, size, 4), dtype=np.float32)
    skin_rgh[:, :, :3] = skin_rgh_val[:, :, None]

    # Clean OpenGL tangent-space normal map (gentle muscular texture, no harsh normal-flip artifacts)
    height = 0.45 * mottle + 0.35 * crimson_vein + 0.20 * bio_pore
    dh_du = np.gradient(height, axis=1) * 2.4
    dh_dv = np.gradient(height, axis=0) * 2.4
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

    # 2. M_Kraken_Suckers: high-contrast pale bone-cream (#DEC0A4) with fleshy coral-plum center dimples (#8A3642)
    rad_c = np.sqrt(((u - 0.5) * 2.0) ** 2 + ((v - 0.5) * 2.0) ** 2)
    cup_dimple = np.clip(1.0 - rad_c / 0.55, 0.0, 1.0) ** 1.4
    suck_col = np.ones((size, size, 4), dtype=np.float32)
    suck_col[:, :, 0] = np.clip(0.87 * (1.0 - cup_dimple) + 0.54 * cup_dimple, 0.0, 1.0)
    suck_col[:, :, 1] = np.clip(0.75 * (1.0 - cup_dimple) + 0.21 * cup_dimple, 0.0, 1.0)
    suck_col[:, :, 2] = np.clip(0.64 * (1.0 - cup_dimple) + 0.26 * cup_dimple, 0.0, 1.0)

    suck_rgh_val = np.clip(0.36 + 0.12 * cup_dimple, 0.34, 0.50)
    suck_rgh = np.ones((size, size, 4), dtype=np.float32)
    suck_rgh[:, :, :3] = suck_rgh_val[:, :, None]

    img_suck_col = save_image("T_Kraken_Suckers_Color", suck_col, os.path.join(TEX_DIR, "T_Kraken_Suckers_Color.png"), is_data=False)
    img_suck_rgh = save_image("T_Kraken_Suckers_Roughness", suck_rgh, os.path.join(TEX_DIR, "T_Kraken_Suckers_Roughness.png"), is_data=True)

    # 3. M_Kraken_Eye: blazing amber-orange (#FF9814) to deep crimson (#C91808) iris + razor-thin vertical black slit pupil
    dx = (u - 0.5) * 2.0
    dy = (v - 0.5) * 2.0
    rad = np.sqrt(dx * dx + dy * dy)
    iris_blend = np.clip(rad / 0.85, 0.0, 1.0)
    slit = np.sqrt((dx / 0.085) ** 2 + (dy / 0.68) ** 2)
    slit_mask = np.clip((slit - 0.85) * 4.0, 0.0, 1.0)

    # Outer crimson -> inner blazing amber-orange
    eye_r = np.clip((1.00 * (1.0 - iris_blend) + 0.78 * iris_blend) * slit_mask, 0.01, 1.0)
    eye_g = np.clip((0.62 * (1.0 - iris_blend) + 0.10 * iris_blend) * slit_mask, 0.005, 1.0)
    eye_b = np.clip((0.06 * (1.0 - iris_blend) + 0.03 * iris_blend) * slit_mask, 0.005, 1.0)

    eye_col = np.ones((size, size, 4), dtype=np.float32)
    eye_col[:, :, 0] = eye_r
    eye_col[:, :, 1] = eye_g
    eye_col[:, :, 2] = eye_b

    eye_rgh = np.ones((size, size, 4), dtype=np.float32) * 0.08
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
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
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
            nrm_node.inputs["Strength"].default_value = 0.55
            nt.links.new(tex_n.outputs["Color"], nrm_node.inputs["Color"])
            nt.links.new(nrm_node.outputs["Normal"], bsdf.inputs["Normal"])

        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.25

        if emissive_strength > 0.0:
            if "Emission Color" in bsdf.inputs:
                nt.links.new(tex_c.outputs["Color"], bsdf.inputs["Emission Color"])
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emissive_strength

        return mat

    mat_skin = make_mat("M_Kraken_Skin", *tex["skin"], emissive_strength=0.0)
    mat_suckers = make_mat("M_Kraken_Suckers", *tex["suckers"], emissive_strength=0.0)
    mat_eye = make_mat("M_Kraken_Eye", *tex["eye"], emissive_strength=5.0)
    return mat_skin, mat_suckers, mat_eye


def import_ship_reference(col_ref):
    if not os.path.exists(SHIP_GLB_PATH):
        print(f"WARNING: Ship reference GLB not found at {SHIP_GLB_PATH}")
        return
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=SHIP_GLB_PATH)
    after = set(bpy.data.objects)
    new_objs = list(after - before)
    for ob in new_objs:
        for c in list(ob.users_collection):
            c.objects.unlink(ob)
        col_ref.objects.link(ob)
    print(f"Imported REF_SS_Mayday ({len(new_objs)} objects)")


def catmull_rom_sample(ctrl_pts, n_samples: int):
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


def add_lofted_tube(
    bm: bmesh.types.BMesh,
    uv_layer,
    points,
    radii,
    n_sides: int = 12,
    mat_index: int = 0,
    aspect_xy=(1.0, 1.0),
    ridge_amp: float = 0.0,
    tip_sharp: bool = False,
):
    """Build a smooth watertight parallel-transport tube with seam-free cylindrical UVs."""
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
        rot = tangents[i - 1].rotation_difference(tangents[i])
        n_curr = (rot @ frames[-1][0]).normalized()
        b_curr = tangents[i].cross(n_curr).normalized()
        frames.append((n_curr, b_curr))

    rings = []
    for i, (p, r, (n, b)) in enumerate(zip(pts, radii, frames)):
        ring = []
        for s in range(n_sides):
            ang = 2.0 * math.pi * s / n_sides
            # Smooth organic cosine muscular ribbing (never a single-vert spike!)
            muscular = 1.0 + ridge_amp * math.cos(6.0 * ang)
            rx = r * aspect_xy[0] * muscular * math.cos(ang)
            ry = r * aspect_xy[1] * muscular * math.sin(ang)
            ring.append(bm.verts.new(p + n * rx + b * ry))
        rings.append(ring)

    # Side quads with continuous cylindrical UVs in [0.02, 0.98]
    for i in range(n_pts - 1):
        v0 = 0.02 + 0.96 * (i / float(n_pts - 1))
        v1 = 0.02 + 0.96 * ((i + 1) / float(n_pts - 1))
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(n_sides):
            sn = (s + 1) % n_sides
            u0 = 0.02 + 0.96 * (s / float(n_sides))
            u1 = 0.02 + 0.96 * ((s + 1) / float(n_sides))
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_index
            f.smooth = True
            uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv

    # Watertight caps (pointed conical whip tip when tip_sharp=True; non-zero UV triangle area)
    v_start = bm.verts.new(pts[0] - tangents[0] * (radii[0] * 0.45))
    for s in range(n_sides):
        sn = (s + 1) % n_sides
        u0 = 0.02 + 0.96 * (s / float(n_sides))
        u1 = 0.02 + 0.96 * ((s + 1) / float(n_sides))
        f = bm.faces.new((v_start, rings[0][sn], rings[0][s]))
        f.material_index = mat_index
        f.smooth = True
        for loop, uv in zip(f.loops, [(0.5, 0.06), (u1, 0.02), (u0, 0.02)]):
            loop[uv_layer].uv = uv

    tip_ext = radii[-1] * (3.2 if tip_sharp else 0.55)
    v_end = bm.verts.new(pts[-1] + tangents[-1] * tip_ext)
    for s in range(n_sides):
        sn = (s + 1) % n_sides
        u0 = 0.02 + 0.96 * (s / float(n_sides))
        u1 = 0.02 + 0.96 * ((s + 1) / float(n_sides))
        f = bm.faces.new((v_end, rings[-1][s], rings[-1][sn]))
        f.material_index = mat_index
        f.smooth = True
        for loop, uv in zip(f.loops, [(0.5, 0.94), (u0, 0.98), (u1, 0.98)]):
            loop[uv_layer].uv = uv

    return frames


def add_sucker_cup(bm: bmesh.types.BMesh, uv_layer, center: Vector, normal: Vector, radius: float, mat_index: int = 1):
    """Add a compact, clearly visible 8-sided sucker cup with radial UVs centered at (0.5, 0.5)."""
    n = normal.normalized()
    ref = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    u = n.cross(ref).normalized()
    v = n.cross(u).normalized()

    sides = 8
    base_ring = []
    rim_ring = []
    rim_uvs = []
    base_uvs = []
    for s in range(sides):
        ang = 2.0 * math.pi * s / sides
        dir_xy = u * math.cos(ang) + v * math.sin(ang)
        base_ring.append(bm.verts.new(center - n * (radius * 0.15) + dir_xy * (radius * 0.85)))
        rim_ring.append(bm.verts.new(center + n * (radius * 0.65) + dir_xy * radius))
        rim_uvs.append((0.5 + 0.44 * math.cos(ang), 0.5 + 0.44 * math.sin(ang)))
        base_uvs.append((0.5 + 0.46 * math.cos(ang), 0.5 + 0.46 * math.sin(ang)))

    v_bot = bm.verts.new(center - n * (radius * 0.25))
    v_dimple = bm.verts.new(center + n * (radius * 0.25))

    for s in range(sides):
        sn = (s + 1) % sides
        f1 = bm.faces.new((base_ring[s], base_ring[sn], rim_ring[sn], rim_ring[s]))
        f1.material_index = mat_index
        f1.smooth = True
        for loop, uv in zip(f1.loops, [base_uvs[s], base_uvs[sn], rim_uvs[sn], rim_uvs[s]]):
            loop[uv_layer].uv = uv

        f2 = bm.faces.new((v_bot, base_ring[sn], base_ring[s]))
        f2.material_index = mat_index
        f2.smooth = True
        for loop, uv in zip(f2.loops, [(0.92, 0.92), base_uvs[sn], base_uvs[s]]):
            loop[uv_layer].uv = uv

        f3 = bm.faces.new((v_dimple, rim_ring[s], rim_ring[sn]))
        f3.material_index = mat_index
        f3.smooth = True
        for loop, uv in zip(f3.loops, [(0.5, 0.5), rim_uvs[s], rim_uvs[sn]]):
            loop[uv_layer].uv = uv


def add_squid_fin(bm: bmesh.types.BMesh, uv_layer, root: Vector, side_dir: Vector, back_dir: Vector, span: float, mat_index: int = 0):
    """Build a wide, organic, spade-shaped muscular squid mantle fin (no thin flat triangles)."""
    s_dir = side_dir.normalized()
    b_dir = back_dir.normalized()
    up_dir = s_dir.cross(b_dir).normalized()

    # 8 smooth longitudinal stations from mantle attachment outward to swept tip
    pts = []
    radii = []
    for i in range(8):
        t = i / 7.0
        sweep = math.sin(t * math.pi * 0.78)
        p = root + s_dir * (t * span) + b_dir * (t * span * 0.45) + up_dir * (math.sin(t * math.pi) * 2.5)
        r = 1.6 + 3.2 * sweep * (1.0 - 0.55 * t)
        if i == 7:
            r = 0.45
        pts.append(p)
        radii.append(r)

    add_lofted_tube(
        bm,
        uv_layer,
        pts,
        radii,
        n_sides=10,
        mat_index=mat_index,
        aspect_xy=(1.8, 0.48),
        ridge_amp=0.05,
        tip_sharp=True,
    )


def ensure_outward_normals(ob: bpy.types.Object):
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def build_kraken_meshes(col_kraken, mat_skin, mat_suckers, mat_eye):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    # 1. Massive Submerged Lower Body + Muscular Head + Forward-Leaning Mantle (X=+44, Y=-26)
    body_ctrl = [
        (44.5, -28.0, -20.0),
        (44.0, -27.5, -6.0),
        (43.0, -27.0, 6.0),
        (41.5, -26.5, 15.0),   # Muscular collar/neck
        (38.5, -26.0, 24.0),   # Head (leaning slightly toward ship)
        (40.5, -25.5, 33.0),   # Mantle Lower
        (44.5, -24.5, 43.0),   # Mantle Mid (broad cephalopod bulb)
        (49.5, -23.5, 52.0),   # Mantle Top
        (54.0, -22.5, 59.0),   # Mantle Apex
    ]
    body_pts = catmull_rom_sample(body_ctrl, 20)
    # Smooth muscular profile: thick neck -> broad head -> bulbous mantle -> tapered apex
    body_radii = []
    for i in range(len(body_pts)):
        t = i / float(len(body_pts) - 1)
        if t < 0.35:
            r = 12.2 + 2.0 * math.sin(t / 0.35 * math.pi)
        elif t < 0.72:
            k = (t - 0.35) / 0.37
            r = 11.4 + 3.8 * math.sin(k * math.pi * 0.85)
        else:
            k = (t - 0.72) / 0.28
            r = 13.8 * (1.0 - 0.88 * (k ** 1.3))
        body_radii.append(max(1.2, r))

    add_lofted_tube(bm, uv_layer, body_pts, body_radii, n_sides=24, mat_index=0, aspect_xy=(1.0, 1.12), ridge_amp=0.06, tip_sharp=True)

    # Heavy V-Angled Angry Brow Ridges & Lower Cheek Ridges overhanging the eyes (squinting predatory look)
    brow_l = catmull_rom_sample([(30.0, -34.0, 27.2), (24.5, -33.2, 27.4), (21.2, -29.4, 25.8)], 8)
    add_lofted_tube(bm, uv_layer, brow_l, [2.6, 2.3, 1.9, 1.6, 1.4, 1.2, 0.9, 0.5], n_sides=10, mat_index=0, tip_sharp=True)

    brow_r = catmull_rom_sample([(30.0, -18.0, 27.2), (24.5, -18.8, 27.4), (21.2, -22.6, 25.8)], 8)
    add_lofted_tube(bm, uv_layer, brow_r, [2.6, 2.3, 1.9, 1.6, 1.4, 1.2, 0.9, 0.5], n_sides=10, mat_index=0, tip_sharp=True)

    cheek_l = catmull_rom_sample([(28.5, -33.2, 21.4), (23.8, -32.2, 21.8), (21.2, -29.2, 22.3)], 7)
    add_lofted_tube(bm, uv_layer, cheek_l, [2.0, 1.7, 1.5, 1.3, 1.1, 0.8, 0.45], n_sides=8, mat_index=0, tip_sharp=True)

    cheek_r = catmull_rom_sample([(28.5, -18.8, 21.4), (23.8, -19.8, 21.8), (21.2, -22.8, 22.3)], 7)
    add_lofted_tube(bm, uv_layer, cheek_r, [2.0, 1.7, 1.5, 1.3, 1.1, 0.8, 0.45], n_sides=8, mat_index=0, tip_sharp=True)

    # Chitinous Beak / Maw facing -X toward bow deck
    beak_pts = catmull_rom_sample([(28.0, -26.0, 18.0), (23.5, -26.0, 18.4), (20.2, -26.0, 18.8)], 8)
    add_lofted_tube(bm, uv_layer, beak_pts, [5.2, 4.6, 4.0, 3.3, 2.6, 1.9, 1.2, 0.4], n_sides=12, mat_index=1, tip_sharp=True)

    # Wide Sweeping Lateral Squid Fins merging cleanly into the upper mantle
    add_squid_fin(bm, uv_layer, root=Vector((45.5, -33.5, 43.0)), side_dir=Vector((0.2, -1.0, 0.15)), back_dir=Vector((0.6, 0.0, 0.8)), span=17.5, mat_index=0)
    add_squid_fin(bm, uv_layer, root=Vector((45.5, -15.5, 43.0)), side_dir=Vector((0.2, 1.0, 0.15)), back_dir=Vector((0.6, 0.0, 0.8)), span=17.5, mat_index=0)

    # 2. Six Round, Muscular, Sharply Tapering Tentacles gripping BOTH sides of S.S. MAYDAY
    # Port tentacles dive deep underwater (Z=-16..-18) under the hull, then erupt steeply up the Port hull!
    tentacle_defs = {
        "Tentacle_BowStbd": {
            "ctrl": [
                (37.5, -31.0, 4.0),
                (34.5, -38.5, 13.5),
                (29.0, -46.0, 23.5),
                (20.0, -48.5, 29.0),
                (12.0, -46.0, 26.0),
                (8.5, -43.5, 20.5),
            ],
            "r0": 5.2, "r1": 0.30,
        },
        "Tentacle_BowPort": {
            "ctrl": [
                (35.0, -34.0, -10.0),
                (16.0, -64.0, -16.5),
                (-14.0, -64.0, -16.5),
                (-31.5, -50.0, -2.0),
                (-30.5, -47.0, 17.5),
                (-20.5, -44.0, 20.5),
            ],
            "r0": 5.0, "r1": 0.28,
        },
        "Tentacle_MidStbd": {
            "ctrl": [
                (40.0, -20.0, 2.0),
                (37.0, -10.0, 9.0),
                (34.0, -2.0, 16.5),
                (30.0, 4.0, 20.5),
                (24.5, 6.0, 18.0),
                (21.5, 2.5, 14.5),
            ],
            "r0": 4.8, "r1": 0.28,
        },
        "Tentacle_MidPort": {
            "ctrl": [
                (38.0, -22.0, -12.0),
                (16.0, -12.0, -17.5),
                (-16.0, -8.0, -17.5),
                (-33.5, -2.0, -2.0),
                (-31.5, 2.0, 18.5),
                (-23.5, 4.0, 18.8),
            ],
            "r0": 4.8, "r1": 0.28,
        },
        "Tentacle_SternStbd": {
            "ctrl": [
                (41.5, -14.0, -4.0),
                (39.0, 10.0, -6.0),
                (35.5, 32.0, 8.0),
                (29.0, 44.0, 23.5),
                (18.5, 45.0, 22.0),
                (12.5, 42.0, 16.5),
            ],
            "r0": 5.0, "r1": 0.28,
        },
        "Tentacle_SternPort": {
            "ctrl": [
                (38.0, -12.0, -13.0),
                (22.0, 40.0, -17.0),
                (-14.0, 56.0, -17.0),
                (-32.0, 48.0, -1.0),
                (-30.5, 45.5, 18.0),
                (-19.5, 43.5, 19.5),
            ],
            "r0": 4.9, "r1": 0.28,
        },
    }

    tentacle_samples = {}
    for t_name, t_def in tentacle_defs.items():
        pts = catmull_rom_sample(t_def["ctrl"], 26)
        radii = [t_def["r0"] + (t_def["r1"] - t_def["r0"]) * ((i / float(len(pts) - 1)) ** 0.85) for i in range(len(pts))]
        frames = add_lofted_tube(bm, uv_layer, pts, radii, n_sides=12, mat_index=0, aspect_xy=(1.0, 1.0), ridge_amp=0.05, tip_sharp=True)
        tentacle_samples[t_name] = pts

        # Double-row visible pale suckers on above-water gripping segments (Z > -1.0)
        for idx in range(4, len(pts) - 3, 2):
            p = pts[idx]
            if p.z < -1.0:
                continue
            r = radii[idx]
            # Point toward ship centerline (X=0) and slightly downward/inward
            to_ship = Vector((-p.x * 0.85, 0.0, -0.25)).normalized()
            n_f, b_f = frames[idx]
            side_off = n_f if abs(n_f.dot(to_ship)) < 0.7 else b_f
            for sgn in (-1.0, 1.0):
                cup_dir = (to_ship + side_off * (0.28 * sgn)).normalized()
                add_sucker_cup(bm, uv_layer, p + cup_dir * (r * 0.94), cup_dir, radius=max(0.42, r * 0.34), mat_index=1)

    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces)

    mesh_body = bpy.data.meshes.new("Kraken_Body_Mesh")
    bm.to_mesh(mesh_body)
    bm.free()

    ob_body = bpy.data.objects.new("Kraken_Body", mesh_body)
    col_kraken.objects.link(ob_body)
    ob_body.data.materials.append(mat_skin)
    ob_body.data.materials.append(mat_suckers)
    ob_body.data.polygons.foreach_set("use_smooth", [True] * len(ob_body.data.polygons))
    ensure_outward_normals(ob_body)

    # 3. Squinting Glowing Abyssal Eyes tucked right under the V-angled brow ridges
    eye_specs = [
        ("Kraken_Eye_L", Vector((23.6, -31.2, 24.8))),
        ("Kraken_Eye_R", Vector((23.6, -20.8, 24.8))),
    ]
    eye_objs = []
    for e_name, e_pos in eye_specs:
        ebm = bmesh.new()
        e_uv = ebm.loops.layers.uv.verify()
        bmesh.ops.create_icosphere(ebm, subdivisions=2, radius=2.3)
        for v in ebm.verts:
            v.co.x *= 0.85
            v.co.z *= 0.78  # slightly narrowed vertically for predatory squint
            v.co += e_pos
        bmesh.ops.recalc_face_normals(ebm, faces=ebm.faces)
        for f in ebm.faces:
            f.smooth = True
            for loop in f.loops:
                co = loop.vert.co - e_pos
                loop[e_uv].uv = (
                    max(0.02, min(0.98, 0.5 + (co.y / 5.2))),
                    max(0.02, min(0.98, 0.5 + (co.z / 4.2))),
                )
        emesh = bpy.data.meshes.new(e_name + "_Mesh")
        ebm.to_mesh(emesh)
        ebm.free()
        eob = bpy.data.objects.new(e_name, emesh)
        col_kraken.objects.link(eob)
        eob.data.materials.append(mat_eye)
        ensure_outward_normals(eob)
        eye_objs.append((eob, e_pos))

    return ob_body, eye_objs, tentacle_samples


def build_armature_and_skin(col_kraken, ob_body, eye_objs, tentacle_samples):
    """Preserve exact 47-bone KrakenRig hierarchy (PivotRoot at 0,0,0 with 0 weights)."""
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

    b_pivot = add_bone("PivotRoot", (0, 0, 0), (0, 0, 6), parent=None, deform=False)
    b_body = add_bone("Body_Root", (44, -27, -6), (43, -27, 10), parent=b_pivot, deform=True)
    b_head = add_bone("Head", (43, -27, 10), (38.5, -26, 25), parent=b_body, deform=True)
    b_m1 = add_bone("Mantle_Lower", (38.5, -26, 25), (42, -25, 35), parent=b_head, deform=True)
    b_m2 = add_bone("Mantle_Mid", (42, -25, 35), (47, -24, 46), parent=b_m1, deform=True)
    b_m3 = add_bone("Mantle_Top", (47, -24, 46), (54, -22.5, 59), parent=b_m2, deform=True)

    add_bone("Jaw_Beak", (35, -26, 18.5), (26, -26, 19), parent=b_head, deform=True)
    add_bone("Eye_L", (31, -31.2, 24.8), (26.5, -31.2, 24.8), parent=b_head, deform=True)
    add_bone("Eye_R", (31, -20.8, 24.8), (26.5, -20.8, 24.8), parent=b_head, deform=True)
    add_bone("Fin_L", (45.5, -33.5, 43.0), (49.0, -51.0, 52.0), parent=b_m2, deform=True)
    add_bone("Fin_R", (45.5, -15.5, 43.0), (49.0, 2.0, 52.0), parent=b_m2, deform=True)

    tentacle_bone_chains = {}
    for t_name, pts in tentacle_samples.items():
        idxs = [0, 4, 8, 13, 17, 21, 25]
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

    for mesh_ob in [ob_body] + [eob for eob, _ in eye_objs]:
        mesh_ob.parent = arm_ob
        mod = mesh_ob.modifiers.new(name="Armature", type="ARMATURE")
        mod.object = arm_ob

    for (eob, _), bn in zip(eye_objs, ["Eye_L", "Eye_R"]):
        vg = eob.vertex_groups.new(name=bn)
        vg.add([v.index for v in eob.data.vertices], 1.0, "REPLACE")

    deform_segments = [
        ("Body_Root", Vector((44.5, -28, -20)), Vector((43, -27, 14)), 15.0),
        ("Head", Vector((43, -27, 14)), Vector((38.5, -26, 26)), 15.0),
        ("Mantle_Lower", Vector((38.5, -26, 26)), Vector((42, -25, 36)), 15.0),
        ("Mantle_Mid", Vector((42, -25, 36)), Vector((47, -24, 48)), 16.0),
        ("Mantle_Top", Vector((47, -24, 48)), Vector((54, -22.5, 59)), 13.0),
        ("Jaw_Beak", Vector((34.5, -26, 18.0)), Vector((25.8, -26, 18.8)), 7.0),
        ("Fin_L", Vector((45.5, -33.5, 43.0)), Vector((49.0, -51.0, 52.0)), 10.0),
        ("Fin_R", Vector((45.5, -15.5, 43.0)), Vector((49.0, 2.0, 52.0)), 10.0),
    ]
    for t_name, chain in tentacle_bone_chains.items():
        for bn, p0, p1 in chain:
            deform_segments.append((bn, p0, p1, 6.8))

    vg_map = {bn: ob_body.vertex_groups.new(name=bn) for bn, _, _, _ in deform_segments}

    def pt_seg_dist(p: Vector, a: Vector, b: Vector) -> float:
        ab = b - a
        ab_len2 = ab.length_squared
        if ab_len2 < 1e-8:
            return (p - a).length
        t = max(0.0, min(1.0, (p - a).dot(ab) / ab_len2))
        return (p - (a + ab * t)).length

    for v in ob_body.data.vertices:
        co = v.co
        scored = []
        for bn, a, b, rad in deform_segments:
            d = pt_seg_dist(co, a, b)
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

    bpy.context.scene.render.fps = 24
    arm_ob.animation_data_create()

    def reset_pose():
        for pb in arm_ob.pose.bones:
            pb.rotation_mode = "XYZ"
            pb.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
            pb.location = Vector((0.0, 0.0, 0.0))

    def author_action(act_name: str, frame_end: int, key_frames: list, pose_fn):
        act = bpy.data.actions.new(name=act_name)
        act.use_fake_user = True
        arm_ob.animation_data.action = act
        if hasattr(arm_ob.animation_data, "action_slot") and len(act.slots) == 0:
            slot = act.slots.new(id_type="OBJECT", name=arm_ob.name)
            arm_ob.animation_data.action_slot = slot
        bpy.context.scene.frame_start = 1
        bpy.context.scene.frame_end = frame_end
        for f in key_frames:
            bpy.context.scene.frame_set(f)
            reset_pose()
            pose_fn(f, frame_end, arm_ob.pose.bones)
            for pb in arm_ob.pose.bones:
                if pb.name != "PivotRoot":
                    pb.keyframe_insert(data_path="rotation_euler", frame=f)
        # Push muted NLA strip so both glTF (ACTIONS) and FBX export all 5 clips cleanly
        nla_track = arm_ob.animation_data.nla_tracks.new()
        nla_track.name = f"CLIP_{act_name}"
        nla_track.mute = True
        strip = nla_track.strips.new(act_name, 1, act)
        if hasattr(strip, "action_slot") and len(act.slots) > 0:
            strip.action_slot = act.slots[0]
        return act

    # 1. Kraken_Coil_Idle (2.5s seamless loop, frames 1..60)
    def pose_idle(f, f_end, pbs):
        phase = (f - 1) / float(f_end - 1) * 2.0 * math.pi
        for pb in pbs:
            if pb.name in ("Head", "Mantle_Lower", "Mantle_Mid"):
                pb.rotation_euler = Euler((math.sin(phase) * 0.04, 0.0, math.cos(phase) * 0.03), "XYZ")
            elif pb.name in ("Fin_L", "Fin_R"):
                sign = 1.0 if pb.name == "Fin_L" else -1.0
                pb.rotation_euler = Euler((0.0, sign * math.sin(phase) * 0.14, 0.0), "XYZ")
            elif pb.name.startswith("Tentacle_") and (pb.name.endswith("_3") or pb.name.endswith("_4") or pb.name.endswith("_5")):
                pb.rotation_euler = Euler((math.sin(phase + (hash(pb.name) % 5)) * 0.09, 0.0, math.cos(phase) * 0.07), "XYZ")

    act_idle = author_action("Kraken_Coil_Idle", 60, [1, 16, 31, 46, 60], pose_idle)

    # 2. Kraken_Slam_Telegraph (2.2s rear-up threat pose, frames 1..53)
    def pose_telegraph(f, f_end, pbs):
        k = (f - 1) / float(f_end - 1)
        lift = math.sin(min(1.0, k * 1.25) * math.pi * 0.5)
        pbs["Head"].rotation_euler = Euler((-0.14 * lift, 0.0, 0.0), "XYZ")
        pbs["Mantle_Lower"].rotation_euler = Euler((-0.12 * lift, 0.0, 0.0), "XYZ")
        pbs["Jaw_Beak"].rotation_euler = Euler((0.25 * lift, 0.0, 0.0), "XYZ")
        for prefix in ("Tentacle_BowStbd_", "Tentacle_SternStbd_"):
            for i in range(1, 7):
                pbs[f"{prefix}{i}"].rotation_euler = Euler((-0.18 * lift, 0.0, 0.08 * lift), "XYZ")

    author_action("Kraken_Slam_Telegraph", 53, [1, 18, 38, 53], pose_telegraph)

    # 3. Kraken_Slam_Impact (0.83s whip strike + heavy recovery, frames 1..20)
    def pose_impact(f, _f_end, pbs):
        if f == 1:
            strike, rec = -0.7, 0.0
        elif f <= 8:
            strike, rec = 1.0, 0.0
        elif f <= 12:
            strike, rec = 0.85, 0.15
        else:
            strike, rec = 0.15, 0.85
        pbs["Head"].rotation_euler = Euler((0.18 * strike, 0.0, 0.0), "XYZ")
        pbs["Mantle_Mid"].rotation_euler = Euler((0.12 * strike, 0.0, 0.0), "XYZ")
        for prefix in ("Tentacle_BowStbd_", "Tentacle_SternStbd_"):
            for i in range(1, 7):
                pbs[f"{prefix}{i}"].rotation_euler = Euler((0.24 * strike * (1.0 - rec * 0.5), 0.0, -0.06 * strike), "XYZ")

    author_action("Kraken_Slam_Impact", 20, [1, 7, 11, 16, 20], pose_impact)

    # 4. Kraken_Hit_Flinch (0.67s sudden hit recoil, frames 1..16)
    def pose_flinch(f, _f_end, pbs):
        amp = 1.0 if f in (4, 6) else (0.35 if f == 10 else 0.0)
        pbs["Head"].rotation_euler = Euler((-0.22 * amp, 0.12 * amp, 0.0), "XYZ")
        pbs["Mantle_Lower"].rotation_euler = Euler((-0.18 * amp, 0.0, 0.0), "XYZ")
        pbs["Fin_L"].rotation_euler = Euler((0.0, 0.35 * amp, 0.0), "XYZ")
        pbs["Fin_R"].rotation_euler = Euler((0.0, -0.35 * amp, 0.0), "XYZ")
        for pb in pbs:
            if pb.name.startswith("Tentacle_") and pb.name.endswith("_3"):
                pb.rotation_euler = Euler((-0.16 * amp, 0.0, 0.14 * amp), "XYZ")

    author_action("Kraken_Hit_Flinch", 16, [1, 4, 7, 11, 16], pose_flinch)

    # 5. Kraken_Death_Sink (2.25s limp collapse, frames 1..54)
    def pose_death(f, f_end, pbs):
        k = (f - 1) / float(f_end - 1)
        droop = k * k * (3.0 - 2.0 * k)
        pbs["Body_Root"].rotation_euler = Euler((0.22 * droop, 0.0, 0.18 * droop), "XYZ")
        pbs["Head"].rotation_euler = Euler((0.30 * droop, 0.0, 0.0), "XYZ")
        pbs["Mantle_Lower"].rotation_euler = Euler((0.20 * droop, 0.0, 0.0), "XYZ")
        for pb in pbs:
            if pb.name.startswith("Tentacle_"):
                pb.rotation_euler = Euler((0.18 * droop, 0.0, -0.10 * droop), "XYZ")

    author_action("Kraken_Death_Sink", 54, [1, 18, 36, 54], pose_death)

    arm_ob.animation_data.action = act_idle
    if hasattr(arm_ob.animation_data, "action_slot") and len(act_idle.slots) > 0:
        arm_ob.animation_data.action_slot = act_idle.slots[0]
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = 60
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
        export_animation_mode="ACTIONS",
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
        bake_anim_use_all_actions=True,
        bake_anim_use_nla_strips=True,
        path_mode="COPY",
        embed_textures=True,
    )
    print(f"Exported FBX: {FBX_PATH} ({os.path.getsize(FBX_PATH)} bytes)")


def render_qa_sheets(col_qa, kraken_meshes):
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
    bg.inputs["Color"].default_value = (0.20, 0.30, 0.40, 1.0)
    bg.inputs["Strength"].default_value = 0.85
    wout = wn.nodes.new("ShaderNodeOutputWorld")
    wn.links.new(bg.outputs["Background"], wout.inputs["Surface"])

    sun_data = bpy.data.lights.new("QAKeySun", type="SUN")
    sun_data.energy = 3.0
    sun_data.color = (1.0, 0.98, 0.94)
    sun = bpy.data.objects.new("QAKeySun", sun_data)
    sun.rotation_euler = (math.radians(48), math.radians(-22), math.radians(-42))
    col_qa.objects.link(sun)

    fill_data = bpy.data.lights.new("QAFillSun", type="SUN")
    fill_data.energy = 1.4
    fill_data.color = (0.65, 0.82, 0.98)
    fill = bpy.data.objects.new("QAFillSun", fill_data)
    fill.rotation_euler = (math.radians(62), 0, math.radians(140))
    col_qa.objects.link(fill)

    # Ocean plane at Z=0
    obm = bmesh.new()
    bmesh.ops.create_grid(obm, x_segments=4, y_segments=4, size=220)
    omesh = bpy.data.meshes.new("QA_OceanPlane")
    obm.to_mesh(omesh)
    obm.free()
    ocean_ob = bpy.data.objects.new("QA_OceanPlane", omesh)
    col_qa.objects.link(ocean_ob)
    omat = bpy.data.materials.new("M_QA_Ocean")
    bsdf = next(n for n in omat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.03, 0.13, 0.22, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.28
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
        ("deck_pov", 26, Vector((-12, -52, 22)), Vector((38, -26, 25))),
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

    # Face Orientation Diagnostic Render (Blue = outward front face, Red = inverted backface)
    mat_fo = bpy.data.materials.new("M_QA_FaceOrientation")
    nt = mat_fo.node_tree
    nt.nodes.clear()
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[6].default_value = (0.08, 0.34, 0.96, 1.0)  # Blue: Front/Outward
    mix.inputs[7].default_value = (0.96, 0.08, 0.08, 1.0)  # Red: Back/Inverted
    emis = nt.nodes.new("ShaderNodeEmission")
    emis.inputs["Strength"].default_value = 1.0
    out_node = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(geom.outputs["Backfacing"], mix.inputs[0])
    nt.links.new(mix.outputs[2], emis.inputs["Color"])
    nt.links.new(emis.outputs["Emission"], out_node.inputs["Surface"])

    for mob in kraken_meshes:
        mob.data.materials.clear()
        mob.data.materials.append(mat_fo)

    fo_views = [
        ("fo_deck_pov", 26, Vector((-12, -52, 22)), Vector((38, -26, 25))),
        ("fo_top_34", 36, Vector((130, -135, 118)), Vector((8, -5, 16))),
    ]
    fo_imgs = []
    for tag, lens, loc, target in fo_views:
        cam_data.lens = lens
        cam.location = loc
        cam.rotation_euler = (target - loc).to_track_quat("-Z", "Y").to_euler()
        p = os.path.join(QA_DIR, f"kraken_{tag}.png")
        scene.render.filepath = p
        bpy.ops.render.render(write_still=True)
        fo_imgs.append(p)

    fo_loaded = [bpy.data.images.load(p) for p in fo_imgs]
    fo_sheet = np.zeros((h, w * 2, 4), dtype=np.float32)
    for img_b, ox in zip(fo_loaded, [0, w]):
        px = np.array(img_b.pixels[:], dtype=np.float32).reshape((h, w, 4))
        fo_sheet[:, ox:ox + w, :] = px
    fo_out = bpy.data.images.new("kraken_face_orientation_qa", width=w * 2, height=h, alpha=False)
    fo_out.pixels.foreach_set(fo_sheet.ravel())
    fo_out.filepath_raw = FACE_ORIENT_PATH
    fo_out.file_format = "PNG"
    fo_out.save()
    print(f"Rendered Face Orientation Sheet: {FACE_ORIENT_PATH}")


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
    print("=== ABYSSAL KRAKEN STEP 5A REWORK REPORT ===")
    print(f"  Kraken_Body tris: {len(ob_body.data.polygons)}")
    for eob, _ in eye_objs:
        print(f"  {eob.name} tris: {len(eob.data.polygons)}")
    print(f"  TOTAL_TRIS: {total_tris}")
    print(f"  TOTAL_BONES: {len(arm_ob.data.bones)}")
    print("  MATERIALS: 3 (M_Kraken_Skin, M_Kraken_Suckers, M_Kraken_Eye)")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    export_kraken_only(col_kraken)
    render_qa_sheets(col_qa, [ob_body] + [eob for eob, _ in eye_objs])


if __name__ == "__main__":
    main()
