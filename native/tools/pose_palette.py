"""Read Godot's little-endian [basis columns, translation] pose streams."""
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[1]

def read_poses(path, rows):
    path = Path(path)
    n = len(rows)
    if not n:
        raise ValueError(f'{path}: no frame metadata')
    count, extra = divmod(path.stat().st_size, n * 12 * 4)
    if extra or count not in (36, 38):
        raise ValueError(f'{path}: inconsistent bone palette or truncated capture for {n} frames')
    return np.fromfile(path, '<f4').reshape(n, count, 4, 3)

def reference_skin(poses, name='cat', original=None):
    """Keep old raw-mesh audits reproducible and use the extended rig for 0.7."""
    if poses.shape[1] == 36:
        data = np.load(ROOT/'sources/cat.npz') if original is None else original
        return tuple(data['arr_'+str(i)] for i in (0, 1, 5, 6))
    data = ROOT/'checks/v07'
    with np.load(data/(name+'_form.npz')) as form, np.load(data/'palette.npz') as rig:
        points, normals, b, w = form['points'], form['normals'], rig['b'], rig['w']
    if len(points) != len(b) or w.shape != b.shape or b.max() >= poses.shape[1]:
        raise ValueError('Shape and skin do not match the recorded pose stream')
    return points, normals, b, w
