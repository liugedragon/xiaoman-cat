"""Sculpt both pinnae in the original 43 by 48 bind-space lattice.

The first row stays seated in the skull. Front and rear on a given row have
the same X/Y trace so the inner cartilage cannot pierce the back of the ear.
No mesh, UV or weight order changes. NumPy only, including in Blender.
"""
import numpy as np


def _smooth(lo, hi, x):
    x = np.clip((x-lo)/(hi-lo), 0., 1.)
    return x*x*(3.-2.*x)


def _bell(x, width):
    return np.exp(-(x/width)**2)


def deform(points, reference, zones, tom):
    selected = np.flatnonzero(zones == .5)
    if selected.size == 0:
        return
    if selected.size != 2*43*48:
        raise ValueError("Expected two 43 by 48 pinnae in the domestic cat bind mesh")
    side = np.sign(reference[selected, 0])
    sequence = np.arange(selected.size) % (43*48)
    t = (sequence//48) / 42.
    phi = (sequence%48) * (2.*np.pi/48.)
    u, v = np.sin(phi), np.cos(phi)
    # Positive u points out toward the temple, v into the visible concha.
    # Preserve the previous domestic and round tom tip positions while
    # rounding the leading edge between the base and the scapha.
    phase = np.sin(np.pi*t)
    lateral = .170+(.079+.026*tom)*t+.006*phase
    width = .119*(1.-t)**.595*(1.+.092*phase) + .0001
    pocket = _bell(t-.274, .050)*_smooth(.68, .978, u)
    x = lateral + u*width - .0053*pocket
    y = 1.317 + (.255-.044*tom)*t + .017*u*(1.-t)
    # A gently convex outer shell, continuous curled helix, and lower
    # antihelix branching from the outer wall toward the ear canal.
    scale = (1.-t)**.628
    front = _smooth(-.115, .43, v)
    roll = _bell(u+.785-.076*t, .152) + .88*_bell(u-.784+.076*t, .161)
    ridge = _bell(u-(.268+.206*t), .19)*_bell(t-.38, .222)
    canal = _bell(u+.085, .375)*_bell(t-.308, .142)
    wall = -.034*(1.-u*u) + .024*v
    wall += front*(.032*roll + .0135*ridge - .0085*canal)
    wall += .006*front*_bell(t-.306-.05*u,.049)*_bell(u-.64,.31)
    # Both folds use the same cartilage pivot. The rear never inherits
    # the ridge of the inner face, including on a fully pinned ear.
    profile = .789-.049*t-.038*u*(1.-t)**.66+.0024*phase
    z = profile + scale*wall + .00014*v - .0036*pocket
    # Keep the attachment under the temporal muscle. The former open ring
    # extended beyond the skull and left a straight cut below the outer
    # ear when seen from floor height. Taper only the buried quarter;
    # the articulation pivot and the entire upper pinna are unchanged.
    root = _smooth(.0, .326, t)
    target = np.column_stack((side*x, y, z))
    final = reference[selected] + root[:, None]*(target-reference[selected])
    seat = 1.-_smooth(-.018, .305, t)
    final[:, 0] -= side*seat*(.023+.073*u)
    final[:, 1] -= seat*(.019+.014*u)
    final[:, 2] += seat*(.009+.027*u-.034*v)
    points[selected] = final


def _unit(x):
    return x/np.maximum(np.linalg.norm(x, axis=1, keepdims=True), 1.e-8)


def groom(tip, width, old, zone, hair_normal):
    """Comb the existing ear fibres. Neither roots nor bone weights move."""
    mask = np.flatnonzero(zone == .5)
    if not len(mask):
        return
    x, y, z = old[mask].T
    t = np.clip((y-1.317)/.264, 0., 1.)
    for _ in range(3):
        base = .119*(1.-t)**.563*(1.+.148*np.sin(3.14*t))+.0001
        u = np.clip((np.abs(x)-.170-.066*t)/base, -1., 1.)
        t = np.clip((y-1.317-.017*u)/(.264-.017*u), 0., 1.)
    depth = z-.789+.049*t+.041*u*(1.-t)**.66
    inner = _smooth(-.003, .009, depth)
    rim = _bell(np.abs(u)-.717, .191)*_smooth(.129,.35,t)*(1.-_smooth(.65,.93,t))
    n = hair_normal[mask]
    stalk = tip[mask]
    length = np.linalg.norm(stalk, axis=1)
    # Short velvet in the centre of the cup, longer tufts from the rim
    # projecting inward. A stable, aperiodic phase groups neighbouring roots.
    phase = np.sin(57.*t+3.1*u+np.sin(19.*u))*.5+.5
    lock = inner*rim*(.32+.68*phase)
    guide = np.column_stack((np.sign(x)*(.203-1.47*u*inner*rim), .904-.46*lock, .047+.24*lock))
    guide = _unit(guide-n*np.sum(n*guide, axis=1, keepdims=True))
    direction = _unit(.36*_unit(stalk)+.66*guide+n*(.21+.23*lock[:,None]))
    length *= .68-.35*inner+.22*inner*rim+1.75*lock*_smooth(.013,.026,length)
    tip[mask] = direction*length[:,None]
    w = width[mask]
    lateral = _unit(w-direction*np.sum(w*direction, axis=1, keepdims=True))
    width[mask] = lateral*np.linalg.norm(w, axis=1, keepdims=True)*(.88-.23*inner[:,None])
