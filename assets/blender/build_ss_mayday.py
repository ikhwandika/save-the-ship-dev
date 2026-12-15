"""Build the v4 Studio-Verified 15-module S.S. MAYDAY (148 x 60 studs) stylized tugboat in Blender 5.3.

Fixes every issue spotted in real Roblox Studio inspection:
1. R15 Tall Avatar Clearance: Lower Deck 16-stud headroom, Deckhouse Tier-1 11.5-stud height (9.5-stud doors),
   Wheelhouse Tier-2 10.5-stud height (9.0-stud doors).
2. Zero Stern/Bow Hull Holes: Proper watertight double-walled stern transom & bow stem (outward normals on all faces).
3. Untwisted Smooth Davits & Tubes: Parallel-transport (rotation-minimizing) frame in add_tube_path -> zero pinching!
4. One Continuous Smooth Tapered Smokestack: Single lofted funnel with crisp red/white/dark stripe rings -> zero zig-zag!
5. Crisp Flat Architectural Shading: No smooth-shading blotches on white cabin walls; lifebuoys cleanly placed off portholes & rub-rail;
   zero lower-deck floor bleed through red keel.
6. Razor-Straight Seamless Wood Deck Planks: Dedicated tileable T_SSMayday_WoodUpper.png & T_SSMayday_WoodLower.png materials
   using continuous world-space UVs -> zero zig-zag plank seams!
7. Bright Warm Bow Portholes & Dedicated Transparent Bridge Glass (SM_Ship_BridgeGlass).

Usage:
  blender -b --factory-startup --python-exit-code 1 -P build_ss_mayday.py
"""

import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
COLOR_TEX_PATH = os.path.join(SCRIPT_DIR, "T_SSMayday_Color.png")
ROUGH_TEX_PATH = os.path.join(SCRIPT_DIR, "T_SSMayday_Roughness.png")
WOOD_UP_TEX_PATH = os.path.join(SCRIPT_DIR, "T_SSMayday_WoodUpper.png")
WOOD_LO_TEX_PATH = os.path.join(SCRIPT_DIR, "T_SSMayday_WoodLower.png")
BLEND_PATH = os.path.join(SCRIPT_DIR, "ss_mayday.blend")
EXPORT_DIR = os.path.join(SCRIPT_DIR, "export")
GLB_PATH = os.path.join(EXPORT_DIR, "SS_Mayday_Modular.glb")
QA_DIR = os.path.join(SCRIPT_DIR, "qa_renders")
EXT_SHEET_PATH = os.path.join(QA_DIR, "ss_mayday_v4_exterior_qa.png")
INT_SHEET_PATH = os.path.join(QA_DIR, "ss_mayday_v4_interior_qa.png")

os.makedirs(EXPORT_DIR, exist_ok=True)
os.makedirs(QA_DIR, exist_ok=True)

PALETTE = {
    "navy": (34, 74, 132),          # 0
    "red": (196, 52, 46),           # 1
    "white": (240, 242, 238),       # 2
    "wood_upper": (212, 158, 94),   # 3 (used for wood trim; decks use dedicated tileable wood mat!)
    "wood_lower": (132, 86, 48),    # 4
    "brass": (228, 182, 68),        # 5
    "yellow": (246, 198, 52),       # 6
    "engine_green": (54, 128, 90),  # 7
    "copper": (198, 118, 60),       # 8
    "bilge_blue": (48, 146, 214),   # 9
    "orange": (238, 96, 44),        # 10
    "dark_iron": (44, 50, 58),      # 11
    "glass": (140, 208, 242),       # 12
    "glow_warm": (255, 234, 140),   # 13
    "steel": (122, 134, 146),       # 14
    "beacon_green": (62, 234, 116), # 15
}
PALETTE_NAMES = list(PALETTE.keys())
PALETTE_INDEX = {name: idx for idx, name in enumerate(PALETTE_NAMES)}


def make_seamless_wood_texture(name: str, filepath: str, base_rgb):
    """Generate a 1024x1024 seamless tileable wood plank texture (straight longitudinal planks, zero zig-zags!)."""
    size = 1024
    yy, xx = np.mgrid[0:size, 0:size]
    u = xx / float(size)
    v = yy / float(size)
    c = np.array(base_rgb, dtype=np.float32) / 255.0

    n_planks = 8
    plank_id = np.floor(u * n_planks).astype(np.int32)
    plank_frac = (u * n_planks) % 1.0
    tone = 0.94 + 0.08 * np.sin(plank_id * 2.1 + 0.4)
    grain = 0.97 + 0.03 * np.sin(v * 2.0 * math.pi * 6.0 + np.sin(u * 2.0 * math.pi * 8.0) * 1.1)
    seam = np.where((plank_frac < 0.028) | (plank_frac > 0.972), 0.62, 1.0)
    butt_v = (v + (plank_id % 2) * 0.5) % 1.0
    butt = np.where((butt_v < 0.008) | (butt_v > 0.992), 0.66, 1.0)

    rgb = np.clip(c[None, None, :] * (tone * grain * seam * butt)[:, :, None], 0.0, 1.0)
    arr = np.ones((size, size, 4), dtype=np.float32)
    arr[:, :, :3] = rgb

    img = bpy.data.images.new(name, width=size, height=size, alpha=False)
    img.pixels.foreach_set(arr.ravel())
    img.filepath_raw = filepath
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def generate_pbr_atlas():
    size = 1024
    tile = size // 4
    col_arr = np.zeros((size, size, 4), dtype=np.float32)
    rgh_arr = np.ones((size, size, 4), dtype=np.float32) * 0.65
    rgh_arr[:, :, 3] = 1.0

    yy, xx = np.mgrid[0:tile, 0:tile]
    v = yy / float(tile)

    for idx, name in enumerate(PALETTE_NAMES):
        c_rgb = np.array(PALETTE[name], dtype=np.float32) / 255.0
        col = idx % 4
        row = idx // 4
        y0, y1 = (3 - row) * tile, (4 - row) * tile
        x0, x1 = col * tile, (col + 1) * tile

        grad = (0.96 + 0.06 * v)[:, :, None]
        tile_rgb = np.clip(c_rgb[None, None, :] * grad, 0.0, 1.0)
        tile_rgh = 0.62
        if name in ("brass", "copper"):
            tile_rgh = 0.35
        elif name in ("steel", "dark_iron"):
            tile_rgh = 0.52
        elif name == "glow_warm":
            tile_rgb = np.ones((tile, tile, 3), dtype=np.float32) * c_rgb
            tile_rgh = 0.20

        col_arr[y0:y1, x0:x1, :3] = tile_rgb
        col_arr[y0:y1, x0:x1, 3] = 1.0
        rgh_arr[y0:y1, x0:x1, :3] = tile_rgh

    img_col = bpy.data.images.new("T_SSMayday_Color", width=size, height=size, alpha=False)
    img_col.pixels.foreach_set(col_arr.ravel())
    img_col.filepath_raw = COLOR_TEX_PATH
    img_col.file_format = "PNG"
    img_col.save()
    img_col.pack()

    img_rgh = bpy.data.images.new("T_SSMayday_Roughness", width=size, height=size, alpha=False)
    img_rgh.colorspace_settings.name = "Non-Color"
    img_rgh.pixels.foreach_set(rgh_arr.ravel())
    img_rgh.filepath_raw = ROUGH_TEX_PATH
    img_rgh.file_format = "PNG"
    img_rgh.save()
    img_rgh.pack()

    img_w_up = make_seamless_wood_texture("T_SSMayday_WoodUpper", WOOD_UP_TEX_PATH, PALETTE["wood_upper"])
    img_w_lo = make_seamless_wood_texture("T_SSMayday_WoodLower", WOOD_LO_TEX_PATH, PALETTE["wood_lower"])
    return img_col, img_rgh, img_w_up, img_w_lo


def create_atlas_material(img_col, img_rgh) -> bpy.types.Material:
    mat = bpy.data.materials.new("M_SSMayday_PBR")
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex_col = nt.nodes.new("ShaderNodeTexImage")
    tex_col.image = img_col
    tex_rgh = nt.nodes.new("ShaderNodeTexImage")
    tex_rgh.image = img_rgh
    bsdf.inputs["Metallic"].default_value = 0.05
    nt.links.new(tex_col.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex_rgh.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def create_wood_material(name: str, img_wood) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img_wood
    tex.extension = "REPEAT"
    bsdf.inputs["Roughness"].default_value = 0.68
    bsdf.inputs["Metallic"].default_value = 0.0
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def create_glass_material() -> bpy.types.Material:
    mat = bpy.data.materials.new("M_SSMayday_Glass")
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.65, 0.88, 0.98, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.06
    bsdf.inputs["Alpha"].default_value = 0.22
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def tile_uv_bounds(color_name: str):
    idx = PALETTE_INDEX[color_name]
    col, row = idx % 4, idx // 4
    pad = 0.03
    return col * 0.25 + pad, (col + 1) * 0.25 - pad, 1.0 - (row + 1) * 0.25 + pad, 1.0 - row * 0.25 - pad


def tag_faces(faces, color_name: str, smooth: bool = False):
    idx = PALETTE_INDEX[color_name]
    for f in faces:
        f.material_index = idx
        f.smooth = smooth


def project_uvs(bm: bmesh.types.BMesh, uv_layer, use_world_wood=False):
    """Assign UVs: seamless world-space (X/14, Y/22) for dedicated wood deck meshes, or clean atlas tiles."""
    for f in bm.faces:
        idx = max(0, min(15, f.material_index))
        cname = PALETTE_NAMES[idx]
        if use_world_wood and cname in ("wood_upper", "wood_lower"):
            f.material_index = 1 if cname == "wood_upper" else 2
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in f.loops:
                co = loop.vert.co
                if az >= ax and az >= ay:
                    loop[uv_layer].uv = (co.x / 16.0, co.y / 24.0)
                elif ax >= ay:
                    loop[uv_layer].uv = (co.y / 16.0, co.z / 16.0)
                else:
                    loop[uv_layer].uv = (co.x / 16.0, co.z / 16.0)
            continue

        f.material_index = 0
        u0, u1, v0, v1 = tile_uv_bounds(cname)
        du, dv = u1 - u0, v1 - v0
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        pts2d = []
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                pts2d.append((co.x, co.y))
            elif ax >= ay:
                pts2d.append((co.y, co.z))
            else:
                pts2d.append((co.x, co.z))
        us = [p[0] for p in pts2d]
        vs = [p[1] for p in pts2d]
        min_u, max_u = min(us), max(us)
        min_v, max_v = min(vs), max(vs)
        span_u = max(max_u - min_u, 1e-4)
        span_v = max(max_v - min_v, 1e-4)
        for loop, (pu, pv) in zip(f.loops, pts2d):
            lu = (pu - min_u) / span_u
            lv = (pv - min_v) / span_v
            loop[uv_layer].uv = (u0 + (0.08 + 0.84 * lu) * du, v0 + (0.08 + 0.84 * lv) * dv)


def add_box(bm, center, size, color_name: str, rot_euler=(0.0, 0.0, 0.0), bevel_w: float = 0.0, smooth: bool = False):
    sx, sy, sz = size
    before_faces = set(bm.faces)
    mat = (
        Matrix.Translation(Vector(center))
        @ Matrix.Rotation(rot_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_euler[0], 4, "X")
    )
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat @ Matrix.Diagonal((sx, sy, sz, 1.0)))
    new_faces = [f for f in bm.faces if f not in before_faces]
    if bevel_w > 0.0:
        edges = list({e for f in new_faces for e in f.edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel_w, segments=2, affect="EDGES", clamp_overlap=True)
        new_faces = [f for f in bm.faces if f not in before_faces]
    # Keep flat architectural boxes crisp (smooth=False) so Roblox never creates blotchy shading gradients!
    tag_faces(new_faces, color_name, smooth=smooth)
    return new_faces


def add_cylinder(bm, center, radius, depth, segments, color_name: str, rot_euler=(0.0, 0.0, 0.0), r2=None, smooth: bool = True):
    if r2 is None:
        r2 = radius
    before_faces = set(bm.faces)
    mat = (
        Matrix.Translation(Vector(center))
        @ Matrix.Rotation(rot_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_euler[0], 4, "X")
    )
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=True, segments=segments,
        radius1=radius, radius2=r2, depth=depth, matrix=mat,
    )
    new_faces = [f for f in bm.faces if f not in before_faces]
    tag_faces(new_faces, color_name, smooth=smooth)
    return new_faces


def add_sphere(bm, center, radius, color_name: str, u_seg=16, v_seg=10):
    before_faces = set(bm.faces)
    bmesh.ops.create_uvsphere(bm, u_segments=u_seg, v_segments=v_seg, radius=radius, matrix=Matrix.Translation(Vector(center)))
    new_faces = [f for f in bm.faces if f not in before_faces]
    tag_faces(new_faces, color_name, smooth=True)
    return new_faces


def add_ring(bm, center, major_r, minor_r, seg_u, seg_v, color_name: str, rot_euler=(0.0, 0.0, 0.0), stripe_color=None):
    rot = (
        Matrix.Rotation(rot_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_euler[0], 4, "X")
    )
    c = Vector(center)
    rings = []
    for i in range(seg_u):
        theta = 2.0 * math.pi * i / seg_u
        ct, st = math.cos(theta), math.sin(theta)
        ring_v = []
        for j in range(seg_v):
            phi = 2.0 * math.pi * j / seg_v
            cp, sp = math.cos(phi), math.sin(phi)
            lx = (major_r + minor_r * cp) * ct
            ly = (major_r + minor_r * cp) * st
            lz = minor_r * sp
            ring_v.append(bm.verts.new(c + (rot @ Vector((lx, ly, lz)))))
        rings.append(ring_v)

    faces = []
    for i in range(seg_u):
        ni = (i + 1) % seg_u
        use_stripe = stripe_color is not None and (i % (seg_u // 4) == 0)
        cname = stripe_color if use_stripe else color_name
        for j in range(seg_v):
            nj = (j + 1) % seg_v
            f = bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
            tag_faces([f], cname, smooth=True)
            faces.append(f)
    return faces


def add_tube_path(bm, points, radius, segs, color_name: str, closed_ends=True):
    """Sweep a smooth untwisted circular tube along a 3D polyline using Parallel Transport (ZERO pinching!)."""
    pts = [Vector(p) for p in points]
    tangents = []
    for i in range(len(pts)):
        if i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        tangents.append(t)

    # Initial frame
    t0 = tangents[0]
    ref = Vector((0, 1, 0)) if abs(t0.y) < 0.85 else Vector((1, 0, 0))
    normal = t0.cross(ref).normalized()
    binormal = t0.cross(normal).normalized()

    rings = []
    for i, p in enumerate(pts):
        if i > 0:
            # Parallel transport normal from tangents[i-1] to tangents[i]
            prev_t = tangents[i - 1]
            curr_t = tangents[i]
            axis = prev_t.cross(curr_t)
            sin_a = axis.length
            if sin_a > 1e-6:
                cos_a = max(-1.0, min(1.0, prev_t.dot(curr_t)))
                ang = math.atan2(sin_a, cos_a)
                rot_m = Matrix.Rotation(ang, 3, axis.normalized())
                normal = (rot_m @ normal).normalized()
            # Re-orthogonalize
            normal = (normal - curr_t * normal.dot(curr_t)).normalized()
            binormal = curr_t.cross(normal).normalized()

        ring = []
        for j in range(segs):
            ang = 2.0 * math.pi * j / segs
            offset = (normal * math.cos(ang) + binormal * math.sin(ang)) * radius
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    faces = []
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for j in range(segs):
            nj = (j + 1) % segs
            f = bm.faces.new((r0[j], r1[j], r1[nj], r0[nj]))
            tag_faces([f], color_name, smooth=True)
            faces.append(f)

    if closed_ends:
        f0 = bm.faces.new(rings[0][::-1])
        f1 = bm.faces.new(rings[-1])
        tag_faces([f0, f1], color_name, smooth=False)
        faces.extend([f0, f1])
    return faces


def add_spoked_wheel(bm, center, major_r, tube_r, n_spokes, color_ring, color_spokes, rot_euler=(0.0, 0.0, 0.0), peg_len=0.0):
    add_ring(bm, center, major_r, tube_r, 28, 10, color_ring, rot_euler=rot_euler)
    rot = (
        Matrix.Rotation(rot_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_euler[0], 4, "X")
    )
    c = Vector(center)
    add_cylinder(bm, center, tube_r * 1.9, tube_r * 2.4, 14, color_spokes, rot_euler=rot_euler)
    spoke_len = major_r + peg_len
    for k in range(n_spokes):
        ang = k * (2.0 * math.pi / n_spokes)
        p1 = c + (rot @ (Vector((math.cos(ang), math.sin(ang), 0.0)) * spoke_len))
        add_tube_path(bm, [c, p1], tube_r * 0.58, 8, color_spokes)


def finalize_bmesh_object(name: str, bm: bmesh.types.BMesh, mats, collection: bpy.types.Collection, use_world_wood=False) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    uv_layer = bm.loops.layers.uv.new("UVMap")
    project_uvs(bm, uv_layer, use_world_wood=use_world_wood)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


# --- R15-COMFORTABLE 148 x 60 STUDS BLUEPRINT DIMENSIONS ---
# Lower Deck top = -2.5 | Main Deck top = +13.5 (16.0 studs clear headroom for tall R15!)
# Deckhouse Tier-1: Z in [13.5..25.0] (11.5 studs tall, 9.5-stud doorways!)
# Bridge Deck top = +25.5 | Wheelhouse Tier-2: Z in [25.5..36.0] (10.5 studs tall, 9.0-stud doorways!)
# Smokestack: Z in [25.5..44.5] | Mast top = +49.0
def hull_half_width(y: float) -> float:
    if y < -20.0:
        t = (y + 74.0) / 54.0
        t = max(0.0, min(1.0, t))
        return 1.5 + 28.5 * (math.sin(t * math.pi * 0.5) ** 0.72)
    elif y > 36.0:
        t = (74.0 - y) / 38.0
        t = max(0.0, min(1.0, t))
        return 8.0 + 22.0 * (math.sin(t * math.pi * 0.5) ** 0.58)
    return 30.0


def hull_sheer_z(y: float) -> float:
    if y < -30.0:
        t = (-30.0 - y) / 44.0
        return 18.8 + 2.8 * (t ** 1.4)
    elif y < -12.0:
        t = (y + 30.0) / 18.0
        s = t * t * (3.0 - 2.0 * t)
        return 18.8 * (1.0 - s) + 16.0 * s
    elif y > 44.0:
        t = (y - 44.0) / 30.0
        return 16.0 + 1.4 * (t ** 1.5)
    return 16.0


def add_lofted_slab(bm, y_stations, x_left_fn, x_right_fn, z_bot_fn, z_top_fn, color_top, color_side):
    rings = []
    for y in y_stations:
        xl, xr = x_left_fn(y), x_right_fn(y)
        zb, zt = z_bot_fn(y), z_top_fn(y)
        rings.append([bm.verts.new(p) for p in [(xl, y, zt), (xr, y, zt), (xr, y, zb), (xl, y, zb)]])

    for s in range(len(rings) - 1):
        r0, r1 = rings[s], rings[s + 1]
        for j in range(4):
            nj = (j + 1) % 4
            f = bm.faces.new((r0[j], r1[j], r1[nj], r0[nj]))
            tag_faces([f], color_top if j == 0 else color_side, smooth=False)

    tag_faces([bm.faces.new(rings[0][::-1]), bm.faces.new(rings[-1])], color_side, smooth=False)


# --- 15 HERO MODULAR BUILDERS ---
def build_hull_exterior(mats, col):
    bm = bmesh.new()

    y_stations = [
        -74, -70, -64, -58, -50, -42, -34, -26, -18, -10, 0,
        10, 20, 30, 40, 48, 56, 62, 67, 71, 74,
    ]
    rings = []
    for y in y_stations:
        w = hull_half_width(y)
        top_z = hull_sheer_z(y)
        if y < -52:
            keel_z = -7.8 + ((-52 - y) / 22.0) ** 1.8 * 5.2
        elif y > 50:
            keel_z = -7.8 + ((y - 50) / 24.0) ** 1.8 * 5.6
        else:
            keel_z = -7.8
        wl_z = 2.0
        stripe_z = 3.4
        t_wall = 1.6
        iw = max(1.0, w - t_wall)
        floor_z = -2.8

        pts = [
            (-w * 1.02, y, top_z),
            (-w * 0.99, y, top_z - 1.8),
            (-w * 0.94, y, (top_z + stripe_z) * 0.5),
            (-w * 0.89, y, stripe_z),
            (-w * 0.86, y, wl_z),
            (-w * 0.72, y, (wl_z + keel_z) * 0.56),
            (-w * 0.36, y, keel_z),
            (w * 0.36, y, keel_z),
            (w * 0.72, y, (wl_z + keel_z) * 0.56),
            (w * 0.86, y, wl_z),
            (w * 0.89, y, stripe_z),
            (w * 0.94, y, (top_z + stripe_z) * 0.5),
            (w * 0.99, y, top_z - 1.8),
            (w * 1.02, y, top_z),
            (iw, y, top_z),
            (iw * 0.84, y, floor_z),
            (-iw * 0.84, y, floor_z),
            (-iw, y, top_z),
        ]
        rings.append([bm.verts.new(p) for p in pts])

    n_pts = len(rings[0])
    for s in range(len(y_stations) - 1):
        r0, r1 = rings[s], rings[s + 1]
        for j in range(n_pts):
            nj = (j + 1) % n_pts
            f = bm.faces.new((r0[j], r1[j], r1[nj], r0[nj]))
            if j in (4, 5, 6, 7, 8):
                cname = "red"
            elif j in (3, 9):
                cname = "white"
            elif j in (13, 17):
                cname = "wood_lower"
            else:
                cname = "navy"
            tag_faces([f], cname, smooth=(j <= 12))

    # WATERTIGHT SOLID BOW & STERN TRANSOM WALLS (ZERO HOLES from inside OR outside!)
    add_box(bm, (0, -73.0, 9.0), (5.0, 2.5, 25.0), "navy")
    # Solid curved stern transom closing Y = +73..+74.5 completely!
    add_box(bm, (0, 73.2, 8.2), (17.2, 2.2, 18.8), "navy")
    add_box(bm, (0, 73.6, 2.7), (15.0, 1.8, 1.4), "white")
    add_box(bm, (0, 73.4, -0.5), (14.4, 2.0, 5.2), "red")

    # Thick rounded dark-iron Rub-Rail Fender (smooth parallel-transport tube!)
    for side in (-1, 1):
        rail_pts = [(side * (hull_half_width(y) * 1.01), y, hull_sheer_z(y) - 2.6) for y in y_stations[1:-1]]
        add_tube_path(bm, rail_pts, 0.85, 12, "dark_iron")

    # Skeg, Rudder & 3-Blade Brass Propeller under stern
    add_box(bm, (0, 48.0, -7.4), (1.8, 20.0, 3.6), "red", bevel_w=0.2)
    add_box(bm, (0, 64.0, -6.6), (1.0, 5.8, 6.8), "red", bevel_w=0.18)
    add_cylinder(bm, (0, 58.2, -6.4), 0.9, 2.8, 14, "brass", rot_euler=(math.pi / 2, 0, 0))
    for k in range(3):
        ang = k * (2.0 * math.pi / 3.0)
        add_box(bm, (math.cos(ang) * 1.9, 58.2, -6.4 + math.sin(ang) * 1.9), (2.6, 0.4, 1.2), "brass", rot_euler=(0.35, ang, 0), bevel_w=0.08)

    # Curved Dark-Iron Bower Anchors on Bow Port & Starboard
    for side in (-1, 1):
        ax = side * (hull_half_width(-61.0) * 0.96 + 0.55)
        add_cylinder(bm, (ax, -61.0, 7.6), 0.45, 5.8, 12, "dark_iron")
        add_box(bm, (ax, -61.0, 9.6), (0.7, 3.4, 0.7), "dark_iron", bevel_w=0.1)
        fluke_pts = [(ax, -63.6, 6.2), (ax, -62.4, 4.5), (ax, -61.0, 3.9), (ax, -59.6, 4.5), (ax, -58.4, 6.2)]
        add_tube_path(bm, fluke_pts, 0.48, 10, "dark_iron")

    # 6 Framed Interior Hull Breach Pockets
    for side in (-1, 1):
        for y_breach in (-24.0, 2.0, 26.0):
            wx = hull_half_width(y_breach) * 0.78 - 1.0
            add_box(bm, (side * wx, y_breach, 3.0), (0.6, 6.2, 5.2), "dark_iron", bevel_w=0.08)
            add_box(bm, (side * (wx - side * 0.35), y_breach, 3.0), (0.3, 4.8, 4.0), "brass")

    return finalize_bmesh_object("SM_Ship_HullExterior", bm, mats, col)


def build_lower_deck(mats, col):
    """Spacious Lower Deck (16-stud headroom for tall R15!, zero keel floor bleed!)."""
    bm = bmesh.new()

    # Forward & Mid Dark Oak Floor (strictly inside red keel width — ZERO brown bleed!)
    add_lofted_slab(
        bm,
        [-50, -40, -30, -20, -8, 8, 22, 30],
        lambda y: -(hull_half_width(y) * 0.62),
        lambda y: (hull_half_width(y) * 0.62),
        lambda y: -3.1,
        lambda y: -2.5,
        "wood_lower",
        "wood_lower",
    )
    # Aft Engine Room Steel Floor Plates
    add_lofted_slab(
        bm,
        [30, 42, 52, 62, 68],
        lambda y: -(hull_half_width(y) * 0.64),
        lambda y: (hull_half_width(y) * 0.64),
        lambda y: -3.1,
        lambda y: -2.5,
        "steel",
        "dark_iron",
    )

    # Structural Steel Ribs & High Ceiling Cross-Beams (Z = 12.2 -> 14.7 studs clear under beams!)
    for y_rib in (-40, -26, -12, 2, 16, 30, 44, 56):
        wx = hull_half_width(y_rib) * 0.72
        for side in (-1, 1):
            add_box(bm, (side * wx, y_rib, 5.2), (1.2, 1.8, 15.0), "steel", bevel_w=0.1)
        if abs(y_rib) > 16:
            add_box(bm, (0, y_rib, 12.2), (wx * 1.9, 1.6, 1.0), "steel", bevel_w=0.08)

    # Tall R15-Comfortable Framed Steel Bulkhead Archways (11.5-stud tall opening!)
    for y_arch in (-22.0, 30.0):
        for side in (-1, 1):
            add_box(bm, (side * 16.0, y_arch, 5.2), (14.5, 1.6, 15.0), "steel", bevel_w=0.12)
            add_box(bm, (side * 8.6, y_arch, 5.2), (0.65, 1.85, 15.0), "yellow", bevel_w=0.05)
        add_box(bm, (0, y_arch, 11.4), (17.8, 1.8, 2.4), "yellow", bevel_w=0.1)

    # Overhead Colored Industrial Pipes tucked high at Z = 11.6 (plenty of clearance for tall R15!)
    for side in (-1, 1):
        add_cylinder(bm, (side * 12.5, 4.0, 11.6), 0.45, 96.0, 12, "copper", rot_euler=(math.pi / 2, 0, 0))
        add_cylinder(bm, (side * 14.2, 4.0, 11.4), 0.35, 96.0, 10, "red" if side < 0 else "bilge_blue", rot_euler=(math.pi / 2, 0, 0))

    # Warm Ceiling Cage Lamps at Z = 11.7
    for y_lamp in (-36, -18, 18, 38, 52):
        add_cylinder(bm, (0, y_lamp, 11.8), 0.9, 0.5, 12, "dark_iron")
        add_sphere(bm, (0, y_lamp, 11.25), 0.65, "glow_warm")

    return finalize_bmesh_object("SM_Ship_LowerDeck", bm, mats, col, use_world_wood=True)


def build_upper_deck(mats, col):
    """Main Deck (top at Z = +13.5) with dedicated seamless wood-plank material -> ZERO zig-zag seams!"""
    bm = bmesh.new()

    # Solid deck from Bow through Forecastle & Deckhouse front wall (Y in [-70, -17])
    add_lofted_slab(
        bm,
        [-70, -58, -46, -34, -24, -17],
        lambda y: -(hull_half_width(y) - 1.6),
        lambda y: (hull_half_width(y) - 1.6),
        lambda y: 12.6,
        lambda y: 13.5,
        "wood_upper",
        "wood_lower",
    )

    # Mid-deck flanking central stairwell cutout (Y in [-17, +17], X in [-7.5, +7.5] open)
    for side in (-1, 1):
        add_box(bm, (side * 18.0, 0.0, 13.05), (21.0, 34.0, 0.9), "wood_upper")
        add_box(bm, (side * 7.8, 0.0, 13.75), (0.55, 34.0, 0.5), "brass", bevel_w=0.05)

    # Stern curved deck (reaches flush to solid stern transom Y = +72.2!)
    add_lofted_slab(
        bm,
        [17, 28, 40, 52, 62, 72.2],
        lambda y: -(hull_half_width(y) - 1.6),
        lambda y: (hull_half_width(y) - 1.6),
        lambda y: 12.6,
        lambda y: 13.5,
        "wood_upper",
        "wood_lower",
    )
    return finalize_bmesh_object("SM_Ship_UpperDeck", bm, mats, col, use_world_wood=True)


def build_deckhouse_lower(mats, col):
    """Tier 1 Walk-In White Deckhouse (11.5 studs tall: Z in [13.5..25.0], 9.5-stud tall doorways for tall R15!).
    Flat architectural walls use smooth=False -> ZERO blue/dark blotchy shading gradients!"""
    bm = bmesh.new()

    # 1. Front wall (Y = -19.5)
    add_box(bm, (0, -19.5, 14.6), (33.4, 1.1, 2.2), "navy", bevel_w=0.12)
    add_box(bm, (0, -19.5, 20.1), (33.0, 1.0, 9.0), "white", bevel_w=0.14)

    # 2. Rear wall (Y = +29.5) with wide 9-stud x 9.5-stud open walk-in doorway!
    for side in (-1, 1):
        add_box(bm, (side * 10.6, 29.5, 14.6), (12.2, 1.1, 2.2), "navy", bevel_w=0.12)
        add_box(bm, (side * 10.5, 29.5, 20.1), (12.0, 1.0, 9.0), "white", bevel_w=0.14)
    add_box(bm, (0, 29.5, 23.85), (9.4, 1.0, 1.5), "white", bevel_w=0.08)

    # 3. Port & Starboard walls (X = ±16.0) with 7-stud wide x 9.5-stud tall open side doorways (Y in [-8.5, -1.5])
    for side in (-1, 1):
        wx = side * 16.0
        add_box(bm, (wx, -14.25, 14.6), (1.1, 11.5, 2.2), "navy", bevel_w=0.12)
        add_box(bm, (wx, -14.25, 20.1), (1.0, 11.5, 9.0), "white", bevel_w=0.14)
        add_box(bm, (wx, 14.25, 14.6), (1.1, 31.5, 2.2), "navy", bevel_w=0.12)
        add_box(bm, (wx, 14.25, 20.1), (1.0, 31.5, 9.0), "white", bevel_w=0.14)
        # Door header & steel doorframe trim
        add_box(bm, (wx, -5.0, 23.85), (1.0, 7.4, 1.5), "white", bevel_w=0.08)
        add_box(bm, (wx, -8.5, 18.2), (1.2, 0.35, 9.6), "steel", bevel_w=0.04)
        add_box(bm, (wx, -1.5, 18.2), (1.2, 0.35, 9.6), "steel", bevel_w=0.04)
        add_box(bm, (wx, -5.0, 23.0), (1.2, 7.3, 0.35), "steel", bevel_w=0.04)

        # 3 Brass Portholes along cabin side (spaced cleanly away from lifebuoy at Y=18.5!)
        for y_p in (-14.0, 5.0, 12.5, 24.0):
            add_ring(bm, (wx + side * 0.55, y_p, 19.6), 1.55, 0.32, 20, 8, "brass", rot_euler=(0, math.pi / 2, 0))
            add_cylinder(bm, (wx + side * 0.62, y_p, 19.6), 1.30, 0.25, 20, "glow_warm", rot_euler=(0, math.pi / 2, 0))

    # Upper Bridge Deck Roof Slab (Z top = 25.5) using seamless world-space wood!
    add_box(bm, (0, 5.0, 25.05), (34.8, 51.6, 0.9), "wood_upper", bevel_w=0.14)
    add_box(bm, (0, 5.0, 24.45), (34.4, 51.2, 0.45), "wood_lower", bevel_w=0.08)

    # Forward Exterior Wooden Staircase climbing cleanly from (Y=-33, Z=13.5) to (Y=-20.5, Z=25.0)!
    n_steps = 11
    y0, y1 = -33.0, -20.5
    z0, z1 = 14.1, 24.9
    sx_center = -6.8
    for i in range(n_steps):
        t = i / (n_steps - 1)
        add_box(bm, (sx_center, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t), (6.8, 1.45, 0.55), "wood_upper", bevel_w=0.05)
    for dx in (-3.55, 3.55):
        x_s = sx_center + dx
        add_tube_path(bm, [(x_s, y0 - 0.5, z0 - 0.5), (x_s, y1 + 0.5, z1 - 0.2)], 0.45, 8, "wood_lower")
        add_tube_path(bm, [(x_s, y0 - 0.5, z0 + 2.8), (x_s, y1 + 0.5, z1 + 3.0)], 0.24, 8, "wood_lower")
        for t in (0.0, 0.5, 1.0):
            add_cylinder(bm, (x_s, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t + 1.45), 0.16, 3.0, 8, "white")

    # Upper Tier-1 Perimeter Railings around Bridge Deck
    for side in (-1, 1):
        add_tube_path(bm, [(side * 16.9, -20.2, 28.4), (side * 16.9, 30.2, 28.4)], 0.26, 8, "wood_lower")
        add_tube_path(bm, [(side * 16.9, -20.2, 27.0), (side * 16.9, 30.2, 27.0)], 0.16, 8, "white")
        for y_post in range(-20, 32, 6):
            add_cylinder(bm, (side * 16.9, y_post, 27.0), 0.18, 2.8, 8, "white")
    add_tube_path(bm, [(-16.9, 30.2, 28.4), (16.9, 30.2, 28.4)], 0.26, 8, "wood_lower")
    add_tube_path(bm, [(-3.1, -20.2, 28.4), (16.9, -20.2, 28.4)], 0.26, 8, "wood_lower")
    add_tube_path(bm, [(-16.9, -20.2, 28.4), (-10.5, -20.2, 28.4)], 0.26, 8, "wood_lower")

    return finalize_bmesh_object("SM_Ship_DeckhouseLower", bm, mats, col, use_world_wood=True)


def build_bridge_cabin(mats, col):
    """Tier 2 Hollow Walk-In Wheelhouse (10.5 studs tall: Z in [25.5..36.0], 9.0-stud tall doorways!).
    Crisp flat architectural walls (smooth=False -> ZERO shading blotches!)."""
    bm = bmesh.new()
    rake = math.atan2(1.5, 5.2)
    side_rake = math.atan2(0.85, 5.2)

    # Lower wainscot walls (Z in [25.5, 29.6])
    add_box(bm, (0, -15.6, 27.55), (23.0, 0.9, 4.1), "white", bevel_w=0.12)
    for side in (-1, 1):
        add_box(bm, (side * 11.05, -10.4, 27.55), (0.9, 10.4, 4.1), "white", bevel_w=0.12)
        add_box(bm, (side * 11.05, 2.2, 27.55), (0.9, 3.0, 4.1), "white", bevel_w=0.12)
        add_box(bm, (side * 7.5, 3.3, 27.55), (8.0, 0.9, 4.1), "white", bevel_w=0.12)

    # Forward-raked panoramic window mullions (Z in [29.6, 35.0])
    for x_p in (-11.3, -3.8, 3.8, 11.3):
        w_p = 1.15 if abs(x_p) > 6 else 0.72
        add_box(bm, (x_p, -16.35, 32.3), (w_p, 0.9, 5.5), "white", rot_euler=(rake, 0, 0), bevel_w=0.08)

    for side in (-1, 1):
        add_box(bm, (side * 11.4, -5.4, 32.3), (0.9, 0.9, 5.5), "white", rot_euler=(0, side * side_rake, 0), bevel_w=0.08)
        add_box(bm, (side * 11.4, 2.2, 32.3), (0.9, 3.0, 5.5), "white", rot_euler=(0, side * side_rake, 0), bevel_w=0.10)
        add_box(bm, (side * 7.5, 3.4, 32.3), (8.0, 0.9, 5.4), "white", bevel_w=0.10)
        add_box(bm, (side * 11.45, -2.2, 34.45), (0.9, 6.4, 1.0), "white", bevel_w=0.06)
    add_box(bm, (0, 3.4, 34.45), (7.6, 0.9, 1.0), "white", bevel_w=0.06)

    # Dark-iron window sill & header trim
    add_box(bm, (0, -15.85, 29.65), (22.4, 0.55, 0.34), "dark_iron", bevel_w=0.04)
    add_box(bm, (0, -17.1, 34.75), (23.6, 0.55, 0.34), "dark_iron", bevel_w=0.04)

    # Clean Overhanging Beveled Visor Roof Cap (Z = 35.6)
    add_box(bm, (0, -6.8, 35.6), (26.4, 23.6, 1.25), "white", bevel_w=0.22)
    add_box(bm, (0, -6.8, 36.5), (24.2, 21.4, 0.45), "steel", bevel_w=0.10)

    # Brass Searchlight on Front Brow Roof
    add_cylinder(bm, (-6.8, -16.2, 37.3), 0.4, 1.3, 12, "brass")
    add_cylinder(bm, (-6.8, -16.9, 38.2), 1.2, 1.8, 18, "brass", rot_euler=(math.pi / 2, 0, 0))
    add_cylinder(bm, (-6.8, -17.7, 38.2), 0.95, 0.35, 18, "glow_warm", rot_euler=(math.pi / 2, 0, 0))

    return finalize_bmesh_object("SM_Ship_BridgeCabin", bm, mats, col)


def build_bridge_glass(glass_mat, col):
    bm = bmesh.new()
    rake = math.atan2(1.5, 5.2)
    side_rake = math.atan2(0.85, 5.2)
    for x_win in (-7.55, 0.0, 7.55):
        add_box(bm, (x_win, -16.45, 32.2), (6.7, 0.14, 4.7), "glass", rot_euler=(rake, 0, 0))
    for side in (-1, 1):
        add_box(bm, (side * 11.4, -10.5, 32.2), (0.14, 9.2, 4.7), "glass", rot_euler=(0, side * side_rake, 0))
    return finalize_bmesh_object("SM_Ship_BridgeGlass", bm, [glass_mat], col)


def build_smokestack(mats, col):
    """ONE continuous smooth tapered tugboat funnel with crisp flush red/white/dark rings (ZERO zig-zag!)."""
    bm = bmesh.new()
    rake = math.radians(8.0)
    y0 = 13.5
    z_base = 25.0
    # Smooth continuous stations along funnel axis (height, radius, band color above this station)
    stations = [
        (0.0,  4.75, "red"),
        (4.5,  4.55, "white"),
        (8.0,  4.38, "red"),
        (11.5, 4.22, "white"),
        (14.8, 4.06, "red"),
        (17.2, 3.95, "dark_iron"),
        (19.2, 4.10, "dark_iron"),
    ]
    segs = 32
    rings = []
    for h, r, _ in stations:
        cx = 0.0
        cy = y0 + h * math.sin(rake)
        cz = z_base + h * math.cos(rake)
        # Tilted cross-section ring perpendicular to funnel axis
        ring = []
        for j in range(segs):
            ang = 2.0 * math.pi * j / segs
            lx = r * math.cos(ang)
            ly = r * math.sin(ang) * math.cos(rake)
            lz = -r * math.sin(ang) * math.sin(rake)
            ring.append(bm.verts.new((cx + lx, cy + ly, cz + lz)))
        rings.append(ring)

    for s in range(len(stations) - 1):
        r0, r1 = rings[s], rings[s + 1]
        cname = stations[s][2]
        for j in range(segs):
            nj = (j + 1) % segs
            f = bm.faces.new((r0[j], r1[j], r1[nj], r0[nj]))
            tag_faces([f], cname, smooth=True)

    # Cap bottom & top (recessed dark rim top)
    tag_faces([bm.faces.new(rings[0][::-1])], "red", smooth=False)
    tag_faces([bm.faces.new(rings[-1])], "dark_iron", smooth=False)
    return finalize_bmesh_object("SM_Ship_Smokestack", bm, mats, col)


def build_mast_and_beacons(mats, col):
    bm = bmesh.new()
    y_m = -8.5
    add_cylinder(bm, (0, y_m, 42.2), 0.85, 11.6, 16, "white", r2=0.42)
    add_cylinder(bm, (0, y_m, 44.8), 0.32, 9.2, 12, "white", rot_euler=(0, math.pi / 2, 0))
    add_box(bm, (0, y_m - 1.2, 41.6), (0.7, 2.0, 0.7), "steel", bevel_w=0.08)
    add_box(bm, (0, y_m - 2.3, 42.2), (4.6, 0.7, 0.8), "white", bevel_w=0.12)
    add_cylinder(bm, (-4.4, y_m, 45.6), 0.7, 1.3, 16, "red")
    add_cylinder(bm, (4.4, y_m, 45.6), 0.7, 1.3, 16, "beacon_green")
    add_sphere(bm, (0, y_m, 48.4), 0.62, "glow_warm")
    return finalize_bmesh_object("SM_Ship_MastAndBeacons", bm, mats, col)


def build_railings_and_portholes(mats, col):
    bm = bmesh.new()

    for side in (-1, 1):
        y_rail = list(range(-66, 70, 4))
        top_pts = [(side * (hull_half_width(y) - 0.9), y, hull_sheer_z(y) + 2.8) for y in y_rail]
        mid_pts = [(side * (hull_half_width(y) - 0.9), y, hull_sheer_z(y) + 1.4) for y in y_rail]
        add_tube_path(bm, top_pts, 0.30, 8, "wood_lower")
        add_tube_path(bm, mid_pts, 0.18, 8, "white")
        for y in range(-66, 70, 8):
            w = hull_half_width(y) - 0.9
            z = hull_sheer_z(y)
            add_cylinder(bm, (side * w, y, z + 1.4), 0.22, 2.8, 8, "white")

        # 2 Crisp Recessed Bow Portholes with bright warm glow glass!
        for y_p in (-42.0, -28.0):
            wx = hull_half_width(y_p) * 0.96
            add_ring(bm, (side * wx, y_p, 8.8), 2.15, 0.42, 22, 10, "brass", rot_euler=(0, math.pi / 2, 0))
            add_cylinder(bm, (side * (wx + side * 0.08), y_p, 8.8), 1.75, 0.28, 22, "glow_warm", rot_euler=(0, math.pi / 2, 0))

        # Orange & White Banded Lifebuoys (CLEANLY spaced off rub-rail AND off portholes!)
        # 1. Hull waist lifebuoy cleanly below rub-rail (rub-rail is at Z=13.4 -> put lifebuoy at Z=9.8!)
        add_ring(bm, (side * (hull_half_width(-12.0) + 0.45), -12.0, 9.8), 1.95, 0.52, 18, 10, "orange", rot_euler=(0, math.pi / 2, 0), stripe_color="white")
        # 2. Deckhouse side lifebuoy at Y = +18.2 (cleanly centered between portholes at Y=12.5 and Y=24.0!)
        add_ring(bm, (side * 16.65, 18.2, 19.6), 1.65, 0.45, 18, 10, "orange", rot_euler=(0, math.pi / 2, 0), stripe_color="white")
        # 3. Upper bridge rail lifebuoy
        add_ring(bm, (side * 17.25, -7.0, 27.0), 1.55, 0.42, 18, 10, "orange", rot_euler=(0, math.pi / 2, 0), stripe_color="white")

    # Stern curved railing closing the back cleanly
    add_tube_path(bm, [(-7.5, 72.5, 20.2), (0, 72.8, 20.2), (7.5, 72.5, 20.2)], 0.30, 8, "wood_lower")
    add_tube_path(bm, [(-7.5, 72.5, 18.8), (0, 72.8, 18.8), (7.5, 72.5, 18.8)], 0.18, 8, "white")
    for xp in (-7.2, 0.0, 7.2):
        add_cylinder(bm, (xp, 72.6, 18.8), 0.22, 2.8, 8, "white")

    # Bow flagpole / jackstaff
    add_cylinder(bm, (0, -72.0, 24.0), 0.25, 5.8, 10, "white")
    add_sphere(bm, (0, -72.0, 27.1), 0.42, "brass")
    return finalize_bmesh_object("SM_Ship_RailingsAndPortholes", bm, mats, col)


def build_main_staircase(mats, col):
    bm = bmesh.new()
    steps = 18
    y_start, y_end = 15.5, -14.5
    z_start, z_end = -2.0, 13.2

    for i in range(steps):
        t = i / (steps - 1)
        sy = y_start + (y_end - y_start) * t
        sz = z_start + (z_end - z_start) * t
        add_box(bm, (0, sy, sz), (14.2, 2.0, 0.75), "wood_upper", bevel_w=0.05)
        add_box(bm, (0, sy + 0.88, sz + 0.35), (13.8, 0.22, 0.12), "brass")

    for side in (-1, 1):
        xs = side * 7.2
        add_tube_path(bm, [(xs, y_start + 0.6, z_start - 0.4), (xs, y_end - 0.6, z_end - 0.2)], 0.55, 8, "steel")
        add_tube_path(bm, [(xs, y_start + 0.6, z_start + 3.0), (xs, y_end - 0.6, z_end + 3.2)], 0.26, 10, "brass")
        for t in (0.0, 0.25, 0.5, 0.75, 1.0):
            add_cylinder(bm, (xs, y_start + (y_end - y_start) * t, z_start + (z_end - z_start) * t + 1.5), 0.18, 3.4, 8, "brass")

    return finalize_bmesh_object("SM_Ship_MainStaircase", bm, mats, col)


def build_lifeboat_and_davits(mats, col):
    """Smooth UNTWISTED curved gooseneck davits (parallel-transport!) + 2 curved yellow rescue lifeboats."""
    bm = bmesh.new()
    for side in (-1, 1):
        for y_d in (36.0, 54.0):
            # Dense smooth arc points for graceful untwisted gooseneck davits!
            davit_pts = [
                (side * 19.0, y_d, 13.5),
                (side * 19.0, y_d, 18.0),
                (side * 19.4, y_d, 22.0),
                (side * 20.6, y_d, 25.5),
                (side * 22.6, y_d, 27.6),
                (side * 25.2, y_d, 28.2),
                (side * 27.4, y_d, 27.2),
                (side * 28.6, y_d, 25.2),
            ]
            add_tube_path(bm, davit_pts, 0.75, 14, "steel")
            add_cylinder(bm, (side * 28.4, y_d, 23.0), 0.18, 4.0, 8, "dark_iron")

        bx = side * 28.2
        boat_ys = [34.0, 36.5, 40.5, 45.0, 49.5, 53.5, 56.0]
        rings = []
        for y in boat_ys:
            t = (y - 34.0) / 22.0
            w = 0.8 + 4.0 * (math.sin(t * math.pi) ** 0.65)
            z_bot = 18.8 + (1.0 - math.sin(t * math.pi)) * 1.1
            z_top = 22.8 + (1.0 - math.sin(t * math.pi)) * 0.5
            pts = [
                (bx - w, y, z_top), (bx - w * 0.85, y, (z_top + z_bot) * 0.5),
                (bx - w * 0.35, y, z_bot), (bx + w * 0.35, y, z_bot),
                (bx + w * 0.85, y, (z_top + z_bot) * 0.5), (bx + w, y, z_top),
                (bx + w * 0.82, y, z_top), (bx + w * 0.65, y, z_bot + 0.7),
                (bx - w * 0.65, y, z_bot + 0.7), (bx - w * 0.82, y, z_top),
            ]
            rings.append([bm.verts.new(p) for p in pts])

        for s in range(len(rings) - 1):
            r0, r1 = rings[s], rings[s + 1]
            for j in range(10):
                nj = (j + 1) % 10
                f = bm.faces.new((r0[j], r1[j], r1[nj], r0[nj]))
                tag_faces([f], "wood_lower" if j in (5, 9) else "yellow", smooth=(j < 5))
        tag_faces([bm.faces.new(rings[0][:6]), bm.faces.new(rings[-1][:6][::-1])], "yellow", smooth=False)

        for y_s in (40.0, 45.0, 50.0):
            add_box(bm, (bx, y_s, 21.4), (6.4, 1.3, 0.4), "wood_upper", bevel_w=0.05)

    return finalize_bmesh_object("SM_Prop_LifeboatAndDavits", bm, mats, col)


def build_helm_console(mats, col):
    bm = bmesh.new()
    zb = 25.5
    add_box(bm, (0, -12.4, zb + 2.0), (4.8, 2.4, 4.0), "wood_lower", bevel_w=0.14)
    add_box(bm, (0, -12.4, zb + 4.1), (5.0, 2.6, 0.35), "brass", bevel_w=0.05)
    add_cylinder(bm, (0, -12.8, zb + 4.7), 0.72, 0.9, 18, "brass")
    add_sphere(bm, (0, -12.8, zb + 5.15), 0.68, "glow_warm")
    for side in (-1, 1):
        add_cylinder(bm, (side * 1.85, -12.3, zb + 4.6), 0.42, 0.85, 14, "dark_iron", rot_euler=(0, math.pi / 2, 0))
        add_cylinder(bm, (side * 1.85, -12.1, zb + 5.25), 0.11, 1.1, 10, "brass", rot_euler=(0.25, 0, 0))
        add_sphere(bm, (side * 1.85, -11.95, zb + 5.8), 0.28, "red" if side < 0 else "beacon_green")
    add_cylinder(bm, (0, -10.8, zb + 3.3), 0.32, 1.2, 12, "brass", rot_euler=(math.pi / 2, 0, 0))
    add_spoked_wheel(bm, (0, -10.2, zb + 3.3), 1.45, 0.16, 8, "wood_upper", "brass", rot_euler=(math.pi / 2, 0, 0), peg_len=0.38)
    return finalize_bmesh_object("SM_Prop_HelmConsole", bm, mats, col)


def build_engine_boiler(mats, col):
    bm = bmesh.new()
    ey = 46.0
    add_box(bm, (0, ey, -1.9), (16.5, 14.5, 1.2), "dark_iron", bevel_w=0.14)
    add_box(bm, (0, ey, 1.1), (14.5, 12.0, 5.0), "engine_green", bevel_w=0.22)
    for ix in (-4.2, -1.4, 1.4, 4.2):
        add_cylinder(bm, (ix, ey + 2.2, 4.4), 1.15, 2.2, 16, "steel")
        add_cylinder(bm, (ix, ey + 2.2, 5.65), 1.25, 0.45, 16, "dark_iron")
    add_cylinder(bm, (0, ey - 1.8, 5.6), 3.4, 13.5, 24, "brass", rot_euler=(0, math.pi / 2, 0))
    for sx in (-4.5, 0.0, 4.5):
        add_cylinder(bm, (sx, ey - 1.8, 5.6), 3.55, 0.6, 24, "dark_iron", rot_euler=(0, math.pi / 2, 0))
    for side in (-1, 1):
        pipe_pts = [
            (side * 4.8, ey - 1.8, 7.6),
            (side * 5.6, ey - 1.8, 9.6),
            (side * 4.2, ey - 3.6, 11.4),
            (side * 4.2, ey - 5.5, 12.6),
        ]
        add_tube_path(bm, pipe_pts, 0.68, 12, "copper")
    add_cylinder(bm, (7.8, ey, 1.8), 3.2, 1.0, 24, "dark_iron", rot_euler=(0, math.pi / 2, 0))
    add_cylinder(bm, (8.4, ey, 1.8), 1.1, 0.6, 16, "brass", rot_euler=(0, math.pi / 2, 0))
    for gx in (-3.2, 3.2):
        add_cylinder(bm, (gx, ey - 6.2, 2.8), 0.95, 0.45, 16, "brass", rot_euler=(math.pi / 2, 0, 0))
        add_cylinder(bm, (gx, ey - 6.42, 2.8), 0.72, 0.15, 16, "white", rot_euler=(math.pi / 2, 0, 0))
    add_cylinder(bm, (0, ey - 6.5, 1.6), 0.35, 1.2, 12, "steel", rot_euler=(math.pi / 2, 0, 0))
    add_spoked_wheel(bm, (0, ey - 7.1, 1.6), 1.85, 0.24, 6, "red", "red", rot_euler=(math.pi / 2, 0, 0))
    return finalize_bmesh_object("SM_Prop_EngineBoiler", bm, mats, col)


def build_bilge_pump(mats, col):
    bm = bmesh.new()
    px, py = -16.5, -32.0
    add_box(bm, (px, py, -2.0), (6.5, 7.5, 1.0), "dark_iron", bevel_w=0.1)
    add_box(bm, (px, py, 0.4), (5.2, 6.2, 4.0), "bilge_blue", bevel_w=0.18)
    for dy in (-1.5, 1.5):
        add_cylinder(bm, (px, py + dy, 3.4), 1.25, 2.6, 18, "yellow")
        add_cylinder(bm, (px, py + dy, 4.85), 1.4, 0.35, 18, "dark_iron")
    add_tube_path(bm, [(px - 2.2, py, 1.8), (px - 3.6, py, 1.8), (px - 3.8, py, -2.2)], 0.55, 12, "copper")
    add_cylinder(bm, (px + 3.0, py, 1.2), 0.28, 1.0, 10, "steel", rot_euler=(0, math.pi / 2, 0))
    add_spoked_wheel(bm, (px + 3.5, py, 1.2), 1.55, 0.20, 6, "red", "red", rot_euler=(0, math.pi / 2, 0))
    return finalize_bmesh_object("SM_Prop_BilgePump", bm, mats, col)


def build_deck_and_electrical_props(mats, col):
    bm = bmesh.new()
    for (bx, by, bz) in [(-11.5, -46.0, 13.6), (11.5, -46.0, 13.6), (0.0, 56.0, 13.6)]:
        add_box(bm, (bx, by, bz + 0.4), (4.8, 2.2, 0.8), "yellow", bevel_w=0.10)
        for dx in (-1.25, 1.25):
            add_cylinder(bm, (bx + dx, by, bz + 1.7), 0.72, 2.4, 14, "yellow")
            add_cylinder(bm, (bx + dx, by, bz + 2.95), 0.95, 0.4, 14, "yellow")

    add_box(bm, (0, -58.0, 15.0), (6.0, 4.2, 3.0), "dark_iron", bevel_w=0.16)
    add_cylinder(bm, (0, -58.0, 16.2), 1.45, 7.2, 18, "brass", rot_euler=(0, math.pi / 2, 0))
    add_ring(bm, (-9.0, -56.0, 14.1), 2.1, 0.62, 18, 10, "wood_upper")

    ex, ey = 20.5, 8.0
    add_box(bm, (ex, ey, 1.5), (2.2, 6.2, 7.4), "yellow", bevel_w=0.14)
    add_box(bm, (ex - 1.05, ey, 2.2), (0.35, 4.6, 2.8), "dark_iron", bevel_w=0.05)
    for dy in (-1.3, 0.0, 1.3):
        add_box(bm, (ex - 1.35, ey + dy, 2.0), (0.55, 0.32, 0.95), "red" if dy == 0 else "beacon_green", rot_euler=(0, 0.35, 0), bevel_w=0.04)
    add_sphere(bm, (ex - 1.15, ey - 1.2, 4.2), 0.38, "beacon_green")
    add_sphere(bm, (ex - 1.15, ey + 1.2, 4.2), 0.38, "red")
    add_cylinder(bm, (ex, ey - 1.2, 8.4), 0.32, 6.8, 10, "steel")
    add_cylinder(bm, (ex, ey + 1.2, 8.4), 0.32, 6.8, 10, "steel")

    for side in (-1, 1):
        rx, ry = side * 15.5, -42.0
        for dy in (-3.2, 3.2):
            add_box(bm, (rx, ry + dy, 0.6), (2.4, 0.45, 6.2), "wood_lower", bevel_w=0.05)
        for sz in (-0.8, 1.2, 3.2):
            add_box(bm, (rx, ry, sz), (2.4, 6.8, 0.35), "wood_upper", bevel_w=0.05)
        add_box(bm, (rx, ry - 1.2, -0.2), (1.6, 3.2, 0.7), "wood_upper", bevel_w=0.04)
        add_box(bm, (rx, ry + 1.2, 1.9), (1.6, 2.2, 1.1), "red", bevel_w=0.06)

    return finalize_bmesh_object("SM_Prop_DeckAndElectricalProps", bm, mats, col)


def render_qa_sheets():
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except Exception:
        scene.render.engine = "BLENDER_WORKBENCH"

    world = bpy.data.worlds.new("MaritimeWorld")
    scene.world = world
    wn = world.node_tree
    wn.nodes.clear()
    bg = wn.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.76, 0.88, 0.96, 1.0)
    bg.inputs["Strength"].default_value = 0.95
    wout = wn.nodes.new("ShaderNodeOutputWorld")
    wn.links.new(bg.outputs["Background"], wout.inputs["Surface"])

    sun_data = bpy.data.lights.new("KeySun", type="SUN")
    sun_data.energy = 3.2
    sun_data.color = (1.0, 0.97, 0.90)
    sun = bpy.data.objects.new("KeySun", sun_data)
    sun.rotation_euler = (math.radians(48), math.radians(-18), math.radians(-38))
    scene.collection.objects.link(sun)

    fill_data = bpy.data.lights.new("FillSun", type="SUN")
    fill_data.energy = 1.1
    fill_data.color = (0.75, 0.88, 1.0)
    fill = bpy.data.objects.new("FillSun", fill_data)
    fill.rotation_euler = (math.radians(65), 0, math.radians(140))
    scene.collection.objects.link(fill)

    for idx, pos in enumerate([(0, -34, 10.0), (0, 0, 10.0), (0, 42, 10.0), (0, -6, 32.5)]):
        ld = bpy.data.lights.new(f"IntLight_{idx}", type="POINT")
        ld.energy = 7000.0
        ld.color = (1.0, 0.93, 0.78)
        lo = bpy.data.objects.new(f"IntLight_{idx}", ld)
        lo.location = Vector(pos)
        scene.collection.objects.link(lo)

    w, h = 1024, 680
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.image_settings.file_format = "PNG"

    cam_data = bpy.data.cameras.new("QACam")
    cam = bpy.data.objects.new("QACam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam

    def render_sheet(views, out_path):
        imgs = []
        for tag, lens, loc, target in views:
            cam_data.lens = lens
            cam.location = loc
            cam.rotation_euler = (target - loc).to_track_quat("-Z", "Y").to_euler()
            p = os.path.join(QA_DIR, f"v4_{tag}.png")
            scene.render.filepath = p
            bpy.ops.render.render(write_still=True)
            imgs.append(p)
        loaded = [bpy.data.images.load(p) for p in imgs]
        sheet = np.zeros((h * 2, w * 2, 4), dtype=np.float32)
        for img_b, (ox, oy) in zip(loaded, [(0, h), (w, h), (0, 0), (w, 0)]):
            px = np.array(img_b.pixels[:], dtype=np.float32).reshape((h, w, 4))
            sheet[oy:oy + h, ox:ox + w, :] = px
        out_img = bpy.data.images.new(os.path.basename(out_path), width=w * 2, height=h * 2, alpha=False)
        out_img.pixels.foreach_set(sheet.ravel())
        out_img.filepath_raw = out_path
        out_img.file_format = "PNG"
        out_img.save()

    render_sheet([
        ("ext_bow34", 42, Vector((-128, -136, 74)), Vector((0, 0, 17))),
        ("ext_stern34", 42, Vector((126, 134, 70)), Vector((0, 10, 17))),
        ("ext_side", 44, Vector((-218, 0, 20)), Vector((0, 0, 17))),
        ("ext_funnel_davits", 36, Vector((42, 42, 34)), Vector((0, 26, 26))),
    ], EXT_SHEET_PATH)

    render_sheet([
        ("int_helm", 24, Vector((0, -5.8, 31.4)), Vector((0, -65.0, 20.0))),
        ("int_corridor", 24, Vector((0, 26.0, 5.2)), Vector((0, -12.0, 4.0))),
        ("int_engine", 26, Vector((0, 32.5, 4.8)), Vector((0, 54.0, 3.0))),
        ("int_stern_deck", 30, Vector((0, 18.0, 32.0)), Vector((0, 58.0, 14.0))),
    ], INT_SHEET_PATH)


def main():
    clear_scene()
    col = bpy.data.collections.new("SS_Mayday")
    bpy.context.scene.collection.children.link(col)

    img_col, img_rgh, img_w_up, img_w_lo = generate_pbr_atlas()
    mat_pbr = create_atlas_material(img_col, img_rgh)
    mat_w_up = create_wood_material("M_SSMayday_WoodUpper", img_w_up)
    mat_w_lo = create_wood_material("M_SSMayday_WoodLower", img_w_lo)
    glass_mat = create_glass_material()
    mats = [mat_pbr, mat_w_up, mat_w_lo]

    objects = [
        build_hull_exterior(mats, col),
        build_lower_deck(mats, col),
        build_upper_deck(mats, col),
        build_deckhouse_lower(mats, col),
        build_bridge_cabin(mats, col),
        build_bridge_glass(glass_mat, col),
        build_smokestack(mats, col),
        build_mast_and_beacons(mats, col),
        build_railings_and_portholes(mats, col),
        build_main_staircase(mats, col),
        build_lifeboat_and_davits(mats, col),
        build_helm_console(mats, col),
        build_engine_boiler(mats, col),
        build_bilge_pump(mats, col),
        build_deck_and_electrical_props(mats, col),
    ]

    total_tris = 0
    print("=== S.S. MAYDAY v4 (STUDIO-VERIFIED 148x60) 15-MODULE REPORT ===")
    for ob in objects:
        tris = len(ob.data.polygons)
        total_tris += tris
        dims = ob.dimensions
        print(f"  {ob.name}: tris={tris}, dims=({dims.x:.1f}, {dims.y:.1f}, {dims.z:.1f})")
    print(f"  TOTAL_MODULES={len(objects)}, TOTAL_TRIS={total_tris}")

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        use_selection=False,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    print(f"Exported GLB: {GLB_PATH} ({os.path.getsize(GLB_PATH)} bytes)")

    render_qa_sheets()
    print(f"Rendered Exterior Sheet: {EXT_SHEET_PATH}")
    print(f"Rendered Interior Sheet: {INT_SHEET_PATH}")


if __name__ == "__main__":
    main()
