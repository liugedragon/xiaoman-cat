"""Blender shape-key deformation in bind space. No topology or UV edits."""
import numpy as np


def _ramp(lo, hi, value):
    t = np.clip((value - lo) / (hi - lo), 0., 1.)
    return t * t * (3. - 2. * t)


def _bell(offset, width):
    return np.exp(-np.square(offset / width))


def deform(points, reference, zones, tom):
    """Sculpt the four mitten-shaped paws and taper their lower limbs in place.

    +Y is up and +Z points towards the nose. Each digit shares a continuous
    metacarpal dome. Leave the plantar plane and its joint weights untouched.
    """
    mask = (zones == 0.) & (reference[:, 1] < .370)
    x, y, z = reference[mask].T
    previous = points[mask].copy()
    front = z > 0.
    sign = np.sign(x)
    width = np.where(front, .150, .162)
    heel = np.where(front, .523, -.495)
    lateral = np.abs(x) - width
    reach = z - heel
    base = reference[mask].copy()
    X, Y, Z = base.T

    # Suppress any old cleft sculpt all the way to the wrist. The small
    # natural lobes in the original surface are enough to read as toes.
    mitten = 1. - _ramp(.107, .169, y)
    rise = _ramp(.007, .048, y)
    dome = _bell(reach - .045, .078)
    toe = _ramp(.022, .128, reach)
    heel_pad = _bell(reach + .012, .054)
    # A narrower rear paw leaves hock clearance in a crouch.
    roundness = np.where(front, 1., .82)
    broad = (.075 + .018 * tom) * roundness * _bell(y - .068, .072)
    X += sign * lateral * (broad + .056 * heel_pad) * mitten
    X += sign * (.0028 * toe - .0018 * heel_pad) * mitten
    # Pull the tips back and round the dorsal toe roll. Shorten along Z
    # only in front of the heel so the lower radius stays in the socket.
    Z -= (.212 + .012 * tom) * np.maximum(reach, 0.) * _ramp(.0, .095, reach) * mitten
    Y += rise * mitten * ((.009 + .002 * tom) * dome - .006 * toe)
    # Fill the upstream gaps along the top of the long original digits.
    # Retain a small, broad scallop near the tip and keep the sole level.
    valleys = sum(_bell(lateral - u, .0108) for u in (-.0385, 0., .0385))
    knuckle = valleys * (1. - _ramp(.082, .109, y)) * _ramp(.049, .099, reach)
    Y += .0064 * knuckle * _ramp(.033, .072, y)
    Z += .0070 * knuckle * _ramp(.099, .141, reach)
    Y -= .0017 * _bell(lateral, .051) * _bell(reach - .13, .046) * _ramp(.007, .016, y) * (1. - rise)

    # Taper the carpus into the forearm and leave an offset between the
    # toes and wrist. This avoids a cylindrical shin joining a flat foot.
    xf = np.where(front, .150 + .029 * np.maximum(y - .18, 0.),
                  .162 + .029 * np.maximum(y - .072, 0.))
    zf = np.where(front, .495 - .36 * (y - .18), -.495 - .602 * (y - .072))
    wrist = _bell(y - .138, .054)
    cannon = _bell(y - .256, .101)
    blend = _ramp(.056, .136, y) * (1. - _ramp(.284, .370, y))
    body = .107 + .017 * tom
    # The upper shank sculpt already present in the caller fades back in
    # without a double scale as the radius approaches its upper limit.
    X += sign * blend * roundness * ((np.abs(x) - xf) *
          (.133 * wrist + body * cannon) + .0067 * cannon - .0044 * wrist)
    Z += blend * roundness * ((z - zf) * (.105 * wrist + .079 * cannon)
          + .0082 * wrist - .0085 * cannon)
    existing = _ramp(.258, .370, y)[:, None]
    points[mask] = base + existing * (previous - base)
    return points
