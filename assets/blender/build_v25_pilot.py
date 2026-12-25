"""Build, rig, texture, QA-check, render, and export High-Craft Stylized V2.5 Pilot:
  1. DriftwoodRod   -> assets/blender/export/DriftwoodRod.glb
  2. LanternSnapper -> assets/blender/export/LanternSnapper.glb

Usage:
  blender -b --factory-startup --python-exit-code 1 -P assets/blender/build_v25_pilot.py
"""

import math
import os
import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector


def rot180_z(v: Vector) -> Vector:
    return Vector((-v.x, -v.y, v.z))

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(SCRIPT_DIR, "textures")
EXPORT_DIR = os.path.join(SCRIPT_DIR, "export")
QA_DIR = os.path.join(SCRIPT_DIR, "qa_renders")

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


def height_to_normal(height: np.ndarray, strength: float = 2.5) -> np.ndarray:
    h, w = height.shape
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    dx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    nx = -dx * strength
    ny = -dy * strength
    nz = np.ones_like(height)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    out = np.ones((h, w, 4), dtype=np.float32)
    out[:, :, 0] = (nx / norm) * 0.5 + 0.5
    out[:, :, 1] = (ny / norm) * 0.5 + 0.5
    out[:, :, 2] = (nz / norm) * 0.5 + 0.5
    return out


def make_pbr_material(name: str, col_img, rough_img, norm_img=None, metal_img=None, emit_img=None, emit_strength: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_c = nt.nodes.new("ShaderNodeTexImage")
    tex_c.image = col_img
    nt.links.new(tex_c.outputs["Color"], bsdf.inputs["Base Color"])

    tex_r = nt.nodes.new("ShaderNodeTexImage")
    tex_r.image = rough_img
    nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    if metal_img is not None:
        tex_m = nt.nodes.new("ShaderNodeTexImage")
        tex_m.image = metal_img
        nt.links.new(tex_m.outputs["Color"], bsdf.inputs["Metallic"])

    if norm_img is not None:
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = norm_img
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 0.75
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if emit_img is not None and emit_strength > 0.0:
        tex_e = nt.nodes.new("ShaderNodeTexImage")
        tex_e.image = emit_img
        nt.links.new(tex_e.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_strength

    return mat


def add_tube(bm, points, radii, segs: int = 12, uv_layer=None, u_range=(0.0, 1.0), v_range=(0.0, 1.0), cap=True):
    rings = []
    n_pts = len(points)
    for idx, (pt, rad) in enumerate(zip(points, radii)):
        if idx == 0:
            tangent = (points[1] - points[0]).normalized()
        elif idx == n_pts - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[idx + 1] - points[idx - 1]).normalized()
        up = Vector((0, 0, 1)) if abs(tangent.z) < 0.9 else Vector((1, 0, 0))
        x_dir = tangent.cross(up).normalized()
        y_dir = tangent.cross(x_dir).normalized()
        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            r_x = rad[0] if isinstance(rad, tuple) else rad
            r_y = rad[1] if isinstance(rad, tuple) else rad
            ring.append(bm.verts.new(pt + x_dir * (math.cos(ang) * r_x) + y_dir * (math.sin(ang) * r_y)))
        rings.append(ring)

    for i in range(n_pts - 1):
        v0 = v_range[0] + (v_range[1] - v_range[0]) * (i / (n_pts - 1))
        v1 = v_range[0] + (v_range[1] - v_range[0]) * ((i + 1) / (n_pts - 1))
        for s in range(segs):
            ns = (s + 1) % segs
            f = bm.faces.new((rings[i][s], rings[i][ns], rings[i + 1][ns], rings[i + 1][s]))
            f.smooth = True
            if uv_layer is not None:
                u0 = u_range[0] + (u_range[1] - u_range[0]) * (s / segs)
                u1 = u_range[0] + (u_range[1] - u_range[0]) * ((s + 1) / segs)
                for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                    loop[uv_layer].uv = uv

    if cap:
        f_bot = bm.faces.new(list(reversed(rings[0])))
        f_top = bm.faces.new(rings[-1])
        if uv_layer is not None:
            uc = (u_range[0] + u_range[1]) * 0.5
            vc = (v_range[0] + v_range[1]) * 0.5
            for fc in (f_bot, f_top):
                for loop in fc.loops:
                    loop[uv_layer].uv = (uc, vc)


def add_torus(bm, center: Vector, normal: Vector, major_r: float, minor_r: float, maj_segs: int = 16, min_segs: int = 8, uv_layer=None, uv_box=(0.05, 0.45, 0.05, 0.45)):
    n = normal.normalized()
    up = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    t1 = n.cross(up).normalized()
    t2 = n.cross(t1).normalized()

    rings = []
    for i in range(maj_segs):
        theta = 2.0 * math.pi * i / maj_segs
        radial = t1 * math.cos(theta) + t2 * math.sin(theta)
        c_pt = center + radial * major_r
        ring = []
        for j in range(min_segs):
            phi = 2.0 * math.pi * j / min_segs
            pt = c_pt + radial * (math.cos(phi) * minor_r) + n * (math.sin(phi) * minor_r)
            ring.append(bm.verts.new(pt))
        rings.append(ring)

    u0, u1, v0, v1 = uv_box
    for i in range(maj_segs):
        ni = (i + 1) % maj_segs
        for j in range(min_segs):
            nj = (j + 1) % min_segs
            f = bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
            f.smooth = True
            if uv_layer is not None:
                ua = u0 + (u1 - u0) * (i / maj_segs)
                ub = u0 + (u1 - u0) * ((i + 1) / maj_segs)
                va = v0 + (v1 - v0) * (j / min_segs)
                vb = v0 + (v1 - v0) * ((j + 1) / min_segs)
                for loop, uv in zip(f.loops, [(ua, va), (ub, va), (ub, vb), (ua, vb)]):
                    loop[uv_layer].uv = uv


def add_uv_sphere(bm, center: Vector, radii: Vector, u_segs: int = 12, v_segs: int = 8, uv_layer=None, uv_pt=(0.5, 0.5)):
    v_top = bm.verts.new(center + Vector((0, 0, radii.z)))
    v_bot = bm.verts.new(center + Vector((0, 0, -radii.z)))
    rings = []
    for iv in range(1, v_segs):
        phi = math.pi * iv / v_segs
        sp, cp = math.sin(phi), math.cos(phi)
        ring = []
        for iu in range(u_segs):
            th = 2.0 * math.pi * iu / u_segs
            pt = center + Vector((math.cos(th) * sp * radii.x, math.sin(th) * sp * radii.y, cp * radii.z))
            ring.append(bm.verts.new(pt))
        rings.append(ring)

    def set_uv(f):
        if uv_layer is not None:
            for loop in f.loops:
                loop[uv_layer].uv = uv_pt

    for iu in range(u_segs):
        niu = (iu + 1) % u_segs
        f1 = bm.faces.new((v_top, rings[0][iu], rings[0][niu]))
        f1.smooth = True
        set_uv(f1)
        f2 = bm.faces.new((v_bot, rings[-1][niu], rings[-1][iu]))
        f2.smooth = True
        set_uv(f2)

    for iv in range(len(rings) - 1):
        for iu in range(u_segs):
            niu = (iu + 1) % u_segs
            f = bm.faces.new((rings[iv][iu], rings[iv + 1][iu], rings[iv + 1][niu], rings[iv][niu]))
            f.smooth = True
            set_uv(f)


def add_fin_blade(bm, spine_pts, chord_dirs, widths, thickness_half, uv_layer=None, uv_box=(0.1, 0.4, 0.1, 0.4)):
    """Build a closed manifold stylized fin blade with tapered edges."""
    n = len(spine_pts)
    rings = []
    for i in range(n):
        p = spine_pts[i]
        c = chord_dirs[i].normalized()
        w = widths[i]
        th = thickness_half[i]
        # Compute side normal perpendicular to fin plane
        if i < n - 1:
            span = (spine_pts[i + 1] - spine_pts[i]).normalized()
        else:
            span = (spine_pts[i] - spine_pts[i - 1]).normalized()
        side = span.cross(c).normalized()
        if side.length < 1e-5:
            side = Vector((1, 0, 0))
        # 4-point diamond cross section: leading, +side, trailing, -side
        v_lead = bm.verts.new(p)
        v_r = bm.verts.new(p + c * (w * 0.45) + side * th)
        v_trail = bm.verts.new(p + c * w)
        v_l = bm.verts.new(p + c * (w * 0.45) - side * th)
        rings.append([v_lead, v_r, v_trail, v_l])

    u0, u1, v0, v1 = uv_box
    for i in range(n - 1):
        for j in range(4):
            nj = (j + 1) % 4
            f = bm.faces.new((rings[i][j], rings[i][nj], rings[i + 1][nj], rings[i + 1][j]))
            f.smooth = True
            if uv_layer is not None:
                ua = u0 + (u1 - u0) * (i / (n - 1))
                ub = u0 + (u1 - u0) * ((i + 1) / (n - 1))
                va = v0 + (v1 - v0) * (j / 4.0)
                vb = v0 + (v1 - v0) * ((j + 1) / 4.0)
                for loop, uv in zip(f.loops, [(ua, va), (ua, vb), (ub, vb), (ub, va)]):
                    loop[uv_layer].uv = uv

    f_start = bm.faces.new(list(reversed(rings[0])))
    f_end = bm.faces.new(rings[-1])
    if uv_layer is not None:
        for fc in (f_start, f_end):
            for loop in fc.loops:
                loop[uv_layer].uv = ((u0 + u1) * 0.5, (v0 + v1) * 0.5)


def qa_check_mesh(obj, expected_bones: int, arm_obj):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    bm.edges.ensure_lookup_table()
    non_manifold = sum(1 for e in bm.edges if not e.is_manifold)
    tris = len(bm.calc_loop_triangles())
    bm.free()

    group_counts = {b.name: 0 for b in arm_obj.data.bones}
    zero_weights = 0
    over4_weights = 0
    for v in mesh.vertices:
        if len(v.groups) == 0:
            zero_weights += 1
        elif len(v.groups) > 4:
            over4_weights += 1
        for g in v.groups:
            gname = obj.vertex_groups[g.group].name
            if gname in group_counts:
                group_counts[gname] += 1

    empty_bones = [bn for bn, cnt in group_counts.items() if cnt == 0]
    dims = obj.dimensions
    bones = len(arm_obj.data.bones)
    print(f"[QA] {obj.name}: tris={tris}, non_manifold={non_manifold}, zero_w={zero_weights}, over4_w={over4_weights}, bones={bones}/{expected_bones}, empty_bones={empty_bones}, dims=({dims.x:.3f}, {dims.y:.3f}, {dims.z:.3f})")
    assert non_manifold == 0, f"{obj.name} has {non_manifold} non-manifold edges!"
    assert zero_weights == 0, f"{obj.name} has {zero_weights} unweighted vertices!"
    assert over4_weights == 0, f"{obj.name} has {over4_weights} vertices with >4 bone weights!"
    assert bones == expected_bones, f"{obj.name} bone count mismatch: {bones} != {expected_bones}"
    assert len(empty_bones) == 0, f"{obj.name} has bones with 0 weighted vertices: {empty_bones}"


def export_glb(arm_obj, mesh_obj, filepath: str):
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_skins=True,
        export_all_influences=False,
        export_def_bones=False,
    )
    sz = os.path.getsize(filepath)
    print(f"[EXPORT] {filepath} ({sz} bytes)")
    assert sz > 1000, f"Exported file too small: {filepath}"


# ==============================================================================
# 1. PILOT ROD: DriftwoodRod (High-Craft Stylized, Exact VantaRod 31-Bone Rig)
# ==============================================================================
def build_driftwood_rod():
    clear_scene()
    size = 1024
    yy, xx = np.mgrid[0:size, 0:size]
    u = xx / float(size)
    v = yy / float(size)

    col = np.ones((size, size, 4), dtype=np.float32)
    rough = np.ones((size, size, 4), dtype=np.float32)
    metal = np.zeros((size, size, 4), dtype=np.float32)
    metal[:, :, 3] = 1.0
    height = np.zeros((size, size), dtype=np.float32)

    # 4-Quadrant Atlas:
    # (u<0.5, v<0.5): Weathered Driftwood Bark + sunlit ridges
    # (u>=0.5, v<0.5): Braided Hemp Rope + cyan line accent
    # (u<0.5, v>=0.5): Tarnished Nautical Brass (ferrules, reel housing, guide rings)
    # (u>=0.5, v>=0.5): Gunmetal Steel / Ceramic Inserts / Cyan Braided Line
    m_wood = (u < 0.5) & (v < 0.5)
    m_rope = (u >= 0.5) & (v < 0.5)
    m_brass = (u < 0.5) & (v >= 0.5)
    m_steel = (u >= 0.5) & (v >= 0.5)
    m_line = (u >= 0.75) & (v >= 0.75)

    wood_grain = 0.5 + 0.35 * np.sin(u * 90.0 + np.sin(v * 26.0) * 1.8) + 0.15 * np.sin(v * 110.0)
    wood_crack = np.clip(np.sin(u * 45.0 + np.cos(v * 14.0) * 2.2), 0.0, 1.0) ** 6
    rope_weave = 0.5 + 0.45 * np.sin((u + v) * 140.0) * np.cos((u - v) * 70.0)
    brass_patina = 0.90 + 0.10 * np.sin(u * 40.0 + v * 30.0)

    col[:, :, 0] = (
        m_wood * np.clip(0.44 * (0.72 + 0.40 * wood_grain) - 0.15 * wood_crack, 0.0, 1.0)
        + m_rope * np.clip(0.68 * (0.72 + 0.38 * rope_weave), 0.0, 1.0)
        + m_brass * np.clip(0.84 * brass_patina, 0.0, 1.0)
        + (m_steel & ~m_line) * 0.24
        + m_line * 0.68
    )
    col[:, :, 1] = (
        m_wood * np.clip(0.31 * (0.72 + 0.40 * wood_grain) - 0.12 * wood_crack, 0.0, 1.0)
        + m_rope * np.clip(0.56 * (0.72 + 0.38 * rope_weave), 0.0, 1.0)
        + m_brass * np.clip(0.62 * brass_patina, 0.0, 1.0)
        + (m_steel & ~m_line) * 0.27
        + m_line * 0.92
    )
    col[:, :, 2] = (
        m_wood * np.clip(0.20 * (0.72 + 0.40 * wood_grain) - 0.08 * wood_crack, 0.0, 1.0)
        + m_rope * np.clip(0.37 * (0.72 + 0.38 * rope_weave), 0.0, 1.0)
        + m_brass * np.clip(0.24 * brass_patina, 0.0, 1.0)
        + (m_steel & ~m_line) * 0.32
        + m_line * 0.96
    )

    r_val = m_wood * 0.78 + m_rope * 0.92 + m_brass * 0.28 + (m_steel & ~m_line) * 0.32 + m_line * 0.45
    m_val = m_brass * 0.86 + (m_steel & ~m_line) * 0.82
    for i in range(3):
        rough[:, :, i] = r_val
        metal[:, :, i] = m_val

    height = m_wood * (wood_grain * 0.5 - wood_crack * 0.6) + m_rope * (rope_weave * 0.55)
    norm_arr = height_to_normal(height, 2.2)

    col_img = save_image("T_DriftwoodRod_Color", col, os.path.join(TEX_DIR, "T_DriftwoodRod_Color.png"), False)
    rough_img = save_image("T_DriftwoodRod_Roughness", rough, os.path.join(TEX_DIR, "T_DriftwoodRod_Roughness.png"), True)
    metal_img = save_image("T_DriftwoodRod_Metallic", metal, os.path.join(TEX_DIR, "T_DriftwoodRod_Metallic.png"), True)
    norm_img = save_image("T_DriftwoodRod_Normal", norm_arr, os.path.join(TEX_DIR, "T_DriftwoodRod_Normal.png"), True)
    mat = make_pbr_material("M_DriftwoodRod", col_img, rough_img, norm_img, metal_img)

    blank_steps = [0.780] + [0.293]*4 + [0.250]*4 + [0.300]*3 + [0.250]*3 + [0.233]*5
    blank_positions = []
    cur_y = 0.0
    for dy in blank_steps:
        cur_y += dy
        blank_positions.append(Vector((0.0, cur_y, 0.0)))

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Beveled Bronze Pommel Butt Cap (-1.42 .. -1.24)
    add_tube(bm,
        [Vector((0, -1.42, 0)), Vector((0, -1.38, 0)), Vector((0, -1.30, 0)), Vector((0, -1.24, 0))],
        [0.068, 0.105, 0.102, 0.088], segs=14, uv_layer=uv_layer, u_range=(0.05, 0.45), v_range=(0.55, 0.95))

    # 2. Inner Grip Core (-1.24 .. -0.18) + 14 3D Rope Coils
    add_tube(bm, [Vector((0, -1.24, 0)), Vector((0, -0.18, 0))], [0.072, 0.072], segs=12, uv_layer=uv_layer, u_range=(0.05, 0.45), v_range=(0.05, 0.45))
    for i in range(14):
        ry = -1.20 + i * 0.072
        add_torus(bm, Vector((0, ry, 0)), Vector((0, 1, 0.12)).normalized(), 0.074, 0.022, maj_segs=14, min_segs=6, uv_layer=uv_layer, uv_box=(0.55, 0.95, 0.05, 0.45))

    # 3. Brass Reel Seat Ferrule (-0.18 .. +0.26)
    add_tube(bm,
        [Vector((0, -0.18, 0)), Vector((0, -0.12, 0)), Vector((0, 0.16, 0)), Vector((0, 0.26, 0))],
        [0.095, 0.088, 0.088, 0.096], segs=14, uv_layer=uv_layer, u_range=(0.05, 0.45), v_range=(0.55, 0.95))

    # 4. Sculpted Driftwood Blank (0.26 .. 5.94) with organic burl knot & slight natural bend
    shaft_pts, shaft_rads = [], []
    shaft_pts.append(Vector((0, 0.26, 0))); shaft_rads.append(0.080)
    for idx, bp in enumerate(blank_positions):
        t = (idx + 1) / len(blank_positions)
        r = 0.080 * (1.0 - t) + 0.020 * t
        # Subtle burl swell near Blank2
        if idx in (1, 2):
            r += 0.014
        gnarl = Vector((math.sin(idx * 0.9) * 0.014 * (1.0 - t * 0.4), 0.0, math.cos(idx * 0.65) * 0.010 * (1.0 - t * 0.4)))
        shaft_pts.append(bp + gnarl)
        shaft_rads.append(r)
    add_tube(bm, shaft_pts, shaft_rads, segs=12, uv_layer=uv_layer, u_range=(0.05, 0.45), v_range=(0.05, 0.45))

    # 5. Detailed Maritime Spinning Reel (Stem, Housing, Rotor Cup, Spool with Cyan Line, Bail Arm, Crank + T-Knob)
    # Curved Brass Stem
    add_tube(bm,
        [Vector((0, -0.02, -0.08)), Vector((0, -0.05, -0.22)), Vector((0, -0.08, -0.36))],
        [0.028, 0.024, 0.032], segs=8, uv_layer=uv_layer, u_range=(0.05, 0.45), v_range=(0.55, 0.95))
    # Reel Housing Body along Y
    add_tube(bm,
        [Vector((0, -0.20, -0.43)), Vector((0, -0.10, -0.43)), Vector((0, 0.06, -0.43))],
        [0.045, 0.095, 0.082], segs=12, uv_layer=uv_layer, u_range=(0.55, 0.72), v_range=(0.55, 0.95))
    # Rotor Cup + Spool with Cyan Braided Line
    add_tube(bm,
        [Vector((0, 0.06, -0.43)), Vector((0, 0.14, -0.43)), Vector((0, 0.25, -0.43))],
        [0.145, 0.148, 0.132], segs=16, uv_layer=uv_layer, u_range=(0.05, 0.45), v_range=(0.55, 0.95))
    add_tube(bm,
        [Vector((0, 0.14, -0.43)), Vector((0, 0.23, -0.43))],
        [0.122, 0.122], segs=16, uv_layer=uv_layer, u_range=(0.78, 0.96), v_range=(0.78, 0.96))
    # Curved Wire Bail Arm
    add_torus(bm, Vector((0, 0.26, -0.43)), Vector((0, 1, 0)), 0.140, 0.010, maj_segs=14, min_segs=5, uv_layer=uv_layer, uv_box=(0.55, 0.72, 0.55, 0.72))
    # Crank Arm + Wooden T-Handle at (-0.15, 0, -0.43)
    add_tube(bm, [Vector((-0.07, 0.0, -0.43)), Vector((-0.15, 0.0, -0.43)), Vector((-0.17, -0.14, -0.43))],
        [0.022, 0.020, 0.018], segs=8, uv_layer=uv_layer, u_range=(0.55, 0.72), v_range=(0.55, 0.72))
    add_tube(bm, [Vector((-0.21, -0.14, -0.43)), Vector((-0.14, -0.14, -0.43))],
        [0.026, 0.022], segs=8, uv_layer=uv_layer, u_range=(0.05, 0.45), v_range=(0.05, 0.45))

    # 6. Double-Foot Stylized Line Guides (Guide1..5 + TipRing)
    guide_specs = [
        (4, Vector((0, 0, -0.370)), 0.058),
        (7, Vector((0, 0.250, -0.310)), 0.050),
        (11, Vector((0, 0, -0.251)), 0.043),
        (14, Vector((0, 0, -0.215)), 0.036),
        (17, Vector((0, 0, -0.184)), 0.030),
        (19, Vector((0, 0.173, -0.111)), 0.026),
    ]
    for b_idx, rel_off, ring_r in guide_specs:
        base_pt = blank_positions[b_idx]
        ring_pt = base_pt + rel_off
        # Twin V-legs from shaft to ring
        for foot_y in (-0.06, 0.06):
            add_tube(bm, [base_pt + Vector((0, foot_y, 0)), ring_pt + Vector((0, 0, ring_r))],
                [0.011, 0.008], segs=6, uv_layer=uv_layer, u_range=(0.55, 0.72), v_range=(0.55, 0.72))
        # Brass outer ring + dark inner ceramic ring
        add_torus(bm, ring_pt, Vector((0, 1, 0)), ring_r, 0.011, maj_segs=14, min_segs=6, uv_layer=uv_layer, uv_box=(0.05, 0.45, 0.55, 0.95))

    bmesh.ops.rotate(bm, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(math.pi, 3, "Z"), verts=bm.verts)
    mesh = bpy.data.meshes.new("Rod")
    bm.to_mesh(mesh)
    bm.free()

    rod_obj = bpy.data.objects.new("Rod", mesh)
    bpy.context.collection.objects.link(rod_obj)
    rod_obj.data.materials.append(mat)

    # Exact 31-bone VantaRod Armature (rotated 180° around Z so Roblox import matches VantaRod)
    arm_data = bpy.data.armatures.new("DriftwoodRod_Armature")
    arm_obj = bpy.data.objects.new("DriftwoodRod", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    def add_bone(name, pos, parent_bone=None):
        p = rot180_z(pos)
        eb = arm_data.edit_bones.new(name)
        eb.head = p
        eb.tail = p + Vector((0.0, 0.0, 0.10))
        eb.roll = 0.0
        eb.use_deform = True
        if parent_bone is not None:
            eb.parent = parent_bone
        return eb

    b_handle = add_bone("Handle", Vector((0, 0, 0)))
    add_bone("Grip", Vector((0, -0.670, 0)), b_handle)
    add_bone("Spool", Vector((0, 0, -0.430)), b_handle)
    add_bone("Crank", Vector((-0.150, 0, -0.430)), b_handle)
    add_bone("LineOut", Vector((0, 0.070, -0.230)), b_handle)

    b_blanks = []
    parent_b = b_handle
    for idx, bp in enumerate(blank_positions):
        b = add_bone(f"Blank{idx+1}", bp, parent_b)
        b_blanks.append(b)
        parent_b = b

    guide_heads = {
        "Guide1": rot180_z(blank_positions[4] + Vector((0, 0, -0.370))),
        "Guide2": rot180_z(blank_positions[7] + Vector((0, 0.250, -0.310))),
        "Guide3": rot180_z(blank_positions[11] + Vector((0, 0, -0.251))),
        "Guide4": rot180_z(blank_positions[14] + Vector((0, 0, -0.215))),
        "Guide5": rot180_z(blank_positions[17] + Vector((0, 0, -0.184))),
        "TipRing": rot180_z(blank_positions[19] + Vector((0, 0.173, -0.111))),
    }
    add_bone("Guide1", blank_positions[4] + Vector((0, 0, -0.370)), b_blanks[4])
    add_bone("Guide2", blank_positions[7] + Vector((0, 0.250, -0.310)), b_blanks[7])
    add_bone("Guide3", blank_positions[11] + Vector((0, 0, -0.251)), b_blanks[11])
    add_bone("Guide4", blank_positions[14] + Vector((0, 0, -0.215)), b_blanks[14])
    add_bone("Guide5", blank_positions[17] + Vector((0, 0, -0.184)), b_blanks[17])
    add_bone("TipRing", blank_positions[19] + Vector((0, 0.173, -0.111)), b_blanks[19])

    bpy.ops.object.mode_set(mode="OBJECT")

    rod_obj.parent = arm_obj
    mod = rod_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    rot_blanks = [rot180_z(bp) for bp in blank_positions]
    bone_names = [b.name for b in arm_data.bones]
    vgroups = {bn: rod_obj.vertex_groups.new(name=bn) for bn in bone_names}
    guide_counts = {gn: 0 for gn in guide_heads}

    for v in mesh.vertices:
        co = v.co
        if co.y > -0.28:
            if co.z < -0.24:
                vgroups["Crank" if co.x > 0.12 else "Spool"].add([v.index], 1.0, "REPLACE")
            elif co.y > 0.25:
                vgroups["Grip"].add([v.index], 1.0, "REPLACE")
            else:
                vgroups["Handle"].add([v.index], 1.0, "REPLACE")
        else:
            best_g, best_gd = None, 1e9
            for gn, gh in guide_heads.items():
                gd = (co - gh).length
                if gd < best_gd:
                    best_g, best_gd = gn, gd
            if best_g is not None and best_gd < 0.14:
                vgroups[best_g].add([v.index], 1.0, "REPLACE")
                guide_counts[best_g] += 1
            else:
                best_i = min(range(len(rot_blanks)), key=lambda i: abs(rot_blanks[i].y - co.y))
                vgroups[f"Blank{best_i+1}"].add([v.index], 1.0, "REPLACE")

    # Guarantee every guide/tipring and LineOut bone has >= 4 weighted vertices so glTF keeps all 31 joints
    for gn, gh in guide_heads.items():
        if guide_counts[gn] == 0:
            nearest = sorted(mesh.vertices, key=lambda v: (v.co - gh).length)[:4]
            for v in nearest:
                vgroups[gn].add([v.index], 1.0, "REPLACE")

    lineout_pos = rot180_z(Vector((0, 0.070, -0.230)))
    nearest_lo = sorted(mesh.vertices, key=lambda v: (v.co - lineout_pos).length)[:4]
    for v in nearest_lo:
        for g in list(v.groups):
            vgroups[rod_obj.vertex_groups[g.group].name].add([v.index], 0.75, "REPLACE")
        vgroups["LineOut"].add([v.index], 0.25, "REPLACE")

    qa_check_mesh(rod_obj, 31, arm_obj)
    export_glb(arm_obj, rod_obj, os.path.join(EXPORT_DIR, "DriftwoodRod.glb"))


# ==============================================================================
# 2. PILOT FISH: LanternSnapper (High-Craft Stylized, Exact Bass 7-Bone Rig)
# ==============================================================================
def build_lantern_snapper():
    clear_scene()
    size = 1024
    yy, xx = np.mgrid[0:size, 0:size]
    u = xx / float(size)
    v = yy / float(size)

    col = np.ones((size, size, 4), dtype=np.float32)
    rough = np.ones((size, size, 4), dtype=np.float32)
    emit = np.zeros((size, size, 4), dtype=np.float32)
    emit[:, :, 3] = 1.0

    # Dedicated UV zones:
    # v in [0.0, 0.65], u in [0.0, 1.0]: Main fish body (u=0 tail -> u=1 nose; v=0 belly -> v=0.65 dorsal)
    # v in [0.65, 0.85]: Fin membranes (teal-blue with glowing cyan-gold tips!)
    # v in [0.85, 1.0], u < 0.5: Bioluminescent lantern pods (bright cyan-gold glow!)
    # v in [0.85, 1.0], u >= 0.5: 3D Eyes (gold iris + dark glossy pupil)
    m_body = v < 0.65
    m_fins = (v >= 0.65) & (v < 0.85)
    m_pods = (v >= 0.85) & (u < 0.5)
    m_eyes = (v >= 0.85) & (u >= 0.5)

    bv = np.clip(v / 0.65, 0.0, 1.0)  # 0 belly -> 1 dorsal
    # Crisp overlapping diamond fish scales
    s1 = np.sin((u * 38.0 + bv * 12.0) * math.pi)
    s2 = np.sin((u * 38.0 - bv * 12.0) * math.pi)
    scales = np.clip(0.5 + 0.5 * s1 * s2, 0.0, 1.0)

    # Color palette: Midnight indigo back -> Vibrant teal flank -> Warm silver-gold belly
    dorsal_r, dorsal_g, dorsal_b = 0.05, 0.14, 0.36
    mid_r, mid_g, mid_b = 0.08, 0.44, 0.66
    belly_r, belly_g, belly_b = 0.72, 0.82, 0.88

    t_mid = np.clip(bv * 2.0, 0.0, 1.0)
    t_top = np.clip((bv - 0.5) * 2.0, 0.0, 1.0)
    br = belly_r * (1 - t_mid) + mid_r * t_mid * (1 - t_top) + dorsal_r * t_top
    bg = belly_g * (1 - t_mid) + mid_g * t_mid * (1 - t_top) + dorsal_g * t_top
    bb = belly_b * (1 - t_mid) + mid_b * t_mid * (1 - t_top) + dorsal_b * t_top

    # Operculum (gill plate) dark crease at u ~ 0.74
    gill_crease = np.exp(-((u - 0.74) ** 2) * 2400.0) * (bv > 0.15) * (bv < 0.80)
    # Fin tip glow along v ~ 0.82..0.85
    fin_t = np.clip((v - 0.65) / 0.20, 0.0, 1.0)
    fin_rays = 0.5 + 0.5 * np.sin(u * 80.0 * math.pi)
    fin_glow = np.clip((fin_t - 0.55) / 0.45, 0.0, 1.0) ** 1.6

    # Eye radial inside m_eyes (center u=0.75, v=0.925)
    eye_d = np.sqrt(((u - 0.75) * 4.0) ** 2 + ((v - 0.925) * 13.0) ** 2)
    is_pupil = (eye_d < 0.42).astype(np.float32)

    col[:, :, 0] = (
        m_body * np.clip(br * (0.88 + 0.22 * scales) - 0.06 * gill_crease, 0.0, 1.0)
        + m_fins * np.clip(0.06 + 0.10 * fin_rays + 0.25 * fin_glow, 0.0, 1.0)
        + m_pods * 0.20
        + m_eyes * (0.98 * (1 - is_pupil) + 0.04 * is_pupil)
    )
    col[:, :, 1] = (
        m_body * np.clip(bg * (0.88 + 0.22 * scales) - 0.12 * gill_crease, 0.0, 1.0)
        + m_fins * np.clip(0.32 + 0.12 * fin_rays + 0.65 * fin_glow, 0.0, 1.0)
        + m_pods * 0.94
        + m_eyes * (0.78 * (1 - is_pupil) + 0.05 * is_pupil)
    )
    col[:, :, 2] = (
        m_body * np.clip(bb * (0.88 + 0.22 * scales) - 0.14 * gill_crease, 0.0, 1.0)
        + m_fins * np.clip(0.55 + 0.10 * fin_rays + 0.45 * fin_glow, 0.0, 1.0)
        + m_pods * 1.00
        + m_eyes * (0.18 * (1 - is_pupil) + 0.08 * is_pupil)
    )

    emit[:, :, 0] = m_fins * (0.12 * fin_glow) + m_pods * 0.18
    emit[:, :, 1] = m_fins * (0.82 * fin_glow) + m_pods * 0.92
    emit[:, :, 2] = m_fins * (0.95 * fin_glow) + m_pods * 1.00

    r_val = m_body * 0.26 + m_fins * 0.34 + m_pods * 0.12 + m_eyes * 0.08
    for i in range(3):
        rough[:, :, i] = r_val

    height = m_body * (scales * 0.35 - gill_crease * 0.8) + m_fins * (fin_rays * 0.4)
    norm_arr = height_to_normal(height, 2.0)

    col_img = save_image("T_LanternSnapper_Color", col, os.path.join(TEX_DIR, "T_LanternSnapper_Color.png"), False)
    rough_img = save_image("T_LanternSnapper_Roughness", rough, os.path.join(TEX_DIR, "T_LanternSnapper_Roughness.png"), True)
    norm_img = save_image("T_LanternSnapper_Normal", norm_arr, os.path.join(TEX_DIR, "T_LanternSnapper_Normal.png"), True)
    emit_img = save_image("T_LanternSnapper_Emit", emit, os.path.join(TEX_DIR, "T_LanternSnapper_Emit.png"), False)
    mat = make_pbr_material("M_LanternSnapper", col_img, rough_img, norm_img, None, emit_img, emit_strength=2.5)

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Anatomical Snapper Body (Nose +0.96 -> Peduncle -0.66)
    stations = [
        (0.96, 0.025, 0.035, -0.02),
        (0.88, 0.085, 0.120, 0.00),
        (0.75, 0.145, 0.195, 0.02),
        (0.56, 0.195, 0.265, 0.03),
        (0.35, 0.220, 0.305, 0.03),
        (0.12, 0.215, 0.300, 0.02),
        (-0.12, 0.185, 0.265, 0.01),
        (-0.34, 0.130, 0.195, 0.00),
        (-0.52, 0.075, 0.115, 0.00),
        (-0.66, 0.045, 0.082, 0.00),
    ]
    ring_segs = 20
    rings = []
    for y_pos, rx, rz, cz in stations:
        ring = []
        for j in range(ring_segs):
            ang = 2.0 * math.pi * j / ring_segs
            sa, ca = math.sin(ang), math.cos(ang)
            x = sa * rx
            z = cz + ca * rz
            # Subtle mouth cleft indentation at nose tip
            vy = y_pos
            if y_pos > 0.86 and abs(ca) < 0.25 and abs(sa) < 0.5:
                vy -= 0.025
            # Slight operculum cheek flare at y ~ 0.56
            if 0.50 <= y_pos <= 0.62:
                x *= 1.06
            ring.append(bm.verts.new(Vector((x, vy, z))))
        rings.append(ring)

    n_st = len(stations)
    for i in range(n_st - 1):
        u0 = 1.0 - (i / float(n_st - 1)) * 0.85
        u1 = 1.0 - ((i + 1) / float(n_st - 1)) * 0.85
        for j in range(ring_segs):
            nj = (j + 1) % ring_segs
            f = bm.faces.new((rings[i][j], rings[i][nj], rings[i + 1][nj], rings[i + 1][j]))
            f.smooth = True
            v0 = 0.04 + 0.58 * (0.5 + 0.5 * math.cos(2.0 * math.pi * j / ring_segs))
            v1 = 0.04 + 0.58 * (0.5 + 0.5 * math.cos(2.0 * math.pi * nj / ring_segs))
            for loop, uv in zip(f.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                loop[uv_layer].uv = uv

    f_nose = bm.faces.new(list(reversed(rings[0])))
    f_tail_cap = bm.faces.new(rings[-1])
    for loop in f_nose.loops:
        loop[uv_layer].uv = (0.96, 0.32)
    for loop in f_tail_cap.loops:
        loop[uv_layer].uv = (0.15, 0.32)

    # 2. Spiny + Soft Dorsal Fin (+Z)
    dorsal_spine = [
        Vector((0, 0.42, 0.25)),
        Vector((0, 0.25, 0.28)),
        Vector((0, 0.08, 0.27)),
        Vector((0, -0.08, 0.24)),
        Vector((0, -0.24, 0.19)),
        Vector((0, -0.38, 0.14)),
    ]
    dorsal_dirs = [Vector((0, -0.35, 1.0)), Vector((0, -0.38, 1.0)), Vector((0, -0.42, 1.0)), Vector((0, -0.48, 1.0)), Vector((0, -0.55, 1.0)), Vector((0, -0.60, 1.0))]
    dorsal_widths = [0.14, 0.23, 0.21, 0.18, 0.16, 0.09]
    add_fin_blade(bm, dorsal_spine, dorsal_dirs, dorsal_widths, [0.016, 0.016, 0.015, 0.014, 0.012, 0.008], uv_layer, (0.05, 0.95, 0.66, 0.84))

    # 3. Deeply Forked Caudal Tail Fin (-0.64 .. -1.00)
    tail_spine = [
        Vector((0, -0.64, -0.07)),
        Vector((0, -0.64, -0.03)),
        Vector((0, -0.64, 0.00)),
        Vector((0, -0.64, 0.03)),
        Vector((0, -0.64, 0.07)),
    ]
    tail_dirs = [Vector((0, -0.78, -0.62)), Vector((0, -0.92, -0.38)), Vector((0, -1.0, 0.0)), Vector((0, -0.92, 0.38)), Vector((0, -0.78, 0.62))]
    tail_widths = [0.42, 0.32, 0.20, 0.32, 0.42]
    add_fin_blade(bm, tail_spine, tail_dirs, tail_widths, [0.012, 0.014, 0.016, 0.014, 0.012], uv_layer, (0.05, 0.95, 0.66, 0.84))

    # 4. Swept Pectoral Fins (+/- X)
    for side in (-1.0, 1.0):
        pec_spine = [Vector((side * 0.18, 0.44, -0.08)), Vector((side * 0.18, 0.40, -0.04)), Vector((side * 0.18, 0.36, -0.01))]
        pec_dirs = [Vector((side * 0.55, -0.80, -0.22)), Vector((side * 0.62, -0.76, -0.14)), Vector((side * 0.52, -0.84, -0.08))]
        add_fin_blade(bm, pec_spine, pec_dirs, [0.22, 0.28, 0.18], [0.008, 0.010, 0.008], uv_layer, (0.05, 0.95, 0.66, 0.84))

    # 5. Anal Fin (-Z) & Pelvic Fins
    add_fin_blade(bm, [Vector((0, -0.24, -0.19)), Vector((0, -0.38, -0.14))], [Vector((0, -0.45, -1.0)), Vector((0, -0.55, -1.0))], [0.16, 0.10], [0.010, 0.008], uv_layer, (0.05, 0.95, 0.66, 0.84))

    # 6. Protruding 3D Eyes & Glowing Lateral Lantern Pods
    for side in (-1.0, 1.0):
        add_uv_sphere(bm, Vector((side * 0.155, 0.66, 0.075)), Vector((0.038, 0.054, 0.054)), 12, 8, uv_layer, (0.75, 0.925))
        for su_y, su_x in [(0.36, 0.215), (0.18, 0.220), (0.00, 0.200), (-0.18, 0.165), (-0.34, 0.125)]:
            add_uv_sphere(bm, Vector((side * su_x, su_y, 0.01)), Vector((0.018, 0.026, 0.026)), 8, 6, uv_layer, (0.25, 0.925))

    bmesh.ops.rotate(bm, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(math.pi, 3, "Z"), verts=bm.verts)
    mesh = bpy.data.meshes.new("Body")
    bm.to_mesh(mesh)
    bm.free()

    body_obj = bpy.data.objects.new("Body", mesh)
    bpy.context.collection.objects.link(body_obj)
    body_obj.data.materials.append(mat)

    # Exact 7-bone Bass Spine Armature (rotated 180° around Z so Roblox import matches Bass)
    arm_data = bpy.data.armatures.new("LanternSnapper_Armature")
    arm_obj = bpy.data.objects.new("LanternSnapper", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    spine_defs = [
        ("Root", rot180_z(Vector((0, 0.72, 0)))),
        ("S1", rot180_z(Vector((0, 0.44, 0)))),
        ("S2", rot180_z(Vector((0, 0.18, 0)))),
        ("S3", rot180_z(Vector((0, -0.08, 0)))),
        ("S4", rot180_z(Vector((0, -0.34, 0)))),
        ("S5", rot180_z(Vector((0, -0.60, 0)))),
        ("S6", rot180_z(Vector((0, -0.86, 0)))),
    ]
    parent_b = None
    for bname, bpos in spine_defs:
        eb = arm_data.edit_bones.new(bname)
        eb.head = bpos
        eb.tail = bpos + Vector((0.0, 0.0, 0.10))
        eb.roll = 0.0
        eb.use_deform = True
        if parent_b is not None:
            eb.parent = parent_b
        parent_b = eb

    bpy.ops.object.mode_set(mode="OBJECT")

    body_obj.parent = arm_obj
    mod = body_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    vgroups = {bn: body_obj.vertex_groups.new(name=bn) for bn, _ in spine_defs}
    for v in mesh.vertices:
        y = v.co.y
        dists = sorted([(abs(y - bp.y), bn) for bn, bp in spine_defs], key=lambda t: t[0])[:2]
        w_raw = [1.0 / (d + 0.05) for d, _ in dists]
        w_sum = sum(w_raw)
        for w, (_, bn) in zip(w_raw, dists):
            vgroups[bn].add([v.index], w / w_sum, "REPLACE")

    qa_check_mesh(body_obj, 7, arm_obj)
    export_glb(arm_obj, body_obj, os.path.join(EXPORT_DIR, "LanternSnapper.glb"))


# ==============================================================================
# 3. Dedicated 3-Point Lit Close-Up QA Renders
# ==============================================================================
def setup_studio_lights():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720

    world = bpy.data.worlds.new("QA_World")
    scene.world = world
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.06, 0.10, 0.18, 1.0)
        bg.inputs["Strength"].default_value = 0.9

    for name, energy, rot in [
        ("KeySun", 3.8, (math.radians(45), math.radians(15), math.radians(30))),
        ("RimSun", 2.4, (math.radians(-35), math.radians(160), math.radians(-20))),
    ]:
        ld = bpy.data.lights.new(name, type="SUN")
        ld.energy = energy
        lo = bpy.data.objects.new(name, ld)
        lo.rotation_euler = rot
        bpy.context.collection.objects.link(lo)


def render_closeup(glb_path: str, cam_pos: Vector, look_at: Vector, out_png: str):
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=glb_path)
    setup_studio_lights()

    cam_data = bpy.data.cameras.new("QACam")
    cam_data.lens = 45
    cam_obj = bpy.data.objects.new("QACam", cam_data)
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = (look_at - cam_pos).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj
    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[QA RENDER] {out_png}")


if __name__ == "__main__":
    build_driftwood_rod()
    build_lantern_snapper()
    render_closeup(
        os.path.join(EXPORT_DIR, "DriftwoodRod.glb"),
        Vector((-3.6, 1.8, 1.6)),
        Vector((0.0, -2.2, -0.1)),
        os.path.join(QA_DIR, "pilot_driftwood_rod_qa.png"),
    )
    render_closeup(
        os.path.join(EXPORT_DIR, "LanternSnapper.glb"),
        Vector((-2.1, 1.0, 0.5)),
        Vector((0.0, -0.05, 0.0)),
        os.path.join(QA_DIR, "pilot_lantern_snapper_qa.png"),
    )
    print("[SUCCESS] V2.5 Pilot v2 complete.")
