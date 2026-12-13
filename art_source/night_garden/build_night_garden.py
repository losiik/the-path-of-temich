"""Build the night garden model with Blender in background mode.

Run blender --background --factory-startup --python build_night_garden.py.
The model uses Blender's X/right, Y/depth, Z/up axes.
"""

import math
import random
import struct
import tempfile
import zlib
from functools import lru_cache
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "assets" / "minigames" / "night_garden.glb"
RNG = random.Random(73142)
TAU = math.tau


@lru_cache(maxsize=256)
def linear_channel(channel):
    value = channel / 255.0
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def color(rgb):
    return tuple(linear_channel(min(255, max(0, round(c)))) for c in rgb) + (1.0,)


def tint(rgb, brightness):
    return tuple(c * brightness for c in rgb)


def material(name, rgb, roughness=0.82, metallic=0.0, emission=None, two_sided=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = not two_sided
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color(rgb)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = color(emission)
        bsdf.inputs["Emission Strength"].default_value = 1.0
    mat.diffuse_color = color(rgb)
    return mat


def write_rgb_png(path, pixels):
    height, width, _ = pixels.shape

    def chunk(name, data):
        body = name + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    scanlines = b"".join(b"\x00" + row.tobytes() for row in pixels)
    path.write_bytes(
        b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(scanlines, 7)) + chunk(b"IEND", b"")
    )


def timber_material(folder, name, palette):
    tex_size = 512
    seed = np.random.default_rng(8149)
    y, x = np.indices((tex_size, tex_size), dtype=np.float32) / tex_size
    grain = np.zeros_like(x)
    for band, amplitude in ((21, 12), (43, 9), (83, 6), (137, 4), (203, 2)):
        ridge = y + 0.007 * np.sin(TAU * x) + 0.003 * np.sin(TAU * (3 * x + 2 * y))
        phase = seed.uniform(0, TAU)
        grain += amplitude * np.sin(TAU * (band * ridge + (band % 4) * x) + phase)
    grain += 9 * np.sin(TAU * (5 * y + x)) + 6 * np.sin(TAU * (2 * y - 2 * x))
    for center_x, center_y in ((0.24, 0.27), (0.78, 0.66), (0.57, 0.93)):
        dx = ((x - center_x + 0.5) % 1.0 - 0.5) * 2.0
        dy = ((y - center_y + 0.5) % 1.0 - 0.5) * 5.2
        radius = np.sqrt(dx * dx + dy * dy)
        grain -= 19 * np.exp(-radius * 8) * (1.0 + 0.63 * np.cos(radius * 125))
    grain += seed.normal(0.0, 2.4, grain.shape)
    pixels = np.array(palette) + grain[:, :, None] * np.array([1.0, .86, .65])
    path = folder / f"{name}.png"
    write_rgb_png(path, np.uint8(np.clip(pixels, 0, 255)))
    mat = material(name, palette)
    set_albedo_map(mat, path)
    return mat


def set_albedo_map(mat, path):
    image = bpy.data.images.load(str(path))
    image.pack()
    image_node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    image_node.image = image
    mat.node_tree.links.new(image_node.outputs["Color"], mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])


def lawn_texture(folder):
    seed = np.random.default_rng(8143)
    y, x = np.indices((384, 384), dtype=np.float32) / 384
    pattern = .78 + seed.normal(0.0, .051, x.shape)
    for columns, rows, strength in ((7, 9, .063), (23, 18, .049), (109, 72, .042), (147, 124, .040)):
        phase = seed.uniform(0, TAU)
        patch = np.sin(TAU * (columns * x + rows * y) + 1.9 * np.sin(TAU * (x * 3 - y * 9)) + phase)
        pattern += patch * strength
    pixel = np.uint8(np.clip(pattern * 255, 0, 255))
    path = folder / "LawnDetail.png"
    write_rgb_png(path, np.repeat(pixel[:, :, None], 3, axis=2))
    return path


class MeshBatch:
    def __init__(self, name, mat, vertex_colors=False, uv=False):
        self.name = name
        self.mat = mat
        self.vertex_colors = vertex_colors
        self.uv_enabled = uv
        self.vertices = []
        self.faces = []
        self.colors = []
        self.uv = []
        self.smooth = []

    def add(self, vertices, faces, rgb=None, uv=None, smooth=False):
        start = len(self.vertices)
        self.vertices.extend(tuple(vertex) for vertex in vertices)
        self.faces.extend(tuple(start + index for index in face) for face in faces)
        self.smooth.extend([smooth] * len(faces))
        if self.vertex_colors:
            if rgb is None:
                raise ValueError(f"{self.name} needs a color")
            self.colors.extend([color(rgb)] * len(vertices))
        if self.uv_enabled:
            self.uv.extend(uv if uv is not None else [(0.0, 0.0)] * len(vertices))

    def finish(self):
        if not self.faces:
            return
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.polygons.foreach_set("use_smooth", self.smooth)
        mesh.materials.append(self.mat)
        if self.vertex_colors:
            layer = mesh.color_attributes.new(name="Tint", type="FLOAT_COLOR", domain="POINT")
            layer.data.foreach_set("color", np.asarray(self.colors, dtype=np.float32).ravel())
            mesh.color_attributes.active_color = layer
        if self.uv_enabled:
            uv_layer = mesh.uv_layers.new(name="Grain")
            loop_coords = [self.uv[loop.vertex_index] for loop in mesh.loops]
            uv_layer.data.foreach_set("uv", np.asarray(loop_coords, dtype=np.float32).ravel())
        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        print(f"{self.name}: {len(self.vertices):,} vertices", flush=True)


def block(batch, center, size, rgb=None):
    x, y, z = center
    sx, sy, sz = [value * 0.5 for value in size]
    points = [
        (x-sx, y-sy, z-sz), (x+sx, y-sy, z-sz), (x+sx, y+sy, z-sz), (x-sx, y+sy, z-sz),
        (x-sx, y-sy, z+sz), (x+sx, y-sy, z+sz), (x+sx, y+sy, z+sz), (x-sx, y+sy, z+sz),
    ]
    batch.add(points, [(3,2,1,0), (4,5,6,7), (0,1,5,4), (1,2,6,5), (2,3,7,6), (3,0,4,7)], rgb,
              uv=[(0, 0), (1, 0), (0, 1), (1, 1), (0, 0.4), (1, 0.4), (0, 1.4), (1, 1.4)])


def tube(batch, points, radii, sides, rgb=None, grain_phase=0.0, bark=0.0):
    points = [Vector(point) for point in points]
    vertices, uv, faces = [], [], []
    accumulated = 0.0
    ring_width = sides + 1
    bumps = [1.0 + RNG.uniform(-bark, bark) for _ in range(sides)]
    for ring, point in enumerate(points):
        if ring:
            accumulated += (point - points[ring - 1]).length
        axis = (points[min(ring + 1, len(points) - 1)] - points[max(ring - 1, 0)]).normalized()
        guide = Vector((0, 1, 0)) if abs(axis.y) < .96 else Vector((1, 0, 0))
        first = axis.cross(guide).normalized()
        second = axis.cross(first)
        for side in range(ring_width):
            angle = TAU * side / sides
            offset = first * math.cos(angle) + second * math.sin(angle)
            vertices.append(point + offset * radii[ring] * bumps[side % sides])
            uv.append((accumulated * .74 + grain_phase, side / sides + grain_phase))
    for ring in range(len(points) - 1):
        for side in range(sides):
            a = ring * ring_width + side
            faces.append((a, a + 1, a + ring_width + 1, a + ring_width))
    faces.append(tuple(reversed(range(sides))))
    faces.append(tuple((len(points) - 1) * ring_width + side for side in range(sides)))
    batch.add(vertices, faces, rgb, uv, smooth=True)


def make_window(x, batches):
    trim, glass, recess, inner = (batches[key] for key in ("Trim", "WindowLight", "WindowRecess", "Interior"))
    z = 1.66
    block(recess, (x, 4.65, z), (1.57, .33, 1.30))
    for column in (-1, 1):
        left = x + column * .372
        for strip in range(10):
            offset = (strip - 4.5) * .068
            glow_strength = .82 + .18 * math.cos(offset * 6) + RNG.uniform(-.035, .035)
            block(glass, (left + offset, 4.47, z), (.067, .015, 1.05), tint((235, 159, 75), glow_strength))
        block(trim, (left, 4.19, z + .18), (.70, .062, .037))
        for stem in range(11):
            axis = left + RNG.uniform(-.24, .24)
            height = RNG.uniform(.11, .38)
            tilt = RNG.uniform(-.1, .1)
            tube(inner, [(left - .09, 4.35, z - .49), (axis, 4.35, z - .49 + height)], [.008, .003], 4)
            inner.add([
                (axis-.028, 4.34, z-.49+height*.68),
                (axis+.029, 4.34, z-.49+height*.78),
                (axis+tilt, 4.34, z-.49+height),
            ], [(0, 1, 2)])
        block(inner, (left - .09, 4.34, z - .45), (.13, .08, .125))
    for dx in (-.77, 0.0, .77):
        block(trim, (x + dx, 4.15, z), (.105 if dx else .075, .13, 1.31))
    for dz in (-.63, .63):
        block(trim, (x, 4.13, z + dz), (1.68, .15, .108))
    block(trim, (x, 4.07, z - .68), (1.80, .30, .073))


def make_cabin(batches):
    timber, trim, roof = (batches[key] for key in ("Timber", "Trim", "Roof"))
    stone = batches["Foundation"]
    front, back = 4.30, 8.92
    left, right = -10.73, -1.74
    windows = (-7.92, -3.12)
    for row in range(3):
        for column in range(22):
            width = .43
            x = left + (column + .5 * (row % 2)) * width
            block(stone, (x, front + .15, .08 + row * .11), (width - .011, .36, .101),
                  tint((72, 66, 63), RNG.uniform(.7, 1.2)))
    for row in range(15):
        z = .44 + .184 * row
        radius = RNG.uniform(.105, .122)
        intervals = [(left, right)]
        if 1.02 < z < 2.29:
            intervals = [(left, windows[0] - .70), (windows[0] + .70, windows[1] - .70), (windows[1] + .70, right)]
        for start, end in intervals:
            tube(timber, [(start, front, z), (end, front, z)], [radius, radius], 14, grain_phase=RNG.random(), bark=.07)
        tube(timber, [(right - .055, front - .17 - .11 * (row % 2), z), (right - .055, back, z)],
             [radius, radius], 12, grain_phase=RNG.random(), bark=.05)
        tube(timber, [(left, back, z), (right, back, z)], [radius, radius], 10, grain_phase=RNG.random())
        tube(timber, [(left, front, z), (left, back, z)], [radius, radius], 10, grain_phase=RNG.random())
    for x in windows:
        make_window(x, batches)

    ridge_y, eave, roof_peak = 6.63, 3.08, 4.66
    for x in (left - .06, right + .06):
        timber.add([(x, front, eave), (x, ridge_y, roof_peak), (x, back, eave)], [(0, 1, 2)],
                   uv=[(0, 0), (2, 1), (4, 0)])
    for side in (-1, 1):
        eave_y = ridge_y + side * 2.80
        start, end = left - .47, right + .46
        roof.add([(start, eave_y, eave), (end, eave_y, eave), (end, ridge_y, roof_peak), (start, ridge_y, roof_peak)],
                 [(0, 1, 2, 3) if side < 0 else (3, 2, 1, 0)], (43, 60, 74))
        for row in range(14):
            a, b = row / 14, min(1.0, (row + 1.38) / 14)
            y0, y1 = eave_y + (ridge_y - eave_y) * a, eave_y + (ridge_y - eave_y) * b
            z0, z1 = eave + (roof_peak - eave) * a + .031, eave + (roof_peak - eave) * b + .017
            width = .45
            for col in range(24):
                x0 = max(start, start + (col - .5 * (row % 2)) * width)
                x1 = min(end, start + (col + 1 - .5 * (row % 2)) * width - .012)
                if x0 + .03 >= x1:
                    continue
                palette = tint((71, 84, 99), RNG.uniform(.70, 1.14))
                roof.add([(x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)],
                         [(0, 1, 2, 3) if side < 0 else (3, 2, 1, 0)], palette)
                roof.add([(x0, y0, z0-.030), (x1, y0, z0-.030), (x1, y0, z0), (x0, y0, z0)],
                         [(0, 1, 2, 3)], tint(palette, .57))
        tube(trim, [(start, eave_y, eave), (end, eave_y, eave)], [.072, .072], 6)
    tube(roof, [(left-.5, ridge_y, roof_peak+.021), (right+.5, ridge_y, roof_peak+.021)], [.069, .069], 10, (77, 88, 98))
    make_gable(timber, trim, roof)

    porch_left, porch_right = -1.70, .34
    for plank in range(12):
        block(trim, (-.68, 3.27 + plank * .23, .55), (2.04, .219, .087))
    for step in range(4):
        y = 2.51 + .22 * step
        height = .134 * (step + 1)
        block(trim, (-.67, y, height * .5), (1.88, .244, height))
        block(batches["WarmWood"], (-.67, y - .018, height), (1.94, .245, .039))
    for x in (porch_left, porch_right):
        for y in (3.17, 5.91):
            block(batches["WarmWood"], (x, y, 1.80), (.149, .151, 2.45))
            block(trim, (x, y, .63), (.212, .216, .17))
        tube(batches["WarmWood"], [(x, 3.15, 2.96), (x, 3.81, 3.26)], [.077, .077], 4)
    for strip in range(13):
        y = 2.97 + strip * .244
        z = 3.19 + (y - 2.97) * .155
        block(batches["WarmWood"], (-.68, y, z), (2.36, .252, .077))
        roof.add([(-1.92,y-.12,z+.075), (.57,y-.12,z+.075), (.57,y+.13,z+.113), (-1.92,y+.13,z+.113)],
                 [(0,1,2,3)], tint((61, 75, 90), RNG.uniform(.83, 1.06)))
    block(trim, (-.69, 2.92, 3.15), (2.53, .14, .16))
    block(batches["WarmWood"], (-.68, 3.10, 3.02), (2.20, .12, .13))
    block(batches["Lamp"], (-1.60, 3.30, 2.38), (.105, .132, .19))
    for top_z in (2.26, 2.50):
        block(batches["Interior"], (-1.60, 3.30, top_z), (.15, .165, .042))


def make_gable(timber, trim, roof):
    ridge = Vector((-5.86, 4.10, 5.02))
    rear = ridge + Vector((0, 3.35, 0))
    eaves = [Vector((-8.42, 4.12, 3.26)), Vector((-3.30, 4.12, 3.26))]
    timber.add([eaves[0], eaves[1], ridge], [(0, 1, 2)], uv=[(0, 0), (3, 0), (1.5, 1.7)])
    tube(trim, [eaves[0], ridge, eaves[1]], [.047, .047, .047], 6)
    for side, eave in enumerate(eaves):
        rear_eave = eave + (rear - ridge)
        for row in range(10):
            low, high = row / 10, min(1.0, (row + 1.29) / 10)
            for col in range(10):
                front, back = col / 10, (col + .971) / 10
                lift = Vector((0, 0, .065 - row * .0014))
                corners = [
                    eave.lerp(ridge, low).lerp(rear_eave.lerp(rear, low), front) + lift,
                    eave.lerp(ridge, high).lerp(rear_eave.lerp(rear, high), front) + lift,
                    eave.lerp(ridge, high).lerp(rear_eave.lerp(rear, high), back) + lift,
                    eave.lerp(ridge, low).lerp(rear_eave.lerp(rear, low), back) + lift,
                ]
                roof.add(corners, [(0, 1, 2, 3) if side == 0 else (3, 2, 1, 0)],
                         tint((71, 84, 99), RNG.uniform(.74, 1.13)))
    tube(roof, [ridge + Vector((0, -.05, .06)), rear + Vector((0, 0, .06))],
         [.063, .063], 9, (75, 88, 101))


def ground_height(x, y):
    distance_from_lane = max(abs(y + 1.2) - 0.6, 0.0)
    hill = min(distance_from_lane / 3.7, 1.0)
    return hill * (.085 * math.sin(x * .72 + y * .21) + .053 * math.sin(y * .72 - x * .49))


def path_weight(x, y):
    if not -.65 < y < 3.04:
        return 0.0
    center = -.68 + .46 * math.sin((3.0 - y) * .73)
    width = max(.26, .79 - .18 * (3.0 - y))
    edge = width - abs(x - center) + .12 * math.sin(y * 19 + x * 21)
    return min(1.0, max(0.0, edge * 5.0)) * min(1.0, (y + .65) * 2.0)


def make_ground(batches):
    ground, grass, flowers = (batches[key] for key in ("Ground", "Grass", "Flowers"))
    nx, ny = 147, 181
    for row in range(ny):
        y = -13.0 + row * .215
        for col in range(nx):
            x = -15.70 + col * .215
            ground.vertices.append((x, y, ground_height(x, y)))
            ground.uv.append((x * .88, y * .88))
            path = path_weight(x, y)
            patch = .86 + .15 * math.sin(x * .69 + y * 1.14) * math.cos(y * .82) + RNG.random() * .24
            turf = tint((54, 80, 57), patch)
            earth = tint((84, 74, 60), .79 + RNG.random() * .44)
            ground.colors.append(color(tuple(a * (1.0 - path) + b * path for a, b in zip(turf, earth))))
    for row in range(ny - 1):
        for col in range(nx - 1):
            a = row * nx + col
            ground.faces.append((a, a + 1, a + nx + 1, a + nx))
            ground.smooth.append(True)

    for _ in range(23600):
        x, y = RNG.uniform(-12.2, 12.2), RNG.uniform(-9.8, 12.5)
        if (-10.9 < x < -1.71 and 4.05 < y < 9.0) or (-1.69 < x < .33 and 2.48 < y < 6.1):
            continue
        if RNG.random() < path_weight(x, y) * .94:
            continue
        z = ground_height(x, y) - .011
        bright = .85 + RNG.random() * .30 + .16 * math.sin(x * 1.77 + y * 1.19)
        lane = abs(y + 1.2) < .65 and abs(x) < 5.3
        for blade in range(3):
            angle = RNG.random() * TAU
            dx, dy = math.cos(angle), math.sin(angle)
            height = RNG.uniform(.045, .115) if lane else RNG.uniform(.052, .183)
            width = RNG.uniform(.006, .018)
            sx, sy = RNG.uniform(-.085, .085), RNG.uniform(-.087, .087)
            lean = RNG.uniform(.024, .106)
            phi, psi = x + sx, y + sy
            points = [
                (phi - dy * width, psi + dx * width, z),
                (phi + dy * width, psi - dx * width, z),
                (phi + dx * lean * .36 + dy * width * .54, psi + dy * lean * .36 - dx * width * .54, z + height * .64),
                (phi + dx * lean, psi + dy * lean, z + height),
                (phi + dx * lean * .36 - dy * width * .54, psi + dy * lean * .36 + dx * width * .54, z + height * .64),
            ]
            grass.add(points, [(0, 1, 2, 4), (4, 2, 3)],
                      tint(RNG.choice([(65, 98, 68), (46, 83, 57), (84, 109, 66), (53, 91, 62)]), bright),
                      smooth=True)

    for cluster_x, cluster_y, count, bloom in [
        (-5.85, -3.79, 205, (202, 207, 183)),
        (-7.95, 2.86, 122, (216, 145, 153)),
        (-.05, 2.23, 55, (210, 218, 198)),
        (5.18, -.35, 40, (199, 205, 178)),
    ]:
        for _ in range(count):
            x, y = cluster_x + RNG.gauss(0, .83), cluster_y + RNG.gauss(0, .43)
            ground_z = ground_height(x, y)
            size = RNG.uniform(.015, .040)
            z = ground_z + RNG.uniform(.047, .13)
            angle = RNG.uniform(0, TAU)
            points = [(x, y, z + .008)]
            for petal in range(10):
                a = angle + petal * TAU / 10
                r = size if petal % 2 == 0 else .44 * size
                points.append((x+math.cos(a)*r, y+math.sin(a)*r, z + math.sin(a)*.009))
            flowers.add(points, [(0, 1+i, 1+(i+1)%10) for i in range(10)], tint(bloom, RNG.uniform(.80, 1.10)))


def leaf(batch, center, length, width, angle, elevation, rgb):
    x, y, z = center
    dx, dy = math.cos(angle) * length, math.sin(angle) * length
    ux, uy = -math.sin(angle) * width, math.cos(angle) * width
    batch.add([
        (x - dx * .5, y - dy * .5, z - elevation * .5),
        (x + ux * .5, y + uy * .5, z - width * .28),
        (x, y, z + width * .20),
        (x - ux * .5, y - uy * .5, z + width * .13),
        (x + dx * .5, y + dy * .5, z + elevation * .5),
    ], [(0, 1, 2), (0, 2, 3), (2, 1, 4), (2, 4, 3)], rgb, smooth=True)


def cypress(foliage, bark, center, height, radius):
    x, y, z = center
    tube(bark, [(x, y, z), (x, y, z + height * .91)], [.085, .029], 7, (93, 79, 65), bark=.19)
    inner_radii = [.54, .69, .69, .63, .51, .38, .22, .028]
    inner_heights = [.04, .13, .26, .40, .55, .70, .83, .96]
    tube(foliage, [(x + fraction * .09, y, z + height * fraction) for fraction in inner_heights],
         [radius * fraction for fraction in inner_radii], 12, (36, 64, 46), bark=.22)
    palette = [(42, 84, 60), (54, 98, 67), (69, 113, 78), (37, 67, 51), (58, 103, 74)]
    for _ in range(round(4050 * height / 3.6)):
        t = RNG.uniform(.038, 1.0)
        angle = RNG.random() * TAU
        taper = math.sin(math.pi * (.09 + .91 * t)) ** .63
        fine = .92 + .16 * math.sin(angle * 9 + t * 71) + RNG.random() * .11
        distance = radius * taper * fine * RNG.uniform(.61, 1.08)
        z0 = z + height * t
        size = RNG.uniform(.047, .173) * (1.0 - t * .37)
        point = (x + math.cos(angle) * distance + t * .09, y + math.sin(angle) * distance, z0)
        leaf(foliage, point, size, size * RNG.uniform(.49,.81), angle + RNG.uniform(-.9,.9), size * .51,
             tint(RNG.choice(palette), RNG.uniform(.80, 1.12)))


def broadleaf_cluster(batch, center, radii, count, palette, leaf_size, rng=RNG):
    x, y, z = center
    sx, sy, sz = radii
    for _ in range(count):
        h = rng.uniform(-1.0, 1.0)
        angle = rng.random() * TAU
        r = math.sqrt(1 - h * h) * rng.uniform(.46, 1.12)
        corrugation = .91 + .14 * math.sin(angle * 6 + h * 8)
        point = (x + sx * math.cos(angle) * r * corrugation, y + sy * math.sin(angle) * r, z + sz * h)
        length = leaf_size * rng.uniform(.59, 1.47)
        leaf(batch, point, length, length * rng.uniform(.40, .78), angle + rng.uniform(-1.5, 1.5),
             length * rng.uniform(-.6,.65), tint(rng.choice(palette), rng.uniform(.70, 1.05)))


def foliage_mass(batch, center, radii, heading, palette, rng):
    profile = [(-.93, .12), (-.70, .62), (-.37, .88), (.01, 1.0), (.42, .83), (.78, .54), (.98, .10)]
    sides = 17
    phase = rng.uniform(0, TAU)
    points = []
    faces = []
    along = Vector((math.cos(heading), math.sin(heading), 0.0))
    across = Vector((-along.y, along.x, 0.0))
    for level, (height, radius) in enumerate(profile):
        for side in range(sides):
            angle = TAU * side / sides + level * .123
            edge = radius * (1.0 + .16 * math.sin(5 * angle + phase) + rng.uniform(-.13, .12))
            point = Vector(center)
            point += along * (radii[0] * math.cos(angle) * edge)
            point += across * (radii[1] * math.sin(angle) * edge)
            point.z += radii[2] * (height + rng.uniform(-.11, .13))
            points.append(point)
    for level in range(len(profile) - 1):
        for side in range(sides):
            a = level * sides + side
            b = level * sides + (side + 1) % sides
            faces.extend([(a, b, b + sides), (a, b + sides, a + sides)])
    faces.extend([tuple(reversed(range(sides))), tuple(range(len(points) - sides, len(points)))])
    start = len(batch.colors)
    batch.add(points, faces, palette[0], smooth=True)
    for level in range(len(profile)):
        for side in range(sides):
            shade = rng.uniform(.83, 1.06) + level * .025
            batch.colors[start + level * sides + side] = color(tint(rng.choice(palette), shade))


def make_pine_crown(crown, needles):
    rng = random.Random(73146)
    # Leave breaks between the boughs so the crown still has a pine silhouette.
    tiers = [
        ((.09, 2.19, 3.64), 2.93, 1.23),
        ((4.51, 1.64, 3.96), -.04, 1.14),
        ((-.82, 1.00, 4.32), 3.41, 1.38),
        ((4.73, 2.73, 4.66), .40, 1.34),
        ((-.76, 2.63, 5.18), 2.88, 1.52),
        ((4.57, .56, 5.69), 5.86, 1.34),
        ((.57, 2.10, 5.96), 3.06, 1.42),
        ((2.54, 2.22, 6.46), .32, 1.02),
    ]
    dark_needles = [(33, 65, 53), (40, 79, 60), (45, 87, 67), (39, 73, 65)]
    tips = [(47, 86, 65), (55, 96, 75), (59, 107, 86), (39, 74, 64)]
    for center, heading, scale in tiers:
        along = Vector((math.cos(heading), math.sin(heading), 0))
        across = Vector((-along.y, along.x, 0))
        for distance, sideways, radius, width, lift in [
            (-.63, -.13, .88, .47, -.08),
            (.06, .23, .95, .63, -.015),
            (.56, -.32, .91, .54, .12),
            (1.08, .02, .67, .46, .09),
        ]:
            pos = Vector(center) + (along * distance + across * sideways) * scale
            pos.z += lift * scale
            radii = (radius * scale, width * scale, rng.uniform(.21, .29) * scale)
            for cluster in range(7):
                angle = cluster * TAU / 7 + rng.uniform(-.21, .21)
                tuft = pos + along * (radii[0] * math.cos(angle) * .55)
                tuft += across * (radii[1] * math.sin(angle) * .55)
                tuft.z += radii[2] * rng.uniform(-.52, .33)
                core = (radii[0] * rng.uniform(.30, .41), radii[1] * rng.uniform(.35, .50),
                        radii[2] * rng.uniform(.59, .87))
                foliage_mass(crown, tuft, core, heading + rng.uniform(-.5, .5), dark_needles, rng)
            for _ in range(1110):
                angle = rng.uniform(0, TAU)
                height = rng.uniform(-1.0, 1.0)
                spread = math.sqrt(1.0 - height * height) * rng.uniform(.73, 1.13)
                needle = pos + along * (radii[0] * math.cos(angle) * spread)
                needle += across * (radii[1] * math.sin(angle) * spread)
                needle.z += radii[2] * height
                size = rng.uniform(.134, .31)
                leaf(needles, needle, size, size * rng.uniform(.095, .17), heading + angle + rng.uniform(-.64, .64),
                     rng.uniform(-.95, .80) * size, rng.choice(tips))


def make_far_garden(batches):
    rng = random.Random(73155)
    far_ground, hedge = (batches[key] for key in ("FarGround", "FarHedge"))
    # The outer lawn runs under the hedge beyond the right edge of the camera.
    for row in range(25):
        y = 8.0 + row * .96
        for col in range(14):
            x = 12.35 + col * .96
            far_ground.vertices.append((x, y, ground_height(x, y) - .055))
            far_ground.uv.append((x * .88, y * .88))
            far_ground.colors.append(color(tint((43, 69, 53), rng.uniform(.78, 1.02))))
    for row in range(24):
        for col in range(13):
            a = row * 14 + col
            far_ground.faces.append((a, a + 1, a + 15, a + 14))
            far_ground.smooth.append(True)

    shade = [(26, 50, 45), (34, 61, 53), (40, 67, 55), (32, 59, 52)]
    edges = [(35, 67, 56), (40, 72, 59), (46, 80, 66), (37, 65, 55)]
    for x, y, height, width in [
        (5.76, 11.6, 1.26, 1.7), (8.25, 12.34, 1.92, 1.57), (10.61, 13.7, 1.43, 1.82),
        (13.19, 14.4, 1.65, 1.64), (15.64, 15.58, 1.78, 1.75), (18.6, 16.4, 1.55, 1.82),
        (21.00, 17.23, 1.52, 1.7), (9.30, 17.05, 2.34, 1.85), (12.27, 18.29, 2.77, 1.91),
        (15.03, 19.9, 2.60, 2.03), (17.85, 20.75, 2.29, 1.76), (20.71, 22.67, 2.58, 2.18),
        (8.66, 8.67, 1.12, 1.33), (10.67, 8.94, 1.42, 1.52), (12.49, 9.77, 1.48, 1.52),
        (14.63, 9.64, 1.22, 1.71),
    ]:
        for clump in range(3):
            center = (
                x + (clump - 1) * width * .51,
                y + rng.uniform(-.32, .38),
                height * rng.uniform(.43, .55),
            )
            size = (width * rng.uniform(.59, .82), width * .56, height * rng.uniform(.43, .56))
            foliage_mass(hedge, center, size, rng.uniform(-.45, .45), shade, rng)
            broadleaf_cluster(hedge, center, tuple(axis * 1.06 for axis in size), 210, edges, .20, rng)


def make_vegetation(batches):
    foliage, bark, needles = (batches[key] for key in ("Broadleaf", "Bark", "PineNeedles"))
    for x, y, height, radius in [
        (-7.08, 2.77, 3.08, .63),
        (-5.68, 2.94, 4.27, .73),
        (-4.17, 3.01, 3.91, .77),
    ]:
        cypress(foliage, bark, (x, y, ground_height(x, y)), height, radius)

    x, y = 2.40, 1.74
    trunk = [(x, y, -.06), (x-.075,y-.023,.43), (x-.034,y+.012,1.14), (x+.04,y-.026,2.18),
             (x+.08,y+.01,3.10), (x+.02,y-.02,4.35), (x+.12,y+.09,5.55), (x+.17,y+.12,6.8)]
    radii = [.33,.24,.21,.176,.15,.117,.072,.022]
    tube(batches["PineBark"], trunk, radii, 18, grain_phase=.57, bark=.26)
    for branch in range(13):
        angle = branch * TAU / 13 + RNG.uniform(-.21, .21)
        dx, dy = math.cos(angle), math.sin(angle)
        length = RNG.uniform(.38,.86)
        tube(batches["PineBark"], [(x+.13*dx, y+.13*dy,.28), (x+.33*dx,y+.33*dy,.075),
                                   (x+dx*length,y+dy*length,ground_height(x+dx*length,y+dy*length)-.027)],
             [.117,.085,.014], 8, grain_phase=RNG.random(), bark=.23)
    bark_palette = [(102, 98, 96), (114, 110, 108), (72, 70, 70), (132, 118, 106)]
    for _ in range(840):
        z = RNG.uniform(.21, 4.44)
        segment = next(i for i in range(len(trunk) - 1) if trunk[i][2] <= z <= trunk[i+1][2])
        a, b = trunk[segment], trunk[segment + 1]
        t = (z - a[2]) / (b[2] - a[2])
        cx, cy = a[0] + (b[0] - a[0])*t, a[1] + (b[1] - a[1])*t
        angle = RNG.uniform(0, TAU)
        rr = (radii[segment] * (1-t) + radii[segment+1]*t) * RNG.uniform(.94, 1.13)
        dx, dy = math.cos(angle), math.sin(angle)
        leaf(bark, (cx + rr * dx, cy + rr * dy, z), RNG.uniform(.027,.071), RNG.uniform(.021,.055),
             angle + math.pi/2, RNG.uniform(.042,.185), RNG.choice(bark_palette))

    branch_layout = [
        (2.38, 2.92, 1.72), (2.80, 1.15, 2.8), (3.33, 2.83, 3.0),
        (3.61, -.08, 3.31), (3.92, 2.98, 4.55), (4.11, 3.52, 4.35),
        (4.32, .44, 3.97), (4.63, 5.49, 3.73), (4.90, 2.6, 4.75),
        (5.19, 3.32, 4.9), (5.37, 5.91, 4.1), (5.75, .85, 2.98), (5.98, 3.83, 3.43),
    ]
    pine_palette = [(46, 83, 69), (52, 96, 83), (56, 103, 85), (39, 72, 63), (72, 118, 94)]
    for z, angle, length in branch_layout:
        origin = Vector((x+.05, y, z))
        direction = Vector((math.cos(angle), math.sin(angle), RNG.uniform(.09,.30)))
        crookedness = Vector((-.14 * math.sin(angle), .14 * math.cos(angle), -.14))
        branch_path = [origin, origin + direction * length * .27, origin + direction * length * .63 + crookedness,
                       origin + direction * length + crookedness * 1.6 + Vector((0, 0, .14))]
        tube(batches["PineBark"], branch_path, [.092,.062,.035,.012], 10, grain_phase=RNG.random(), bark=.20)
        for twig in range(11):
            fraction = .24 + twig * .068
            branch_root = origin + direction * length * fraction + crookedness * fraction
            side = (-1) ** twig
            heading = angle + side * RNG.uniform(.51, .90)
            twig_length = RNG.uniform(.41, 1.12) * (1.10 - .36 * fraction)
            twig_tip = branch_root + Vector((math.cos(heading) * twig_length, math.sin(heading) * twig_length, RNG.uniform(-.16,.41)))
            tube(bark, [branch_root, twig_tip], [.017,.003], 5, (81, 79, 66), bark=.15)
            for tuft in range(2):
                center = branch_root.lerp(twig_tip, .69 + .25 * tuft)
                for needle in range(44):
                    a = heading + RNG.uniform(-1.68, 1.68)
                    size = RNG.uniform(.16,.33)
                    offset = Vector((RNG.uniform(-.24,.24), RNG.uniform(-.22,.22), RNG.uniform(-.14,.20)))
                    leaf(needles, center + offset, size, size * RNG.uniform(.067,.098), a,
                         size * RNG.uniform(-.54,.81), RNG.choice(pine_palette))
            for spray in range(8):
                center = branch_root.lerp(twig_tip, .29 + spray * .104)
                for needle in range(19):
                    a = heading + RNG.uniform(-1.65,1.65)
                    size = RNG.uniform(.085,.29)
                    offset = Vector((math.cos(a)*size*.36, math.sin(a)*size*.36, RNG.uniform(-.075,.088)))
                    leaf(needles, center + offset, size, size * RNG.uniform(.064,.12), a,
                         size * RNG.uniform(-.39,.69), tint(RNG.choice(pine_palette), RNG.uniform(.80,1.09)))

    for height, angle, length in [(5.61, 3.16, 5.6), (5.23, 3.33, 4.7), (4.64, 3.19, 3.8)]:
        base = Vector((-10.5, 3.75, height))
        tip = base + Vector((-math.cos(angle) * length, math.sin(angle) * length, .22))
        tube(batches["PineBark"], [base, base.lerp(tip, .54), tip], [.18,.09,.025], 10, grain_phase=.7, bark=.17)
        for i in range(13):
            center = base.lerp(tip, .13 + .065 * i)
            broadleaf_cluster(needles, center, (1.04,.93,.26), 140, pine_palette, .16)

    palettes = [
        [(42, 82, 61), (55, 96, 71), (38, 72, 53), (64, 105, 76)],
        [(45, 80, 70), (53, 94, 74), (31, 65, 55), (61, 106, 83)],
    ]
    for x, y, height, width in [
        (1.03,4.75,1.05,1.04), (1.83,5.63,1.82,.96), (3.81,6.13,1.48,1.04),
        (6.80,3.34,2.36,1.12), (7.80,5.60,3.19,1.58), (9.67,4.44,3.97,1.49),
        (6.82,7.85,3.15,1.77), (5.23,9.74,2.72,1.22), (2.93,9.67,3.61,1.8),
        (.85,9.37,2.60,1.31), (-.68,8.94,2.72,1.08), (-8.74,3.32,1.02,1.06),
        (8.65,1.0,1.96,1.12),
    ]:
        for sprig in range(4):
            center = (x+RNG.uniform(-.58,.58)*width, y+RNG.uniform(-.57,.57)*width,
                      height * RNG.uniform(.35,.68))
            broadleaf_cluster(foliage, center, (width*.66,width*.69,height*.50), 515,
                              RNG.choice(palettes), RNG.uniform(.121,.258))
    for index in range(32):
        tx, ty = RNG.uniform(-15, 15), RNG.uniform(10.0, 21.0)
        height = RNG.uniform(4.0, 8.9)
        tube(bark, [(tx,ty,0),(tx+.19,ty-.04,.6*height),(tx+.33,ty+.23,height)],
             [.17,.12,.038], 7, (76, 80, 77), bark=.21)
        for canopy in range(3):
            w = RNG.uniform(1.2, 2.3)
            broadleaf_cluster(foliage, (tx+RNG.uniform(-1.1,1.1),ty+.6*canopy,height*(.48+.21*canopy)),
                              (w, w*.81, RNG.uniform(1.12,1.94)), 275, RNG.choice(palettes), .34)


def make_ladder(batches):
    metal, blue = batches["LadderRails"], batches["LadderSteps"]
    x, y = 5.14, 4.12
    for side in (-1, 1):
        rail = x + side * .47
        path = [
            (rail, y-.47, .018), (rail,y-.365,.029), (rail,y-.338,.13), (rail,y-.28,.81),
            (rail,y-.205,1.37), (rail,y-.172,1.53), (rail,y-.095,1.61), (rail,y+.035,1.60),
            (rail,y+.133,1.51), (rail,y+.17,1.34), (rail,y+.36,.10), (rail,y+.444,.027),
        ]
        tube(metal, path, [.024] * len(path), 10)
        for dy in (-.43,.42):
            block(blue, (rail,y+dy,.023), (.081,.099,.049))
    for index in range(4):
        z = .29 + .272 * index
        tube(metal, [(x-.47, y-.374+.073*index,z), (x+.47, y-.374+.073*index,z)], [.022,.022], 8)
        block(blue, (x, y-.338+.063*index, z+.028), (.938,.123,.039))


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with tempfile.TemporaryDirectory(prefix="night_garden_") as folder:
        timber = timber_material(Path(folder), "TimberGrain", (139, 103, 71))
        batches = {"Timber": MeshBatch("Timber", timber, uv=True)}
        for name, rgb, rough, metallic in [
            ("Trim", (89, 62, 42), .84, .0),
            ("WarmWood", (132, 89, 55), .81, .0),
            ("WindowRecess", (60, 44, 34), .91, .0),
            ("Interior", (45, 45, 27), .92, .0),
            ("LadderRails", (171, 183, 197), .32, .69),
            ("LadderSteps", (31, 69, 133), .62, .15),
        ]:
            batches[name] = MeshBatch(name, material(name, rgb, rough, metallic, two_sided=name == "Interior"))
        batches["Lamp"] = MeshBatch("Lamp", material("Amber lamp", (246, 145, 46), emission=(255, 166, 62)))
        pine_bark = timber_material(Path(folder), "PineBark", (115, 107, 101))
        batches["PineBark"] = MeshBatch("PineBark", pine_bark, uv=True)
        for name, rough, double_sided in [
            ("WindowLight", .87, False), ("Foundation", .93, False), ("Roof", .79, True),
            ("Ground", .96, False), ("Grass", .93, True), ("Flowers", .85, True),
            ("Broadleaf", .82, True), ("Bark", .94, True), ("PineNeedles", .87, True),
            ("PineCrown", .90, False), ("FarHedge", .92, True),
        ]:
            emission = (134, 83, 31) if name == "WindowLight" else None
            mat = material(name, (255,255,255), rough, emission=emission, two_sided=double_sided)
            if name == "Ground":
                set_albedo_map(mat, lawn_texture(Path(folder)))
            batches[name] = MeshBatch(name, mat, vertex_colors=True, uv=name == "Ground")
        batches["FarGround"] = MeshBatch("FarGround", batches["Ground"].mat, vertex_colors=True, uv=True)
        make_cabin(batches)
        make_ground(batches)
        make_vegetation(batches)
        make_ladder(batches)
        make_pine_crown(batches["PineCrown"], batches["PineNeedles"])
        make_far_garden(batches)
        for batch in batches.values():
            batch.finish()
        OUTPUT.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.export_scene.gltf(
            filepath=str(OUTPUT), export_format="GLB", export_lights=False, export_cameras=False,
            export_vertex_color="ACTIVE",
        )


if __name__ == "__main__":
    main()
