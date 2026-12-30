"""Character landmarks for the existing menu textures, in 512-unit image space.

The front and rear are separate UV sets. The eye domes and cheek profile are
built in local coordinates so that the marks stay fixed as the rig turns.
"""
from math import cos, sin, exp, pi, tau, sqrt, acos, copysign
from typing import NamedTuple


class Guide(NamedTuple):
    # centre, crown, chin, cheek half-width
    front: tuple
    back: tuple
    # eye distance from centre, height, half-width and half-height
    eye: tuple
    # nose, mouth in the front illustration
    snout: tuple
    # ear tip x distance from centre, tip y, outer edge x distance
    ear: tuple
    rear_ear: tuple
    # model half-width, chin, crown, depth and ear tip, in metres
    size: tuple


GUIDES = {
    'zizi': Guide((256,75,245,132),(254,81,219,126),(44,153,23,20),(175,209),
                  (85,33,105),(82,38,98),(1.015,2.005,3.365,.779,3.84)),
    'luna': Guide((256,85,261,136),(256,82,251,130),(55,176,32,25),(199,221),
                  (84,39,114),(84,36,111),(1.075,2.067,3.393,.778,3.83)),
    'milo': Guide((256,83,253,136),(256,84,249,135),(50,166,31,27),(192,218),
                  (83,28,113),(80,36,108),(1.062,2.04,3.375,.773,3.878)),
    'biscuit': Guide((254,75,262,144),(255,92,261,132),(49,169,28,24),(190,211),
                     (79,28,116),(73,47,102),(1.106,2.054,3.407,.794,3.84)),
    'mochi': Guide((254,63,252,139),(255,65,232,132),(48,159,29,26),(183,211),
                   (101,22,121),(96,24,113),(1.072,2.038,3.411,.81,3.855)),
    'pumpkin': Guide((254,87,275,139),(257,89,257,134),(54,185,33,27),(210,240),
                     (89,47,113),(88,49,112),(1.067,2.047,3.396,.796,3.81)),
    'mak-doong': Guide((254,86,267,137),(255,92,246,132),(40,181,21,20),(200,229),
                       (80,58,96),(81,61,95),(1.10,1.978,3.441,.842,3.772)),
    'nori': Guide((256,78,265,136),(256,84,259,139),(53,177,31,26),(204,224),
                  (91,39,113),(89,38,115),(1.073,2.055,3.396,.79,3.826)),
}


# Position the actual blink pivots in the same coordinate system as the
# source portraits. Keep markings, noses, iris colours and brows individual.
# Zizi's eye spans 17.4% of the face and its centre sits 1/3 of a cheek
# width from the midline. Allow for the other cats' differing eyelid shapes.
FITTED_EYES = {
    'luna':    (46.5, 171, 24.0, 20.5),
    'milo':    (46.0, 165, 23.7, 21.3),
    'biscuit': (48.0, 165, 24.6, 21.1),
    'mochi':   (46.5, 157, 24.1, 21.8),
    'pumpkin': (47.0, 181, 24.9, 21.5),
    'nori':    (46.5, 172, 23.8, 21.1),
}


def saturate(t):
    return min(1.0,max(0.0,t))


def paint_uv(obj, samples, guide=None):
    # glTF flips the V axis relative to Blender. The weight is constant on
    # the front of the muzzle and gradually changes behind the cheekbone.
    m = obj.data
    for channel,key in enumerate(('Menu','Nape')):
        layer = m.uv_layers.new(name=key)
        for loop in m.loops:
            x,y = samples[loop.vertex_index][channel]
            layer.data[loop.index].uv = (x/512,1-y/512)
    tint = m.color_attributes.new(name='Blend',type='FLOAT_COLOR',domain='POINT')
    for point,((x,y),_,front) in zip(tint.data,samples):
        # G/B give the signed position within a lid, only on the head.
        h=v=0
        if guide:
            ex,ey,rx,ry = guide.eye
            h = saturate(.5+(abs(x-guide.front[0])-ex)/(4*rx))
            v = saturate(.5+(y-ey)/(4*ry))
        point.color = (front,h,v,1)


def portrait(name, face, anchor, rings, sweep):
    g = GUIDES[name]
    cx,top,base,span = g.front
    bx,bt,bb,bw = g.back
    width,chin,crown,depth,tip = g.size
    fitted = name in FITTED_EYES
    width *= .915 if fitted else .95
    if fitted:
        crown -= .02
        chin -= .033
    ex,ey,rx,ry = FITTED_EYES.get(name,g.eye)
    nose,mouth = g.snout

    def breadth(t):
        # Flatten the chin and carry the widest point down into the cheeks.
        a = max(0.0001,4*t*(1-t))**.391
        if fitted:
            return a*(.821+.179*exp(-((t-.698)/.291)**2)+.113*t)
        return a*(.824+.185*exp(-((t-.709)/.319)**2)+.107*t)

    def surface(u,t,forward):
        # u is signed horizontal distance in units of cheek width.
        x = u*width
        z = crown-t*(crown-chin)
        y = depth*max(.0001,4*t*(1-t))**.418*forward
        if forward>0:
            h = top+t*(base-top)
            def bump(x0,y0,w,d):
                return exp(-((abs(u)*span-x0)/w)**2-((h-y0)/d)**2)
            bridge = .048*bump(0,nose-3,18,34)
            pad = .122*bump(13,nose+13,34,25)
            button = .058*bump(0,nose,12,7)
            jaw = .147*bump(0,mouth+8,44,26)
            brow = .038*bump(ex,ey-ry-4,rx*1.5,14)
            socket = -.029*bump(ex,ey,rx,ry)
            if fitted:
                # Rounded muzzle and deeper nose bridge under a sloping brow.
                pad *= 1.15
                button *= 1.07
                jaw *= 1.08
                brow *= 1.19
            y += saturate(forward*1.65)**2*(bridge+pad+button+jaw+brow+socket)
        # Compensate for the head's shallow forward pitch above the wheel.
        return (x,y+.046,z+.036*y)

    def front_uv(u,t):
        dy = top+t*(base-top)
        dx = -u*span
        # Leave clearance from the kart, including at grazing angles.
        edge = saturate(abs(u)/breadth(t))
        dx *= 1-.109*edge**4
        if fitted:
            # Align the centre and rim of each orbital patch, then ease
            # into undistorted fur outside the socket. Use the same map on
            # the dome and head, including the original eyelid coordinates.
            sx,sy,sw,sh = g.eye
            x,y = (abs(dx)-ex)/rx,(dy-ey)/ry
            r = sqrt(x*x+y*y)
            blend = saturate((2.46-r)/1.42)
            blend *= blend*(3-2*blend)
            dx += copysign(1,dx)*(sx+sw*x-abs(dx))*blend*saturate(abs(dx)/12)
            dy += (sy+sh*y-dy)*blend
        dy = max(dy,top+(12 if name=='mak-doong' else 5))
        if name == 'zizi':
            dy = min(dy,241-28*abs(u)**2)
        if name == 'mak-doong':
            dy = min(dy,254+10*abs(u))
        if name == 'milo' and dy<118 and -48<dx<86:
            # The ribbon is a separate three-dimensional accessory.
            dy = max(dy,115+3*dx/70)
        return (cx+dx,dy)

    def rear_uv(u,t,d):
        # A conservative inset keeps painted tails, collars and the seat
        # outside the sampled patch. Nori's source has a central tail.
        # Use angular distance around the side, where a flat projection
        # would smear a single column of fur across the entire temple.
        angle = acos(-d)
        dx = copysign(bw*breadth(t)*min(.86,angle*(.565-.033*angle*angle)),u)
        v = bt+6+t*(bb-bt-11)
        v = max(v, bt+(14 if name in ('mak-doong','mochi') else 7))
        if name=='nori':
            v -= saturate((v-160)/92)**1.27 * 65*exp(-(dx/57)**4)
        elif name=='pumpkin':
            v -= saturate((v-191)/63)*26*exp(-((dx-47)/48)**2)
        elif name=='luna':
            v -= saturate((v-192)/52)*28*exp(-((dx+84)/47)**2)
        elif name=='mochi':
            v -= saturate((v-192)/47)*20*exp(-((dx+105)/40)**2)
        elif name=='biscuit':
            v -= saturate((v-206)/48)*16*exp(-((dx-100)/43)**2)
        return (bx+dx,v)

    rows,samples=[],[]
    # Each loop follows the contour of the skull. Densify the front for
    # the nose, mouth and eye sockets. No camera-facing geometry.
    for j in range(57):
        t = .5+.49996*cos(j*pi/56)
        row=[]
        for i in range(104):
            a = tau*(i/104-.5)
            a -= .37*sin(a)
            u = -sin(a)*breadth(t)
            d = cos(a)
            row.append(surface(u,t,d))
            # Start the transition earlier near the ears to avoid doubling
            # up the pink interior of the separately animated pinnae.
            rise = saturate((.45-t)*6)
            weight = saturate((d-.03-rise*.164)*1.73)
            samples.append((front_uv(u,t),rear_uv(u,t,d),weight))
        rows.append(row)
    paint_uv(rings(face,'portrait',rows),samples,g)

    for sign in (-1,1):
        suffix = 'Left' if sign<0 else 'Right'
        link = 'Blink'+suffix
        def eye_point(x,y):
            u = sign*(ex+x)/span
            t = (ey+y-top)/(base-top)
            d = sqrt(max(.001,1-(u/breadth(t))**2))
            return surface(u,t,d),front_uv(u,t)
        anchor(link,eye_point(0,0)[0],face)
        rows,samples=[],[]
        for r in (.001,.2,.4,.59,.76,.86,.93,.968,1.0):
            row=[]
            for i in range(48):
                a = i*tau/48
                (x,y,z),uv = eye_point(sign*r*rx*1.335*cos(a),-r*ry*1.343*sin(a))
                bulge = .045*(1-r*r)+.012
                if r==1: bulge = -.014
                row.append((x,y+bulge,z))
                # Reuse the two corresponding eyes on Zizi's source portrait.
                # The second chart on the dome carries the pupil and glints.
                # Register each side separately to keep the gaze convergent.
                ref = uv
                if fitted:
                    ref = (256 - sign*42.75 - r*27.8*cos(a), 153.5-r*25.2*sin(a))
                samples.append((uv,ref,1))
            rows.append(row)
        paint_uv(rings(link,'iris',rows,caps=False),samples)

        ear = 'Ear'+suffix
        anchor(ear,(sign*.62,.02,3.105),face)
        # Rim, recessed pinna and domed back wrap a single closed contour.
        shape = [(-.056,.63),(.11,.76),(.42,.904),(.915,1.038),(1.011,.824),
                 (.996,.481),(.957,.232),(.864,.016),(.787,-.018),(.71,.003),
                 (.509,.119),(.267,.298)]
        for _ in range(2):
            shape = [(a*q+c*(1-q),b*q+d*(1-q))
                     for (a,b),(c,d) in zip(shape,shape[1:]+shape[:1]) for q in (.75,.25)]
        if sign>0: shape.reverse()
        rows,samples=[],[]
        for scale,y,front in [(.002,-.272,0),(.59,-.213,0),(.91,-.101,0),
                              (1,-.005,.35),(.97,.079,.95),(.854,.112,1),(.74,.071,1),(.42,.033,1),(.001,.006,1)]:
            row=[]
            for a,b in shape:
                a,b=.56+(a-.56)*scale,.603+(b-.603)*scale
                extent = g.ear[2]*width/span
                if fitted:
                    extent = .52*extent+.48*.768
                x = .156+(extent-.156)*a-.172*b*b
                z = tip-(tip-2.94)*b
                row.append((sign*x,y-.257*(z-3.36)-.412*(x-.622),z))
                def mapped(spec,mid,orientation):
                    tipx,tipy,outer = spec
                    sx = tipx+min(0,a-.78)*69+max(0,a-.78)*(outer-tipx-6)/.22
                    sy = tipy+13+85*b
                    # Inset the temple edge where the outer ear curves in.
                    sx = min(sx,tipx+4+.31*(sy-tipy),outer-7)
                    return (mid+orientation*sign*sx,sy)
                samples.append((mapped(g.ear,cx,-1),mapped(g.rear_ear,bx,1),front))
            rows.append(row)
        paint_uv(rings(ear,'portrait',rows,caps=False),samples)

        # Continue the painted whiskers beyond the cheek, tapering to the tip.
        for j in range(5 if fitted else 4):
            h = nose+5+j*3.8 if fitted else nose+6+j*5
            t = (h-top)/(base-top)
            u = (.23+.033*cos(j*1.7)) if fitted else .42
            _,y,z = surface(u,t,sqrt(1-(u/breadth(t))**2))
            pts = []
            for i in range(8):
                q = i/7
                if fitted:
                    pts.append((sign*(width*u+q*(.911-.023*j+.042*sin(j*3.7))),
                                y-.064+.223*q-.531*q*q,
                                z+(.239-.075*j)*q-(.135+.024*j)*q*q))
                else:
                    pts.append((sign*(width*u+q*(.75-.027*j)),y-.291*q,
                                z+(.135-.068*j)*q-.101*q*q))
            sweep(face,'whisker',pts,[(.0041 if fitted else .0039)*(1-i/7)+.00033 for i in range(8)],5,(0,0,1))
