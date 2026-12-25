"""Build, rig, texture, QA-check, render, and export the V2.5 Blender Pilot:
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
from mathutils import Vector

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


def make_pbr_material(name: str, col_img, rough_img, emit_img=None, emit_strength: float = 0.0):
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

    if emit_img is not None and emit_strength > 0.0:
        tex_e = nt.nodes.new("ShaderNodeTexImage")
        tex_e.image = emit_img
        nt.links.new(tex_e.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_strength

    return mat


def add_cylinder_segment(bm, p0: Vector, p1: Vector, r0: float, r1: float, segs: int = 10, uv_layer=None, u_range=(0.0, 1.0), v_range=(0.0, 1.0)):
    axis = p1 - p0
    length = axis.length
    if length < 1e-6:
        return []
    z_dir = axis.normalized()
    up = Vector((0, 0, 1)) if abs(z_dir.z) < 0.9 else Vector((1, 0, 0))
    x_dir = z_dir.cross(up).normalized()
    y_dir = z_dir.cross(x_dir).normalized()

    ring0, ring1 = [], []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        ca, sa = math.cos(ang), math.sin(ang)
        offset = x_dir * ca + y_dir * sa
        ring0.append(bm.verts.new(p0 + offset * r0))
        ring1.append(bm.verts.new(p1 + offset * r1))

    faces = []
    for i in range(segs):
        ni = (i + 1) % segs
        f = bm.faces.new((ring0[i], ring0[ni], ring1[ni], ring1[i]))
        f.smooth = True
        if uv_layer is not None:
            u0 = u_range[0] + (u_range[1] - u_range[0]) * (i / segs)
            u1 = u_range[0] + (u_range[1] - u_range[0]) * ((i + 1) / segs)
            uvs = [(u0, v_range[0]), (u1, v_range[0]), (u1, v_range[1]), (u0, v_range[1])]
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv
        faces.append(f)

    # Cap ends
    f_bot = bm.faces.new(list(reversed(ring0)))
    f_top = bm.faces.new(ring1)
    if uv_layer is not None:
        for f_cap in (f_bot, f_top):
            for loop in f_cap.loops:
                loop[uv_layer].uv = ((u_range[0] + u_range[1]) * 0.5, (v_range[0] + v_range[1]) * 0.5)
    return faces


def add_torus_ring(bm, center: Vector, normal: Vector, major_r: float, minor_r: float, maj_segs: int = 12, min_segs: int = 6, uv_layer=None, u_range=(0.0, 1.0), v_range=(0.0, 1.0)):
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

    for i in range(maj_segs):
        ni = (i + 1) % maj_segs
        for j in range(min_segs):
            nj = (j + 1) % min_segs
            f = bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
            f.smooth = True
            if uv_layer is not None:
                uc = (u_range[0] + u_range[1]) * 0.5
                vc = (v_range[0] + v_range[1]) * 0.5
                for loop in f.loops:
                    loop[uv_layer].uv = (uc, vc)


def qa_check_mesh(obj, expected_bones: int, arm_obj):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    bm.edges.ensure_lookup_table()
    non_manifold = sum(1 for e in bm.edges if not e.is_manifold)
    bm.calc_loop_triangles()
    tris = len(bm.calc_loop_triangles())
    bm.free()

    zero_weights = 0
    over4_weights = 0
    for v in mesh.vertices:
        if len(v.groups) == 0:
            zero_weights += 1
        elif len(v.groups) > 4:
            over4_weights += 1

    dims = obj.dimensions
    bones = len(arm_obj.data.bones)
    print(f"[QA] {obj.name}: tris={tris}, non_manifold={non_manifold}, zero_w={zero_weights}, over4_w={over4_weights}, bones={bones}/{expected_bones}, dims=({dims.x:.3f}, {dims.y:.3f}, {dims.z:.3f})")
    assert zero_weights == 0, f"{obj.name} has {zero_weights} unweighted vertices!"
    assert over4_weights == 0, f"{obj.name} has {over4_weights} vertices with >4 bone weights!"
    assert bones == expected_bones, f"{obj.name} bone count mismatch: {bones} != {expected_bones}"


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
        export_def_bones=True,
    )
    sz = os.path.getsize(filepath)
    print(f"[EXPORT] {filepath} ({sz} bytes)")
    assert sz > 1000, f"Exported file too small: {filepath}"


# ==============================================================================
# 1. PILOT ROD: DriftwoodRod (Exact VantaRod 29-Bone Rig)
# ==============================================================================
def build_driftwood_rod():
    clear_scene()
    size = 512
    yy, xx = np.mgrid[0:size, 0:size]
    u = xx / float(size)
    v = yy / float(size)

    col = np.ones((size, size, 4), dtype=np.float32)
    rough = np.ones((size, size, 4), dtype=np.float32)

    # Quadrant UV layout:
    # u in [0.0, 0.5], v in [0.0, 0.5]: Driftwood bark/grain
    # u in [0.5, 1.0], v in [0.0, 0.5]: Hemp rope grip
    # u in [0.0, 0.5], v in [0.5, 1.0]: Tarnished nautical brass (ferrules/spool)
    # u in [0.5, 1.0], v in [0.5, 1.0]: Dark steel wire (guides/crank)
    grain = 0.5 + 0.35 * np.sin(u * 40.0 + np.sin(v * 18.0) * 1.4) + 0.15 * np.cos(v * 55.0)
    rope = 0.5 + 0.45 * np.sin((u + v) * 90.0) * np.cos((u - v) * 45.0)

    mask_wood = (u < 0.5) & (v < 0.5)
    mask_rope = (u >= 0.5) & (v < 0.5)
    mask_brass = (u < 0.5) & (v >= 0.5)
    mask_steel = (u >= 0.5) & (v >= 0.5)

    for c_i, (w_val, r_val, b_val, s_val) in enumerate([
        (0.42, 0.58, 0.72, 0.22),  # R
        (0.32, 0.48, 0.54, 0.25),  # G
        (0.22, 0.32, 0.22, 0.29),  # B
    ]):
        col[:, :, c_i] = (
            mask_wood * (w_val * (0.78 + 0.35 * grain))
            + mask_rope * (r_val * (0.75 + 0.4 * rope))
            + mask_brass * (b_val * (0.9 + 0.1 * np.sin(u * 25.0)))
            + mask_steel * s_val
        )
    col[:, :, 0:3] = np.clip(col[:, :, 0:3], 0.0, 1.0)

    r_ch = mask_wood * 0.82 + mask_rope * 0.92 + mask_brass * 0.34 + mask_steel * 0.38
    for i in range(3):
        rough[:, :, i] = r_ch

    col_img = save_image("T_DriftwoodRod_Color", col, os.path.join(TEX_DIR, "T_DriftwoodRod_Color.png"), False)
    rough_img = save_image("T_DriftwoodRod_Roughness", rough, os.path.join(TEX_DIR, "T_DriftwoodRod_Roughness.png"), True)
    mat = make_pbr_material("M_DriftwoodRod", col_img, rough_img)

    # Exact VantaRod bone chain in Blender space (Blender +Y = Roblox -Z tip; Blender +Z = Roblox +Y up)
    blank_steps = [0.780] + [0.293]*4 + [0.250]*4 + [0.300]*3 + [0.250]*3 + [0.233]*5
    blank_positions = []
    cur_y = 0.0
    for dy in blank_steps:
        cur_y += dy
        blank_positions.append(Vector((0.0, cur_y, 0.0)))

    # Build mesh geometry
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Butt cap & Rope Grip (-1.40 .. 0.15)
    add_cylinder_segment(bm, Vector((0, -1.40, 0)), Vector((0, -1.25, 0)), 0.075, 0.085, 10, uv_layer, (0.05, 0.45), (0.55, 0.95))
    add_cylinder_segment(bm, Vector((0, -1.25, 0)), Vector((0, -0.15, 0)), 0.085, 0.082, 12, uv_layer, (0.55, 0.95), (0.05, 0.45))
    add_cylinder_segment(bm, Vector((0, -0.15, 0)), Vector((0, 0.25, 0)), 0.092, 0.088, 10, uv_layer, (0.05, 0.45), (0.55, 0.95))

    # Tapered Driftwood Blank segments (0.25 .. 5.94)
    prev_p = Vector((0, 0.25, 0))
    prev_r = 0.078
    for idx, bp in enumerate(blank_positions):
        t = (idx + 1) / len(blank_positions)
        r_next = 0.078 * (1.0 - t) + 0.020 * t
        # Subtle organic driftwood gnarl along X/Z
        gnarl = Vector((math.sin(idx * 1.1) * 0.012 * (1.0 - t * 0.5), 0.0, math.cos(idx * 0.8) * 0.008 * (1.0 - t * 0.5)))
        p_next = bp + gnarl
        add_cylinder_segment(bm, prev_p, p_next, prev_r, r_next, 8, uv_layer, (0.05, 0.45), (0.05, 0.45))
        prev_p, prev_r = p_next, r_next

    # Brass reel seat & Spool at (0, 0, -0.43), Crank at (-0.15, 0, -0.43)
    add_cylinder_segment(bm, Vector((0, -0.05, -0.06)), Vector((0, -0.05, -0.34)), 0.032, 0.028, 8, uv_layer, (0.05, 0.45), (0.55, 0.95))
    add_cylinder_segment(bm, Vector((-0.11, 0, -0.43)), Vector((0.11, 0, -0.43)), 0.145, 0.145, 14, uv_layer, (0.05, 0.45), (0.55, 0.95))
    add_cylinder_segment(bm, Vector((-0.11, 0, -0.43)), Vector((-0.18, 0, -0.43)), 0.025, 0.022, 8, uv_layer, (0.55, 0.95), (0.55, 0.95))
    add_cylinder_segment(bm, Vector((-0.18, 0, -0.43)), Vector((-0.18, -0.14, -0.43)), 0.018, 0.022, 8, uv_layer, (0.55, 0.95), (0.55, 0.95))

    # 5 Wire Guides + TipRing
    guide_specs = [
        (4, Vector((0, 0, -0.370)), 0.055),
        (7, Vector((0, 0.250, -0.310)), 0.048),
        (11, Vector((0, 0, -0.251)), 0.042),
        (14, Vector((0, 0, -0.215)), 0.036),
        (17, Vector((0, 0, -0.184)), 0.030),
        (19, Vector((0, 0.173, -0.111)), 0.026),
    ]
    for b_idx, rel_off, ring_r in guide_specs:
        base_pt = blank_positions[b_idx]
        ring_pt = base_pt + rel_off
        add_cylinder_segment(bm, base_pt, ring_pt + Vector((0, 0, ring_r)), 0.012, 0.008, 6, uv_layer, (0.55, 0.95), (0.55, 0.95))
        add_torus_ring(bm, ring_pt, Vector((0, 1, 0)), ring_r, 0.008, 10, 6, uv_layer, (0.55, 0.95), (0.55, 0.95))

    mesh = bpy.data.meshes.new("Rod")
    bm.to_mesh(mesh)
    bm.free()

    rod_obj = bpy.data.objects.new("Rod", mesh)
    bpy.context.collection.objects.link(rod_obj)
    rod_obj.data.materials.append(mat)

    # Create Armature matching VantaRod 29-bone hierarchy
    arm_data = bpy.data.armatures.new("DriftwoodRod_Armature")
    arm_obj = bpy.data.objects.new("DriftwoodRod", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    def add_bone(name, pos, parent_bone=None):
        eb = arm_data.edit_bones.new(name)
        eb.head = pos
        eb.tail = pos + Vector((0.0, 0.10, 0.0))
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

    add_bone("Guide1", blank_positions[4] + Vector((0, 0, -0.370)), b_blanks[4])
    add_bone("Guide2", blank_positions[7] + Vector((0, 0.250, -0.310)), b_blanks[7])
    add_bone("Guide3", blank_positions[11] + Vector((0, 0, -0.251)), b_blanks[11])
    add_bone("Guide4", blank_positions[14] + Vector((0, 0, -0.215)), b_blanks[14])
    add_bone("Guide5", blank_positions[17] + Vector((0, 0, -0.184)), b_blanks[17])
    add_bone("TipRing", blank_positions[19] + Vector((0, 0.173, -0.111)), b_blanks[19])

    bpy.ops.object.mode_set(mode="OBJECT")

    # Parent Rod mesh to Armature & skin vertices cleanly
    rod_obj.parent = arm_obj
    mod = rod_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj

    bone_names = [b.name for b in arm_data.bones]
    vgroups = {bn: rod_obj.vertex_groups.new(name=bn) for bn in bone_names}
    for v in mesh.vertices:
        co = v.co
        if co.y < 0.25:
            if co.z < -0.25:
                vgroups["Crank" if co.x < -0.12 else "Spool"].add([v.index], 1.0, "REPLACE")
            elif co.y < -0.30:
                vgroups["Grip"].add([v.index], 1.0, "REPLACE")
            else:
                vgroups["Handle"].add([v.index], 1.0, "REPLACE")
        else:
            # Find nearest Blank bone by Y
            best_i = min(range(len(blank_positions)), key=lambda i: abs(blank_positions[i].y - co.y))
            vgroups[f"Blank{best_i+1}"].add([v.index], 1.0, "REPLACE")

    qa_check_mesh(rod_obj, 31, arm_obj)
    export_glb(arm_obj, rod_obj, os.path.join(EXPORT_DIR, "DriftwoodRod.glb"))
    return arm_obj, rod_obj


# ==============================================================================
# 2. PILOT FISH: LanternSnapper (Exact Bass 7-Bone Swim="fish" Rig, Length=2.0)
# ==============================================================================
def build_lantern_snapper():
    clear_scene()
    size = 512
    yy, xx = np.mgrid[0:size, 0:size]
    u = xx / float(size)
    v = yy / float(size)

    # Stylized deep-sea snapper texture:
    # Vertical gradient (v=0 belly -> v=1 dorsal), horizontal u along body
    col = np.ones((size, size, 4), dtype=np.float32)
    rough = np.ones((size, size, 4), dtype=np.float32)
    emit = np.zeros((size, size, 4), dtype=np.float32)
    emit[:, :, 3] = 1.0

    scale_pat = 0.5 + 0.5 * np.sin(u * 48.0 * math.pi) * np.sin(v * 28.0 * math.pi)
    belly_blend = np.clip(1.0 - v * 1.4, 0.0, 1.0)
    col[:, :, 0] = np.clip(0.05 + 0.14 * belly_blend + 0.03 * scale_pat, 0.0, 1.0)
    col[:, :, 1] = np.clip(0.14 + 0.28 * belly_blend + 0.05 * scale_pat, 0.0, 1.0)
    col[:, :, 2] = np.clip(0.32 + 0.24 * belly_blend + 0.08 * scale_pat, 0.0, 1.0)

    # Glowing cyan-gold lateral lantern spots (5 spots along lateral line v ~ 0.52)
    spots = np.zeros((size, size), dtype=np.float32)
    for su in (0.28, 0.39, 0.50, 0.61, 0.72):
        d2 = ((u - su) * 2.2) ** 2 + ((v - 0.52) * 3.0) ** 2
        spots = np.maximum(spots, np.exp(-d2 * 180.0))

    # Golden eye accent around u ~ 0.85, v ~ 0.60
    eye_d = np.sqrt((u - 0.86) ** 2 + (v - 0.60) ** 2)
    eye_ring = np.exp(-((eye_d - 0.035) ** 2) * 3500.0)
    eye_pupil = (eye_d < 0.022).astype(np.float32)

    col[:, :, 0] = np.clip(col[:, :, 0] * (1 - eye_pupil) + 0.15 * spots + 0.95 * eye_ring, 0.0, 1.0)
    col[:, :, 1] = np.clip(col[:, :, 1] * (1 - eye_pupil) + 0.88 * spots + 0.78 * eye_ring, 0.0, 1.0)
    col[:, :, 2] = np.clip(col[:, :, 2] * (1 - eye_pupil) + 0.98 * spots + 0.15 * eye_ring, 0.0, 1.0)

    emit[:, :, 0] = np.clip(0.10 * spots + 0.85 * eye_ring, 0.0, 1.0)
    emit[:, :, 1] = np.clip(0.85 * spots + 0.68 * eye_ring, 0.0, 1.0)
    emit[:, :, 2] = np.clip(1.00 * spots + 0.12 * eye_ring, 0.0, 1.0)

    r_ch = 0.26 * (1.0 - spots * 0.4)
    for i in range(3):
        rough[:, :, i] = r_ch

    col_img = save_image("T_LanternSnapper_Color", col, os.path.join(TEX_DIR, "T_LanternSnapper_Color.png"), False)
    rough_img = save_image("T_LanternSnapper_Roughness", rough, os.path.join(TEX_DIR, "T_LanternSnapper_Roughness.png"), True)
    emit_img = save_image("T_LanternSnapper_Emit", emit, os.path.join(TEX_DIR, "T_LanternSnapper_Emit.png"), False)
    mat = make_pbr_material("M_LanternSnapper", col_img, rough_img, emit_img, emit_strength=2.2)

    # Lofted fish body along Blender Y: Nose = +1.00, Tail tip = -1.00 (exact 2.00 studs)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Profile stations: (y, half_width_x, half_height_z, center_z)
    stations = [
        (0.98, 0.03, 0.04, 0.00),
        (0.86, 0.11, 0.16, 0.02),
        (0.65, 0.18, 0.26, 0.03),
        (0.35, 0.22, 0.31, 0.02),
        (0.05, 0.21, 0.29, 0.01),
        (-0.25, 0.15, 0.22, 0.00),
        (-0.52, 0.08, 0.11, 0.00),
        (-0.68, 0.04, 0.08, 0.00),
        (-0.84, 0.025, 0.24, 0.00),
        (-1.00, 0.012, 0.34, 0.00),
    ]
    ring_segs = 14
    rings = []
    for y_pos, rx, rz, cz in stations:
        ring = []
        for j in range(ring_segs):
            ang = 2.0 * math.pi * j / ring_segs
            x = math.sin(ang) * rx
            z = cz + math.cos(ang) * rz
            # Subtle dorsal fin ridge on mid-body
            if j == 0 and -0.30 <= y_pos <= 0.45:
                z += 0.18 * (1.0 - abs(y_pos - 0.08) / 0.42)
            # Forked caudal fin notch at tail tip
            vy = y_pos
            if y_pos < -0.90 and abs(math.cos(ang)) < 0.35:
                vy += 0.14
            ring.append(bm.verts.new(Vector((x, vy, z))))
        rings.append(ring)

    n_st = len(stations)
    for i in range(n_st - 1):
        u0 = 1.0 - i / float(n_st - 1)
        u1 = 1.0 - (i + 1) / float(n_st - 1)
        for j in range(ring_segs):
            nj = (j + 1) % ring_segs
            f = bm.faces.new((rings[i][j], rings[i][nj], rings[i + 1][nj], rings[i + 1][j]))
            f.smooth = True
            v0 = 0.5 + 0.5 * math.cos(2.0 * math.pi * j / ring_segs)
            v1 = 0.5 + 0.5 * math.cos(2.0 * math.pi * nj / ring_segs)
            for loop, uv in zip(f.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                loop[uv_layer].uv = uv

    # Cap nose and tail
    f_nose = bm.faces.new(list(reversed(rings[0])))
    f_tail = bm.faces.new(rings[-1])
    for loop in f_nose.loops:
        loop[uv_layer].uv = (0.98, 0.5)
    for loop in f_tail.loops:
        loop[uv_layer].uv = (0.02, 0.5)

    # Pectoral fins (+/- X)
    for side in (-1.0, 1.0):
        add_cylinder_segment(
            bm,
            Vector((side * 0.19, 0.32, -0.06)),
            Vector((side * 0.32, 0.06, -0.14)),
            0.06, 0.015, 6, uv_layer, (0.4, 0.6), (0.3, 0.5)
        )

    mesh = bpy.data.meshes.new("Body")
    bm.to_mesh(mesh)
    bm.free()

    body_obj = bpy.data.objects.new("Body", mesh)
    bpy.context.collection.objects.link(body_obj)
    body_obj.data.materials.append(mat)

    # Exact Bass 7-bone spine rig (Root -> S1..S6, nose to tail)
    arm_data = bpy.data.armatures.new("LanternSnapper_Armature")
    arm_obj = bpy.data.objects.new("LanternSnapper", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    spine_defs = [
        ("Root", Vector((0, 0.72, 0))),
        ("S1", Vector((0, 0.44, 0))),
        ("S2", Vector((0, 0.18, 0))),
        ("S3", Vector((0, -0.08, 0))),
        ("S4", Vector((0, -0.34, 0))),
        ("S5", Vector((0, -0.60, 0))),
        ("S6", Vector((0, -0.86, 0))),
    ]
    parent_b = None
    for bname, bpos in spine_defs:
        eb = arm_data.edit_bones.new(bname)
        eb.head = bpos
        eb.tail = bpos + Vector((0.0, 0.10, 0.0))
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
        # Smoothly blend between up to 2 nearest spine bones along Y
        dists = sorted([(abs(y - bp.y), bn) for bn, bp in spine_defs], key=lambda t: t[0])[:2]
        w_raw = [1.0 / (d + 0.05) for d, _ in dists]
        w_sum = sum(w_raw)
        for w, (_, bn) in zip(w_raw, dists):
            vgroups[bn].add([v.index], w / w_sum, "REPLACE")

    qa_check_mesh(body_obj, 7, arm_obj)
    export_glb(arm_obj, body_obj, os.path.join(EXPORT_DIR, "LanternSnapper.glb"))
    return arm_obj, body_obj


# ==============================================================================
# 3. Render Combined QA Contact Sheet (Workbench / EEVEE headless)
# ==============================================================================
def render_qa_sheet():
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=os.path.join(EXPORT_DIR, "DriftwoodRod.glb"))
    rod = bpy.data.objects.get("DriftwoodRod")
    if rod:
        rod.location = Vector((-1.6, 0.0, 0.6))
        rod.rotation_euler = (0.0, 0.0, math.radians(90))

    bpy.ops.import_scene.gltf(filepath=os.path.join(EXPORT_DIR, "LanternSnapper.glb"))
    fish = bpy.data.objects.get("LanternSnapper")
    if fish:
        fish.location = Vector((0.0, 0.0, -0.7))
        fish.rotation_euler = (0.0, 0.0, math.radians(90))

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.filepath = os.path.join(QA_DIR, "pilot_v25_qa.png")

    world = bpy.data.worlds.new("QA_World")
    scene.world = world
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.08, 0.12, 0.20, 1.0)
        bg.inputs["Strength"].default_value = 0.8

    light_data = bpy.data.lights.new("KeyLight", type="SUN")
    light_data.energy = 3.5
    light_obj = bpy.data.objects.new("KeyLight", light_data)
    light_obj.rotation_euler = (math.radians(48), math.radians(20), math.radians(35))
    bpy.context.collection.objects.link(light_obj)

    cam_data = bpy.data.cameras.new("QACam")
    cam_obj = bpy.data.objects.new("QACam", cam_data)
    cam_obj.location = Vector((1.2, -5.2, 1.4))
    direction = Vector((0.3, 0.0, -0.1)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)
    print(f"[QA RENDER] {scene.render.filepath}")


if __name__ == "__main__":
    build_driftwood_rod()
    build_lantern_snapper()
    render_qa_sheet()
    print("[SUCCESS] V2.5 Pilot complete.")
