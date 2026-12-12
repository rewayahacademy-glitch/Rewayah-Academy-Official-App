"""Analyse des prises du directeur : une ligne par image (15 i/s) avec la pose de la tête, le regard, les paupières, le sourire,
les sourcils, la bouche, la place et la taille du visage, la luminosité. Sert à repérer les segments propres.

    python3 -I bibliotheque_analyse.py <sortie.json> <video> [<video> ...]

Écrit un JSON { "<nom du fichier sans extension>": [ {t, face, yaw, pitch, roll, bas, haut, gx, paup, souris, sourcil, bouche,
nx, ny, ipd, lum}, ... ] }. Modèle MediaPipe « face_landmarker.task » : variable MP_FACE (défaut /tmp/mp/face_landmarker.task ;
https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task).
gx > 0 : le regard va vers la GAUCHE de l'image de la prise (avant tout miroir).
"""
import json, math, os, subprocess, sys
import numpy as np
import mediapipe as mp
from mediapipe.tasks import python as mpp
from mediapipe.tasks.python import vision

FPS, W, H = 15, 540, 960
sortie, videos = sys.argv[1], sys.argv[2:]
opts = vision.FaceLandmarkerOptions(base_options=mpp.BaseOptions(model_asset_path=os.environ.get("MP_FACE", "/tmp/mp/face_landmarker.task")),
                                    output_face_blendshapes=True, output_facial_transformation_matrixes=True, running_mode=vision.RunningMode.IMAGE)
lm = vision.FaceLandmarker.create_from_options(opts)
res = {}
for v in videos:
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-i", v, "-vf", f"fps={FPS},scale={W}:{H}:force_original_aspect_ratio=increase,crop={W}:{H}", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], stdout=subprocess.PIPE)
    out, i = [], 0
    while True:
        b = p.stdout.read(W * H * 3)
        if len(b) < W * H * 3: break
        img = np.frombuffer(b, np.uint8).reshape(H, W, 3)
        r = lm.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=img))
        t = i / FPS; i += 1
        lum = float(img[::8, ::8].mean())
        if not r.face_landmarks: out.append(dict(t=t, face=0, lum=lum)); continue
        bs = {c.category_name: c.score for c in r.face_blendshapes[0]}
        M = np.array(r.facial_transformation_matrixes[0]); R = M[:3, :3]
        n = np.linalg.norm(R[:, 2])
        yaw = math.degrees(math.asin(max(-1, min(1, R[0, 2] / n)))); pitch = math.degrees(math.asin(max(-1, min(1, -R[1, 2] / n)))); roll = math.degrees(math.atan2(R[1, 0], R[0, 0]))
        L = r.face_landmarks[0]
        ipd = math.hypot(L[33].x - L[263].x, L[33].y - L[263].y)
        out.append(dict(t=t, face=1, yaw=yaw, pitch=pitch, roll=roll,
                        bas=(bs["eyeLookDownLeft"] + bs["eyeLookDownRight"]) / 2, haut=(bs["eyeLookUpLeft"] + bs["eyeLookUpRight"]) / 2,
                        gx=(bs["eyeLookOutRight"] + bs["eyeLookInLeft"] - bs["eyeLookOutLeft"] - bs["eyeLookInRight"]) / 2,
                        paup=(bs["eyeBlinkLeft"] + bs["eyeBlinkRight"]) / 2, souris=(bs["mouthSmileLeft"] + bs["mouthSmileRight"]) / 2,
                        sourcil=(bs["browInnerUp"] + bs["browOuterUpLeft"] + bs["browOuterUpRight"]) / 3, bouche=bs["jawOpen"],
                        nx=L[1].x, ny=L[1].y, ipd=ipd, lum=lum))
    res[os.path.splitext(os.path.basename(v))[0]] = out
    print(v, len(out), sum(o["face"] for o in out), flush=True)
json.dump(res, open(sortie, "w"))
