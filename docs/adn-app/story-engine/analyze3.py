# Region-of-interest analysis for automatic photo framing, round 10.
# For each photo: find who the photo is about, or, if nobody, the salient part of the scene.
# Output per photo: a box to keep in view (roi) and an anchor point (ax, ay) to put in the middle.
#
# Faces come from YuNet, OpenCV's open face detector (models/yunet.onnx, OpenCV model zoo),
# which finds faces turned to either side. The old Haar profile cascade only saw faces turned
# one way, so a man in profile facing right was missed and his photo was framed as a scene.
#
# Who the photo is about: the biggest face that is in focus. Photographers focus on their subject,
# so blurry faces (people in front of or behind the subject) don't count, however large.
# Two or more sharp faces of similar size are a group: the anchor is the middle of the group.
# Many small faces of similar size are a crowd: the photo is treated as a scene.
# A group too wide for a phone screen is centered on its main person instead (decided in the app,
# which knows the screen); the caption can say which person that is (editions.py).
import cv2, json, os, sys, numpy as np
IMG, OUT = sys.argv[1], sys.argv[2]
MODEL = sys.argv[3] if len(sys.argv) > 3 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'models', 'yunet.onnx')

def sharpness(g, x, y, w, h):
    # Detail inside the face: variance of the Laplacian on the face scaled to a fixed size,
    # so big and small faces are measured the same way.
    x0, y0 = max(0, int(x)), max(0, int(y))
    crop = g[y0:int(y + h), x0:int(x + w)]
    if crop.size == 0: return 0.0
    crop = cv2.resize(crop, (64, 64), interpolation=cv2.INTER_AREA)
    return float(cv2.Laplacian(crop, cv2.CV_64F).var())

def union(boxes):
    return [min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes)]

def head_and_shoulders(f):
    x, y, fw, fh = f['box']
    return [x - 0.7 * fw, y - 0.5 * fh, x + fw + 0.7 * fw, y + 2.2 * fh]

def scene_roi(a, w, h):
    sal = cv2.saliency.StaticSaliencyFineGrained_create()
    ok, sm = sal.computeSaliency(a); sm = cv2.GaussianBlur(sm.astype('float32'), (0, 0), w / 50)
    sm = np.maximum(sm - np.percentile(sm, 50), 0)
    cx = np.cumsum(sm.sum(0)); cx /= cx[-1]; cy = np.cumsum(sm.sum(1)); cy /= cy[-1]
    b = [float(np.searchsorted(cx, 0.12)), float(np.searchsorted(cy, 0.12)), float(np.searchsorted(cx, 0.88)), float(np.searchsorted(cy, 0.88))]
    fx, fy = float(np.searchsorted(cx, 0.5)), float(np.searchsorted(cy, 0.5))
    def grow(lo, hi, minlen, size):   # a scene keeps its breadth: 70% of the width, half the height
        c = (lo + hi) / 2; L = max(hi - lo, minlen); lo, hi = c - L / 2, c + L / 2
        if lo < 0: hi -= lo; lo = 0
        if hi > size: lo -= hi - size; hi = size
        return max(lo, 0), min(hi, size)
    b[0], b[2] = grow(b[0], b[2], 0.7 * w, w); b[1], b[3] = grow(b[1], b[3], 0.5 * h, h)
    return b, fx, fy

def texture(a, w, h):
    # Is detail spread evenly over the whole frame (a city from the air, a crowd)? Then any crop
    # is representative and the photo can simply fill the screen.
    e = cv2.Canny(cv2.GaussianBlur(cv2.cvtColor(a, cv2.COLOR_BGR2GRAY), (5, 5), 0), 60, 160).astype(float)
    cells = np.array([[e[y * h // 4:(y + 1) * h // 4, x * w // 6:(x + 1) * w // 6].mean() for x in range(6)] for y in range(4)])
    cv = float(cells.std() / cells.mean()) if cells.mean() else 9
    return cv <= 0.27 and e.mean() >= 20, cv

def find_faces(a, g, w, h):
    det = cv2.FaceDetectorYN.create(MODEL, '', (w, h), 0.6, 0.3, 5000)
    det.setInputSize((w, h))
    ok, out = det.detect(a)
    faces = []
    for r in (out if out is not None else []):
        x, y, fw, fh, conf = float(r[0]), float(r[1]), float(r[2]), float(r[3]), float(r[14])
        faces.append({'box': [x, y, fw, fh], 'conf': round(conf, 2), 'sharp': sharpness(g, x, y, fw, fh)})
    return faces

res = {}
for f in sorted(os.listdir(IMG)):
    if not f.lower().endswith(('.jpg', '.jpeg', '.png', '.webp')): continue
    n = f.rsplit('.', 1)[0]
    a = cv2.imread(os.path.join(IMG, f)); h, w = a.shape[:2]
    g = cv2.cvtColor(a, cv2.COLOR_BGR2GRAY)
    faces = find_faces(a, g, w, h)
    kind, solo, why = 'scene', False, 'no faces'
    # A face low in the frame belongs to someone in the foreground (a passerby, the back of a
    # crowd), not to the subject: photographers leave the subject's head in the upper part.
    cands = [fc for fc in faces if fc['box'][1] + fc['box'][3] / 2 <= 0.72 * h]
    if faces and not cands: why = 'faces only low in the frame'
    if cands:
        smax = max(fc['sharp'] for fc in faces)
        for fc in faces:
            fc['rel'] = fc['sharp'] / smax if smax else 1.0
            fc['score'] = fc['box'][2] * fc['rel'] ** 0.5 * fc['conf']   # big, in focus, clearly a face
        main = max(cands, key=lambda fc: fc['score'])
        mw = main['box'][2]; hs = head_and_shoulders(main)
        def behind(fc):   # smaller and tucked inside the subject's head and shoulders: standing behind them
            x, y, fw, fh = fc['box']
            return fw < 0.8 * mw and x < hs[2] and x + fw > hs[0] and y < hs[3] and y + fh > hs[1]
        # The group: faces nearly as big as the main one, in focus too, and beside it, not behind it.
        group = [fc for fc in cands if fc is main or (fc['box'][2] >= 0.6 * mw and fc['sharp'] >= 0.35 * main['sharp'] and not behind(fc))]
        similar = [fc for fc in faces if fc['box'][2] >= 0.5 * mw]
        if mw < 0.035 * w:
            why = 'faces too small (%.1f%% of width)' % (100 * mw / w)
        elif len(similar) >= 5 and mw < 0.12 * w:
            why = 'crowd (%d similar faces)' % len(similar)
        else:
            kind = 'subject'; solo = len(group) == 1
            why = 'solo' if solo else 'group of %d' % len(group)
    if kind == 'subject':
        b = union([head_and_shoulders(fc) for fc in group])
        if solo:
            x, y, fw, fh = main['box']; ax, ay = x + fw / 2, y + fh / 2
        else:   # the middle of the group's faces
            xs = [fc['box'][0] for fc in group] + [fc['box'][0] + fc['box'][2] for fc in group]
            ys = [fc['box'][1] + fc['box'][3] / 2 for fc in group]
            ax, ay = (min(xs) + max(xs)) / 2, sum(ys) / len(ys)
        fx, fy = ax, ay
        group.sort(key=lambda fc: fc['box'][0])   # left to right, so a caption's 'left' / 'right' can pick one
        gi = [i for i, fc in enumerate(group) if fc is main][0]
        x, y, fw, fh = main['box']; mx, my = x + fw / 2, y + fh / 2
        gxs = [fc['box'][0] for fc in group] + [fc['box'][0] + fc['box'][2] for fc in group]
        gw = (max(gxs) - min(gxs)) / w
    else:
        b, fx, fy = scene_roi(a, w, h); ax, ay = fx, fy; mx, my = ax, ay; group, gi, gw = [], 0, 0
    fill, edge_cv = texture(a, w, h)
    pad = 0.04
    b = [max(0, b[0] - pad * w), max(0, b[1] - pad * h), min(w, b[2] + pad * w), min(h, b[3] + pad * h)]
    res[n] = {'w': w, 'h': h, 'kind': kind, 'solo': solo, 'why': why,
              'roi': [round(b[0] / w, 3), round(b[1] / h, 3), round(b[2] / w, 3), round(b[3] / h, 3)],
              'ax': round(ax / w, 3), 'ay': round(ay / h, 3), 'mx': round(mx / w, 3), 'my': round(my / h, 3), 'gw': round(gw, 3),
              'group': [[round(fc['box'][0] / w, 3), round(fc['box'][1] / h, 3), round(fc['box'][2] / w, 3), round(fc['box'][3] / h, 3)] for fc in group], 'main': gi,
              'fx': round(fx / w * 100, 1), 'fy': round(fy / h * 100, 1), 'faces': len(faces),
              'faceList': [[round(v) for v in fc['box']] + [fc['conf'], round(fc['sharp'])] for fc in sorted(faces, key=lambda fc: -fc['box'][2])][:6],
              'fill': bool(fill) and kind == 'scene', 'edgeCV': round(edge_cv, 2)}
    print(n.ljust(34), kind.ljust(8), why.ljust(24), 'anchor', res[n]['ax'], res[n]['ay'], 'roi', res[n]['roi'], 'fill' if res[n]['fill'] else '')
json.dump(res, open(OUT, 'w'), indent=1)
