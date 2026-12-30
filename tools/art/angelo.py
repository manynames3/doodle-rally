"""Run in a fresh Angelo background process. All construction uses Blender Z-up coordinates.
Sculta supplies the hard parts. Model curved panels, wheels and a pivot rig here.
"""
import bpy
import argparse
import sys
from collections import defaultdict
from math import cos, sin, pi, tau, exp
from mathutils import Vector, Matrix
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'game/assets/studio'
RAW = ROOT / 'test-output/sculta'
sys.path.insert(0, str(Path(__file__).parent))
from sculta_parts import DRIVERS, PALETTE, FAMILIES, KITS
from portrait import FITTED_EYES, portrait

# Keep object-level edits in the authoring file. The runtime copy is joined per moving link.
SWATCH = PALETTE | dict(fur='211c22', bib='fff8e9', ear='d5827e', lid='130f15',
    pupil='090913', iris='f3bd31', lime='ffe569', catch='ffffff', blush='ff8292',
    mouth='410f21', nose='2b1621', whisker='ffe9cf', gloss='ff4720')
SURFACES = {}
LINKS = {}
PARTS = defaultdict(list)


def linear(hexcode):
    def value(c):
        a = c/255
        return a/12.92 if a <= .04045 else ((a+.055)/1.055)**2.4
    return [value(c) for c in bytes.fromhex(hexcode)] + [1.0]


def surface(name):
    if name not in SURFACES:
        m = bpy.data.materials.new(name)
        m.diffuse_color = linear(SWATCH[name])
        m.use_nodes = True
        bs = m.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value = m.diffuse_color
        bs.inputs['Roughness'].default_value = dict(paint=.24,alloy=.27,pupil=.19,nose=.34,rubber=.73).get(name,.67)
        bs.inputs['Metallic'].default_value = .57 if name == 'alloy' else .12 if name == 'paint' else 0
        SURFACES[name] = m
    return SURFACES[name]


def anchor(name, position=(0,0,0), parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.empty_display_size = .11
    obj.parent = LINKS.get(parent)
    obj.location = Vector(position) - origin(parent)
    LINKS[name] = obj


def origin(link):
    obj = LINKS.get(link)
    return obj.location + origin(obj.parent.name if obj.parent else None) if obj else Vector()


def attach(obj, link, mat):
    obj.parent = LINKS[link]
    obj.location -= origin(link)
    obj.data.materials.clear()
    obj.data.materials.append(surface(mat))
    PARTS[(link,mat)].append(obj)


def mesh(link, mat, vertices, faces, smooth=True):
    data = bpy.data.meshes.new(mat)
    data.from_pydata(vertices, [], faces)
    data.update()
    for p in data.polygons: p.use_smooth = smooth
    obj = bpy.data.objects.new(mat, data)
    bpy.context.collection.objects.link(obj)
    attach(obj,link,mat)
    return obj


def rings(link, mat, rows, caps=True, periodic=False):
    n = len(rows[0])
    faces = []
    for j in range(len(rows)-1+int(periodic)):
        for i in range(n):
            a, b = j*n, (j+1)%len(rows)*n
            h = (i+1)%n
            faces.append((a+i,a+h,b+h,b+i))
    if caps and not periodic:
        faces.extend([tuple(reversed(range(n))),tuple(range((len(rows)-1)*n,len(rows)*n))])
    return mesh(link,mat,[p for row in rows for p in row],faces)


def oval(link, mat, at, scale, n=16, m=9, deform=None, rotate=None):
    rows = []
    for j in range(m+1):
        b = (j/m-.5)*(pi-.028)
        row = []
        for i in range(n):
            a = tau*i/n
            x,y,z = cos(a)*cos(b)*scale[0], sin(a)*cos(b)*scale[1], sin(b)*scale[2]
            v = Vector(deform(x,y,z) if deform else (x,y,z))
            row.append((rotate @ v if rotate else v) + Vector(at))
        rows.append(row)
    return rings(link,mat,rows)


def sweep(link, mat, pts, radii, n=10, axis=(1,0,0), loop=False):
    pts = list(map(Vector,pts))
    rows = []
    for j,p in enumerate(pts):
        d = (pts[(j+1)%len(pts) if loop else min(j+1,len(pts)-1)]-pts[j-1 if j or loop else 0]).normalized()
        e = d.cross(Vector(axis)).normalized()
        f = d.cross(e)
        r = radii[j] if isinstance(radii,list) else radii
        rows.append([p+r*(e*cos(tau*i/n)+f*sin(tau*i/n)) for i in range(n)])
    return rings(link,mat,rows,periodic=loop)


def arc(link, mat, center, radius, thickness, axis='X', n=32, cross=8):
    # Torus with a circular section.
    rot = Matrix.Rotation(pi/2,3,axis)
    pts = [Vector(center) + rot @ Vector((radius*cos(tau*i/n),radius*sin(tau*i/n),0)) for i in range(n)]
    sweep(link,mat,pts,thickness,cross,rot @ Vector((0,0,1)),True)


def paw(link, center, scale, normal):
    rot = Vector((0,1,0)).rotation_difference(Vector(normal).normalized()).to_matrix()
    for x,z,r in [(0,-.155,.285),(-.321,.081,.11),(-.13,.275,.118),(.13,.275,.118),(.321,.081,.11)]:
        offset = rot @ Vector((x*scale,0,z*scale))
        oval(link,'paper',Vector(center)+offset,(r*scale,.023,r*scale*.89),12,6,rotate=rot)


def chassis(family):
    spec = FAMILIES[family]
    SWATCH['paint'] = spec['paint']
    anchor('Suspension')
    import_parts(family,'Suspension')
    # Cross sections describe the continuous hood from lower lip to dashboard.
    sections = [(1.39,.43,.75),(1.65,.47,.79),(1.77,.56,.80),(1.806,.69,.81),
                (1.75,.92,.836),(1.60,1.164,.857),(1.39,1.32,.874),(1.11,1.426,.866),
                (.88,1.449,.816),(.738,1.392,.776),(.65,1.254,.741),(.57,.65,.72)]
    def hood_point(row, u, bump=0):
        y,z,w = row
        return (w*u, y + .094*(1-u*u)+bump, z + .048*(1-u*u)+bump)
    rows = [[hood_point(row,-1+i/9) for i in range(19)] for row in sections]
    # Wrap the full section around the X axis, then close both ends.
    rings('Suspension','paint',list(map(list,zip(*rows))))
    stripes = family in ('zizi','milo','sport')
    for side in (-1,1):
        for a,b in (zip(sections[1:9],sections[2:10]) if stripes else []):
            verts = [hood_point(row,u*side,.013) for row in (a,b) for u in (.728,.84)]
            mesh('Suspension','paper',verts,[(0,1,3,2) if side<0 else (2,3,1,0)])
        paw('Suspension',(side*1.112*spec['width'],0,.868),.618,(side,0,0))
        # Swept fender with rolled lip. The wheel still clears the inside edge.
        for y in (-1.08,1.08):
            profile = [(-.374,.63),(-.362,.679),(-.308,.722),(-.248,.745),(.198,.745),
                       (.263,.73),(.302,.699),(.317,.658),(.298,.633),(.24,.619),(-.316,.617)]
            rows = []
            for j in range(19):
                a = .34 + (pi-.68)*j/18
                rows.append([(side*(1.12+dx), y+r*cos(a),.591+r*sin(a)) for dx,r in (profile if side<0 else profile[::-1])])
            rings('Suspension','paint',rows)
            # Sidewall stripe follows the arch all the way over the shoulder.
            pts = [(side*.92,y+.746*cos(.34+(pi-.68)*i/20),.591+.746*sin(.34+(pi-.68)*i/20)) for i in range(21)]
            sweep('Suspension','paper',pts,.027,6)
        oval('Suspension','amber',(side*1.102,-1.728,.978),(.116,.064,.062))
        oval('Suspension','rubber',(side*1.124,1.736,.878),(.126,.068,.124))
        oval('Suspension','alloy',(side*1.124,1.788,.878),(.097,.036,.097))
        oval('Suspension','amber',(side*1.124,1.811,.878),(.082,.038,.081))
        # Dark rubber reveal and metal sill follow the lower edge of the hood.
        seam = [hood_point(row,side*.991,.004) for row in sections[2:9]]
        sweep('Suspension','rubber',seam,.024,8,(1,0,0))
        oval('Suspension','alloy',(side*.62,1.835,.582),(.024,.021,.024),10,6)
    for material,offset,radius in [('rubber',0,.031),('alloy',.008,.009)]:
        sill = [(x,1.902-.094*(x/.81)**2+offset,.638-.048*(x/.81)**2)
                for x in [.78*(i/10-1) for i in range(21)]]
        sweep('Suspension',material,sill,radius,8,(0,0,1))
    oval('Suspension','gloss',(0,-1.892,.919),(.158,.053,.158))
    for x,z,r in [(0,-.038,.068),(-.088,.022,.027),(-.034,.074,.029),(.034,.074,.029),(.088,.022,.027)]:
        oval('Suspension','paper',(x,-1.944,.919+z),(r,.019,r),10,6)
    # Conform the printed pad to the curved panel (vertical sections are
    # sampled in the plane of the paint to keep the print flush in profile).
    for cx,cz,r in [(0,.944,.204),(-.113,.883,.124),(.113,.883,.124),
                    (-.316,1.1,.095),(-.117,1.225,.099),(.117,1.225,.099),(.316,1.1,.095)]:
        pts = []
        for j in range(24):
            x,z = cx+r*cos(tau*j/24), cz+r*sin(tau*j/24)
            for (y0,z0,w0),(y1,z1,w1) in zip(sections[:7],sections[1:8]):
                q = z-.048*(1-(x/w0)**2)
                if z0 <= q <= z1:
                    y = y0+(y1-y0)*(q-z0)/(z1-z0)+.094*(1-(x/w0)**2)
                    pts.append((x,y+.012,z))
                    break
        # A conforming strip avoids bridging chords across the curved nose.
        half = len(pts)//2
        assert half == 12
        pts = pts[6:] + pts[:6]
        faces = [(0,1,23),(11,12,13)]
        faces.extend((i,i+1,23-i,24-i) for i in range(1,11))
        mesh('Suspension','paper',pts,[tuple(reversed(f)) for f in faces])
    for x in (-.637,-.393,.393,.637):
        oval('Suspension','alloy',(x,1.81+.093*(1-(x/.81)**2),.708),(.023,.018,.023),10,5)
    anchor('SteeringWheel',(0,.668,1.54),'Suspension')
    arc('SteeringWheel','rubber',(0,.668,1.54),.464,.068)
    sweep('SteeringWheel','alloy',[(-.46,.668,1.54),(.46,.668,1.54)],.036,8,(0,0,1))
    sweep('SteeringWheel','alloy',[(0,.668,1.08),(0,.668,1.54)],.039)
    oval('SteeringWheel','paint',(0,.667,1.54),(.117,.075,.117))
    LINKS['SteeringWheel'].location.z -= .079
    for s in (-1,1):
        for end in (-1,1):
            center = Vector((s*1.12,end*1.08,.591))
            name = ('Front' if end>0 else 'Rear')+('L' if s<0 else 'R')
            anchor(name,center)
            wheel = 'Wheel'+name
            anchor(wheel,center,name)
            profile = [(-.293,.27),(-.312,.404),(-.297,.507),(-.26,.559),(-.215,.584)]
            for x in (-.141,0,.141):
                profile.extend([(x-.021,.59),(x-.008,.568),(x+.008,.568),(x+.021,.59)])
            profile += [(.204,.584),(.257,.569),(.293,.522),(.308,.437),(.303,.358),(.279,.32),(.217,.284)]
            rows = [[center + Vector((dx, r*cos(tau*i/32),r*sin(tau*i/32))) for i in range(32)]
                    for dx,r in profile]
            rings(wheel,'rubber',rows,periodic=True)
            arc(wheel,'alloy',center+Vector((s*.29,0,0)),.311,.039,'Y',28)
            oval(wheel,'paint',center+Vector((s*.264,0,0)),(.052,.315,.315),24,10,rotate=Matrix.Rotation(pi/2,3,'X'))
            oval(wheel,'alloy',center+Vector((s*.32,0,0)),(.049,.115,.115),12,7)
            for i in range(6):
                a = i*tau/6
                oval(wheel,'rubber', center+Vector((s*.311,.192*cos(a),.192*sin(a))),(.015,.049,.049),8,4)


def import_parts(name, link):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.import_scene.gltf(filepath=str(RAW/(name+'.glb')),merge_vertices=False)
    for obj in list(bpy.context.selected_objects):
        if obj.type != 'MESH': continue
        color = obj.name.split('_')[0]
        obj.data = obj.data.copy()
        attach(obj,link,color)


# Body swatches stay editable independently of the face maps.
COATS = dict(zip(DRIVERS, ('201920','a1989b','f3dfe1','f88925','e5c1a5','ef721c','28201e','887b7d'), strict=True))


def kitten(name):
    name = name if name in DRIVERS else 'zizi'
    SWATCH.update(fur=COATS[name], portrait=COATS[name], collar=FAMILIES[name]['paint'],
                  nose='27171c' if name in ('zizi','mochi') else 'cf5258', bow='d7196a',
                  fold='851038', halo='ffbe12', throat='432127', whisker='d3c3b6',
                  points='51302b', gold='e4a327', mouth='380d19', blush='d6576b')
    if name in FITTED_EYES:
        SWATCH['whisker'] = 'fff5ed' if name != 'milo' else 'ceaba3'
    anchor('CatDriver',(0,-.23,1.1),'Suspension')
    anchor('SculptedFace',(0,.023,2.687),'CatDriver')
    face = 'SculptedFace'
    driver = 'CatDriver'
    oval(driver,'fur',(0,-.152,1.62),(.639,.622,.568),32,18,
         lambda x,y,z:(x*(1-.17*z),y+.132*z,z))
    oval(driver,'bib',(0,.285,1.737),(.386,.223,.275),24,14)
    toes = 'points' if name == 'mochi' else 'bib'
    for s in (-1,1):
        oval(driver,'fur',(s*.429,-.042,1.271),(.24,.428,.251))
        sweep(driver,'fur',[(s*.31,-.242,1.785),(s*.421,-.069,1.745),(s*.444,.113,1.676),
                           (s*.436,.342,1.713),(s*.39,.612,1.795)],[.14,.211,.204,.177,.135],16)
        # One mitten curling over the wheel. Recess two grooves on its
        # underside, keeping the knuckles and forearm continuous.
        def grip(x,y,z):
            groove = exp(-((abs(x)-.058)/.012)**2)*max(0,.67-z*4.6)
            return (x,y*(1-.16*groove)-.18*z,z+.014*groove)
        oval(driver,toes,(s*.368,.72,1.782),(.182,.169,.138),56,22,grip,Matrix.Rotation(s*.548,3,'Y'))
    if name not in ('zizi','mak-doong','biscuit'):
        band = 'rubber' if name=='nori' else 'collar'
        loop = [(.575*sin(a),-.064+.678*cos(a),1.963-.013*cos(a)) for a in [tau*i/40 for i in range(40)]]
        sweep(driver,band,loop,.061,10,(0,0,1),True)
        oval(driver,'gold',(0,.704,1.977),(.078,.046,.078))
        paw(driver,(0,.748,1.977),.120,(0,1,0))
        for s in (-1,1):
            for a in (.30,.59,.88):
                oval(driver,'gold',(s*.633*sin(a),-.064+.736*cos(a),1.963-.013*cos(a)),(.016,.014,.016),8,5)

    anchor('FluffyTail',(.26,-.62,1.34),driver)
    # Tapered, swept plume. Continuous subdivision of the path keeps the tip rounded.
    plume = [(.26,-.62,1.34,.104),(.48,-.871,1.54,.122),(.71,-.98,1.842,.137),
             (.847,-1.184,2.036,.175),(.96,-1.367,2.166,.219),(1.07,-1.537,2.242,.25),
             (1.162,-1.696,2.256,.247),(1.229,-1.804,2.253,.216),(1.288,-1.882,2.238,.141),
             (1.327,-1.919,2.223,.064),(1.343,-1.936,2.212,.009)]
    sweep('FluffyTail','fur',[p[:3] for p in plume],[p[3] for p in plume],24,(0,1,0))

    portrait(name,face,anchor,rings,sweep)
    if name == 'milo':
        for s in (-1,1):
            # Gathered ribbon lobes and two creased folds, following the head.
            oval(face,'bow',(s*.207,.351,3.449),(.205,.099,.182),24,16,
                 lambda x,y,z:(x,y+.028*cos(z*24),(1+s*x*2.11)*z),
                 Matrix.Rotation(-s*.14,3,'Y'))
            for z in (-.06,.06):
                sweep(face,'fold',[(s*.045,.442,3.445),(s*.159,.463,3.446+z*.6),(s*.301,.408,3.476+z)],
                      [.009,.022,.001],7,(0,0,1))
        oval(face,'bow',(0,.422,3.455),(.112,.088,.114),24,14)
    if name == 'mak-doong':
        # A shallow tilted halo reads as an ellipse in the front and chase views.
        pts = [(.558*cos(a),.115+.51*sin(a),4.04+.152*sin(a)+.060*cos(a)) for a in [tau*i/56 for i in range(56)]]
        sweep(face,'halo',pts,.047,10,(0,0,1),True)
        sweep(face,'catch',[(x*.938,.115+(y-.115)*.934,z+.037) for x,y,z in pts],.014,6,(0,0,1),True)

    LINKS[face].location.z -= .027 if name not in ('zizi','mak-doong') else .047


def bake(name, environment):
    # Collapse static pieces into vertex-painted surfaces per moving pivot.
    # No topology or material changes are written back to the editable .blend.
    batches = defaultdict(list)
    for (link,color), pieces in PARTS.items():
        # Keep the sculpt editable, but ship only the pivot for seated drivers.
        # No tail surface or shadow can protrude past the seat in a turn.
        if name in DRIVERS and link == 'FluffyTail':
            for part in pieces:
                bpy.data.objects.remove(part, do_unlink=True)
            continue
        if environment:
            mat = 'StudioProp'
        elif color in ('fur','bib','paint','alloy','catch','gloss','portrait','iris','halo','points'):
            mat = color
        else:
            mat = 'Detail'
        for part in pieces:
            part.data.materials.clear()
            if mat in ('Detail','StudioProp'):
                attr = part.data.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='POINT')
                attr.data.foreach_set('color',list(SURFACES[color].diffuse_color)*len(attr.data))
            if mat in ('fur','bib','rim','points'):
                uv = part.data.uv_layers.new()
                for loop in part.data.loops:
                    x,y,z = part.data.vertices[loop.vertex_index].co
                    uv.data[loop.index].uv = (x*.56+y*.16,z*.75+y*.23)
            batches[(link,mat)].append(part)
    for (link,mat),pieces in batches.items():
        bpy.ops.object.select_all(action='DESELECT')
        for obj in pieces: obj.select_set(True)
        obj = pieces[0]
        bpy.context.view_layer.objects.active = obj
        if len(pieces)>1: bpy.ops.object.join()
        # Bake any Sculta transform relative to the pivot into the mesh.
        obj.data.transform(obj.matrix_basis)
        obj.matrix_basis = Matrix.Identity(4)
        if mat == 'paint' and link == 'Suspension' and name in DRIVERS:
            # A soft occlusion gradient on the undersides keeps the paint
            # saturated in bright tracks, including earned colour overrides.
            tint = obj.data.color_attributes.new(name='Enamel',type='FLOAT_COLOR',domain='POINT')
            for point,vertex in zip(tint.data,obj.data.vertices):
                x,y,z = vertex.co + origin(link)
                light = min(1,max(.22,.18 + (z-.395)*.91))
                point.color = (light,light,light,1)
        obj.name = link+'_'+mat
        if mat in ('Detail','StudioProp'):
            SWATCH[mat]='ffffff'
        obj.data.materials.append(surface(mat))
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',
        export_vertex_color='ACTIVE',export_yup=True,export_cameras=False,export_lights=False,
        export_animations=False,export_extras=False,export_image_format='NONE')


def rebake(name):
    """Export the edited .blend without rebuilding it from Sculta or saving over it."""
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/'art/source'/(name+'.blend')),load_ui=False,use_scripts=False)
    PARTS.clear()
    SURFACES.clear()
    for part in bpy.context.scene.objects:
        if part.type != 'MESH': continue
        if not part.parent or not part.active_material:
            raise ValueError(f'{part.name} needs a pivot parent and one named swatch')
        color = part.active_material.name.split('.')[0]
        if color not in SWATCH and color not in ('portrait','collar','bow','fold','halo','throat','points','gold'):
            raise ValueError(f'Unknown swatch {color}')
        SURFACES[color] = part.active_material
        PARTS[(part.parent.name,color)].append(part)
    bake(name,name in KITS)


def build(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    LINKS.clear()
    PARTS.clear()
    SURFACES.clear()
    environment = name not in FAMILIES
    if environment:
        anchor('Prop')
        import_parts(name,'Prop')
    else:
        chassis(name)
        kitten(name)
    bpy.context.view_layer.update()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'art/source'/(name+'.blend')),compress=True)
    bake(name,environment)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--from-blend',action='store_true')
    parser.add_argument('--output',type=Path,default=OUT)
    parser.add_argument('assets',nargs='+',choices=[*KITS,*FAMILIES])
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    OUT = args.output.resolve()
    OUT.mkdir(exist_ok=True,parents=True)
    for asset in args.assets:
        if args.from_blend: rebake(asset)
        else: build(asset)
