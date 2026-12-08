# Region-of-interest analysis for automatic photo framing.
# For each photo: find what matters (people or, failing that, the salient part of the scene)
# and return a box the app keeps inside the visible window above the story card.
import cv2, json, os, sys, numpy as np
IMG, OUT = sys.argv[1], sys.argv[2]
casc = cv2.CascadeClassifier(cv2.data.haarcascades + 'haarcascade_frontalface_default.xml')
prof = cv2.CascadeClassifier(cv2.data.haarcascades + 'haarcascade_profileface.xml')
eyes = cv2.CascadeClassifier(cv2.data.haarcascades + 'haarcascade_eye.xml')

def has_eye(g, x, y, w, h):
    # Large 'faces' must show at least one eye; this rejects windows, doors and signs.
    if w < 60: return True
    top = g[y:y + int(h * 0.6), x:x + w]
    return len(eyes.detectMultiScale(top, 1.1, 5, minSize=(max(8, w // 10),) * 2)) > 0

def skin_ratio(a, x, y, w, h):
    x0, y0, x1, y1 = x + w // 5, y + h // 5, x + w - w // 5, y + h - h // 5
    roi = cv2.cvtColor(a[y0:y1, x0:x1], cv2.COLOR_BGR2YCrCb)
    m = cv2.inRange(roi, (0, 133, 77), (255, 173, 127))
    return m.mean() / 255 if m.size else 0

def union(boxes):
    return [min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes)]

res = {}
for f in sorted(os.listdir(IMG)):
    n = f[:-4]
    a = cv2.imread(os.path.join(IMG, f)); h, w = a.shape[:2]
    g = cv2.equalizeHist(cv2.cvtColor(a, cv2.COLOR_BGR2GRAY))
    faces = list(casc.detectMultiScale(g, 1.1, 6, minSize=(int(w * 0.02), int(w * 0.02))))
    faces += list(prof.detectMultiScale(g, 1.1, 7, minSize=(int(w * 0.025), int(w * 0.025))))
    faces = [r for r in faces if skin_ratio(a, *r) >= 0.25 and has_eye(g, *r)]   # drop false positives (roofs, doors, signs)
    people = []
    big = max([fw for x, y, fw, fh in faces], default=0) / w
    subj = []
    for x, y, fw, fh in faces:   # head and shoulders, plus where the face is
        subj.append(([x - 0.7 * fw, y - 0.5 * fh, x + 1.7 * fw, y + 2.2 * fh], (x + fw / 2, y + fh / 2)))
    for p in people:              # whole bodies; the head is near the top
        subj.append((p, ((p[0] + p[2]) / 2, p[1] + (p[3] - p[1]) * 0.15)))
    if subj and (big >= 0.035 or people):
        kind = 'subject'
        # keep the main people; drop small figures in the background (spectators, crowds behind)
        hmax = max(bx[3] - bx[1] for bx, c in subj)
        main = [(bx, c) for bx, c in subj if bx[3] - bx[1] >= 0.45 * hmax]
        b = union([bx for bx, c in main])
        bx, c = max(main, key=lambda m: m[0][3] - m[0][1]); fx, fy = c
    else:
        kind = 'scene'
        sal = cv2.saliency.StaticSaliencyFineGrained_create()
        ok, sm = sal.computeSaliency(a); sm = cv2.GaussianBlur(sm.astype('float32'), (0, 0), w / 50)
        sm = np.maximum(sm - np.percentile(sm, 50), 0)
        cx = np.cumsum(sm.sum(0)); cx /= cx[-1]; cy = np.cumsum(sm.sum(1)); cy /= cy[-1]
        b = [float(np.searchsorted(cx, 0.12)), float(np.searchsorted(cy, 0.12)), float(np.searchsorted(cx, 0.88)), float(np.searchsorted(cy, 0.88))]
        fx, fy = float(np.searchsorted(cx, 0.5)), float(np.searchsorted(cy, 0.5))
        # a scene should keep its breadth: at least 70% of the width, half the height
        def grow(lo, hi, minlen, size):
            c = (lo + hi) / 2; L = max(hi - lo, minlen); lo, hi = c - L / 2, c + L / 2
            if lo < 0: hi -= lo; lo = 0
            if hi > size: lo -= hi - size; hi = size
            return max(lo, 0), min(hi, size)
        b[0], b[2] = grow(b[0], b[2], 0.7 * w, w); b[1], b[3] = grow(b[1], b[3], 0.5 * h, h)
    # Texture test: is detail spread evenly over the whole frame (a city from the air, a crowd)?
    # Then any crop is representative, and the photo can simply fill the screen.
    e = cv2.Canny(cv2.GaussianBlur(cv2.cvtColor(a, cv2.COLOR_BGR2GRAY), (5, 5), 0), 60, 160).astype(float)
    cells = np.array([[e[y * h // 4:(y + 1) * h // 4, x * w // 6:(x + 1) * w // 6].mean() for x in range(6)] for y in range(4)])
    edge_cv = float(cells.std() / cells.mean()) if cells.mean() else 9
    texture = edge_cv <= 0.27 and e.mean() >= 20
    pad = 0.04
    b = [max(0, b[0] - pad * w), max(0, b[1] - pad * h), min(w, b[2] + pad * w), min(h, b[3] + pad * h)]
    res[n] = {'w': w, 'h': h, 'kind': kind, 'roi': [round(float(b[0]) / w, 3), round(float(b[1]) / h, 3), round(float(b[2]) / w, 3), round(float(b[3]) / h, 3)],
              'fx': round(float(fx) / w * 100, 1), 'fy': round(float(fy) / h * 100, 1), 'faces': len(faces), 'people': len(people), 'fill': bool(texture), 'edgeCV': round(edge_cv, 2)}
    print(n, res[n])
json.dump(res, open(OUT, 'w'), indent=1)
