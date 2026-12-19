"""Tracker local de maos e cabeca para o Jardim do Colapso (V4 - Modo Camera).

Roda como processo auxiliar, dono da camera, usando MediaPipe (HandLandmarker +
FaceLandmarker). Envia os pontos por UDP em 127.0.0.1; nada sai da maquina.

Protocolo (ver tracker/PROTOCOLO.md):
  porta de dados (JSON, ~30 Hz, 127.0.0.1):
    {"t": ms, "ready": 1, "camera": idx}                 ao terminar de carregar
    {"t": ms, "err": "no_camera|no_model", "msg": ""}    erro fatal (encerra depois)
    {"t": ms, "asp": 1.3333,                             relacao x/y; x e z ja em altura
     "h": [{"l":"R","s":0.98,"p":[x,y,z,...]}],          maos: 21 pontos, imagem espelhada
     "f": {"ok":1,"m":[16 floats],                       rosto: matriz 4x4 (16 floats)
           "k":[[x,y],...]}}                             5 pontos-chave do rosto
  porta de preview (JPEG binario, ~15 Hz): frame 320x180 espelhado.
"""
import argparse
import ctypes
import json
import os
import socket
import sys
import time

os.environ.setdefault("GLOG_minloglevel", "2")

import cv2
import numpy as np
import mediapipe as mp
from mediapipe.tasks import python as mp_python
from mediapipe.tasks.python import vision

KEY_FACE_IDX = [10, 152, 234, 454, 1]  # testa, queixo, laterais do rosto, nariz

STILL_ACTIVE = 259


def parent_alive(pid):
    """True enquanto o processo do jogo (dono do tracker) estiver vivo."""
    if pid <= 0:
        return True
    try:
        k32 = ctypes.windll.kernel32
        h = k32.OpenProcess(0x1000, False, int(pid))  # PROCESS_QUERY_LIMITED_INFORMATION
        if not h:
            return False
        try:
            code = ctypes.c_ulong(0)
            if k32.GetExitCodeProcess(h, ctypes.byref(code)):
                return code.value == STILL_ACTIVE
            return True
        finally:
            k32.CloseHandle(h)
    except Exception:  # noqa: BLE001 - em outro SO cai no os.kill
        try:
            os.kill(int(pid), 0)
            return True
        except OSError:
            return False


def log(msg, path=""):
    line = "[tracker] " + msg
    print(line, flush=True)
    if path:
        try:
            with open(path, "a", encoding="utf-8") as f:
                f.write(time.strftime("%H:%M:%S ") + line + "\n")
        except OSError:
            pass


class Sender:
    def __init__(self, port, preview_port):
        self.data_addr = ("127.0.0.1", int(port))
        self.preview_addr = ("127.0.0.1", int(preview_port))
        self.data_sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.prev_sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)

    def send_json(self, obj):
        try:
            self.data_sock.sendto(json.dumps(obj, separators=(",", ":")).encode("utf-8"), self.data_addr)
        except OSError:
            pass

    def send_preview(self, jpg_bytes):
        try:
            self.prev_sock.sendto(jpg_bytes, self.preview_addr)
        except OSError:
            pass


def looks_color(frame):
    """Rejeita imagem cinza (ex.: camera IR do Windows Hello)."""
    small = frame[::8, ::8].astype(np.int16)
    b, g, r = small[:, :, 0], small[:, :, 1], small[:, :, 2]
    chroma = float(np.mean(np.abs(r - g) + np.abs(g - b)))
    return chroma > 3.0


def open_camera(preferred, width, height, fps, log_path):
    """Abre a camera colorida. preferred < 0 = varre 0..4 e prefere imagem colorida."""
    indices = [preferred] if preferred >= 0 else [0, 1, 2, 3, 4]
    fallback = None
    for idx in indices:
        for api_name, api in (("MSMF", cv2.CAP_MSMF), ("DSHOW", cv2.CAP_DSHOW)):
            cap = cv2.VideoCapture(idx, api)
            if not cap.isOpened():
                cap.release()
                continue
            cap.set(cv2.CAP_PROP_FRAME_WIDTH, width)
            cap.set(cv2.CAP_PROP_FRAME_HEIGHT, height)
            cap.set(cv2.CAP_PROP_FPS, fps)
            frame = None
            for _ in range(8):
                ok, fr = cap.read()
                if ok and fr is not None and fr.size > 0:
                    frame = fr
                else:
                    time.sleep(0.03)
            if frame is None:
                cap.release()
                continue
            color = looks_color(frame)
            log("camera idx=%d api=%s %dx%d color=%s" % (idx, api_name, frame.shape[1], frame.shape[0], color), log_path)
            if color:
                return cap, idx
            if fallback is None:
                fallback = (cap, idx)
            else:
                cap.release()
    if fallback is not None:
        return fallback
    return None, -1


def _delegate_value(name):
    if name == "gpu":
        return mp_python.BaseOptions.Delegate.GPU
    return mp_python.BaseOptions.Delegate.CPU


def build_models(model_dir, which):
    hand_path = os.path.join(model_dir, "hand_landmarker.task")
    face_path = os.path.join(model_dir, "face_landmarker.task")
    dv = _delegate_value(which)
    hand_opts = vision.HandLandmarkerOptions(
        base_options=mp_python.BaseOptions(model_asset_path=hand_path, delegate=dv),
        running_mode=vision.RunningMode.VIDEO,
        num_hands=2,
        min_hand_detection_confidence=0.5,
        min_hand_presence_confidence=0.5,
        min_tracking_confidence=0.5,
    )
    hand = vision.HandLandmarker.create_from_options(hand_opts)
    face_opts = vision.FaceLandmarkerOptions(
        base_options=mp_python.BaseOptions(model_asset_path=face_path, delegate=dv),
        running_mode=vision.RunningMode.VIDEO,
        num_faces=1,
        min_face_detection_confidence=0.5,
        min_face_presence_confidence=0.5,
        min_tracking_confidence=0.5,
        output_face_blendshapes=False,
        output_facial_transformation_matrixes=True,
    )
    face = vision.FaceLandmarker.create_from_options(face_opts)
    return hand, face


def load_models(model_dir, log_path, delegate="auto"):
    """Carrega os dois modelos. 'auto' tenta GPU (WebGPU) e cai para CPU se falhar."""
    hand_path = os.path.join(model_dir, "hand_landmarker.task")
    face_path = os.path.join(model_dir, "face_landmarker.task")
    for p in (hand_path, face_path):
        if not os.path.isfile(p):
            return None, None, "Arquivo de modelo ausente: " + p, ""
    order = ["gpu", "cpu"] if delegate == "auto" else [delegate]
    last_err = ""
    for which in order:
        try:
            hand, face = build_models(model_dir, which)
            log("modelos carregados de %s (delegate=%s)" % (model_dir, which), log_path)
            return hand, face, "", which
        except Exception as exc:  # noqa: BLE001 - erro vira mensagem para o jogo
            last_err = "%s (%s)" % (exc, which)
            if which == "gpu" and delegate == "auto":
                log("GPU indisponivel para o MediaPipe, usando CPU: %s" % (exc,), log_path)
                continue
    return None, None, "Falha ao carregar modelos: %s" % last_err, ""


ASP = 640.0 / 480.0  # atualizado em main() com a resolucao real; x vira unidade de altura


def pack_hand(hand_landmarks, handedness, asp):
    pts = []
    for lm in hand_landmarks:
        pts.extend((round(float(lm.x) * asp, 4), round(float(lm.y), 4), round(float(lm.z) * asp, 4)))
    label = "?"
    score = 0.0
    if handedness:
        cat = handedness[0]
        name = str(cat.category_name or "").lower()
        label = "L" if name.startswith("l") else ("R" if name.startswith("r") else "?")
        score = round(float(cat.score or 0.0), 3)
    return {"l": label, "s": score, "p": pts}


def pack_face(face_result, asp):
    f = {"ok": 0}
    lms = face_result.face_landmarks
    if lms and len(lms) > 0:
        pts = lms[0]
        f["ok"] = 1
        f["k"] = [[round(float(pts[i].x) * asp, 4), round(float(pts[i].y), 4)] for i in KEY_FACE_IDX]
        mats = face_result.facial_transformation_matrixes
        if mats is not None and len(mats) > 0:
            m = np.asarray(mats[0]).reshape(-1)
            f["m"] = [round(float(v), 4) for v in m[:16]]
    return f


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data-port", type=int, default=47610)
    ap.add_argument("--preview-port", type=int, default=47611)
    ap.add_argument("--camera", type=int, default=-1)
    ap.add_argument("--width", type=int, default=640)
    ap.add_argument("--height", type=int, default=480)
    ap.add_argument("--fps", type=int, default=30)
    ap.add_argument("--preview", type=int, default=1)
    ap.add_argument("--preview-fps", type=int, default=15)
    ap.add_argument("--preview-width", type=int, default=320)
    ap.add_argument("--model-dir", default="")
    ap.add_argument("--delegate", choices=["auto", "gpu", "cpu"], default="auto")
    ap.add_argument("--log", default="")
    ap.add_argument("--parent-pid", type=int, default=0)
    ap.add_argument("--max-seconds", type=float, default=0.0)
    ap.add_argument("--stats", type=int, default=1)
    ap.add_argument("--replay", default="")  # grava landmarks em arquivo JSONL (fixture) em vez de só enviar
    args = ap.parse_args()

    here = os.path.dirname(os.path.abspath(__file__))
    model_dir = args.model_dir or os.path.join(here, "models")
    log_path = args.log
    sender = Sender(args.data_port, args.preview_port)
    t0 = time.perf_counter()
    stats = {"frames": 0, "frames_win": 0, "infer_ms_win": 0.0, "last_report": t0, "bad_reads": 0}
    replay_file = None

    if args.replay:
        replay_file = open(args.replay, "w", encoding="utf-8")

    hand, face, err, delegate = load_models(model_dir, log_path, args.delegate)
    if err:
        log(err, log_path)
        sender.send_json({"t": 0, "err": "no_model", "msg": err})
        return 2

    cap, cam_idx = open_camera(args.camera, args.width, args.height, args.fps, log_path)
    if cap is None:
        msg = "Nenhuma camera disponivel (ou em uso por outro programa)."
        log(msg, log_path)
        sender.send_json({"t": 0, "err": "no_camera", "msg": msg})
        return 3

    log("pronto: camera=%d data=%d preview=%d fps_alvo=%d" % (cam_idx, args.data_port, args.preview_port, args.fps), log_path)
    sender.send_json({"t": 0, "ready": 1, "camera": cam_idx})

    global ASP
    frame = None
    while True:
        ok, fr = cap.read()
        if ok and fr is not None and fr.size > 0:
            frame = fr
            break
        time.sleep(0.02)
    ASP = float(frame.shape[1]) / float(frame.shape[0])
    log("resolucao real %dx%d (aspecto %.3f)" % (frame.shape[1], frame.shape[0], ASP), log_path)
    last_ts = -1
    preview_every = max(1, int(round(args.fps / max(1, args.preview_fps))))
    prev_w = args.preview_width
    frame_period = 1.0 / max(1, args.fps)
    next_frame = time.perf_counter()

    try:
        while True:
            ok, frame = cap.read()
            if not ok or frame is None:
                stats["bad_reads"] = stats.get("bad_reads", 0) + 1
                if stats["bad_reads"] > 45:
                    msg = "A camera parou de responder."
                    log(msg, log_path)
                    sender.send_json({"t": 0, "err": "no_camera", "msg": msg})
                    return 4
                time.sleep(0.01)
                continue
            stats["bad_reads"] = 0
            frame = cv2.flip(frame, 1)  # espelhado: a mao direita aparece do lado direito
            rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
            mp_img = mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(rgb))
            now = time.perf_counter()
            ts = int((now - t0) * 1000.0)
            if ts <= last_ts:
                ts = last_ts + 1
            last_ts = ts

            inf0 = time.perf_counter()
            try:
                hres = hand.detect_for_video(mp_img, ts)
                fres = face.detect_for_video(mp_img, ts)
            except Exception as exc:  # noqa: BLE001 - GPU pode falhar em runtime; cai para CPU
                if delegate != "cpu":
                    log("delegate %s falhou em runtime (%s); recriando em CPU" % (delegate, exc), log_path)
                    hand, face, err2, delegate = load_models(model_dir, log_path, "cpu")
                    if err2:
                        sender.send_json({"t": ts, "err": "no_model", "msg": err2})
                        return 2
                    continue
                raise
            infer_ms = (time.perf_counter() - inf0) * 1000.0

            hands = []
            if hres and hres.hand_landmarks:
                for i, hl in enumerate(hres.hand_landmarks):
                    hd = hres.handedness[i] if hres.handedness and i < len(hres.handedness) else None
                    hands.append(pack_hand(hl, hd, ASP))
            payload = {"t": ts, "asp": round(ASP, 4), "h": hands, "f": pack_face(fres, ASP) if fres else {"ok": 0}}
            sender.send_json(payload)
            if replay_file is not None:
                payload_saved = dict(payload)
                payload_saved["t"] = ts
                replay_file.write(json.dumps(payload_saved, separators=(",", ":")) + "\n")

            if args.preview and (stats["frames"] % preview_every) == 0:
                ph = int(round(frame.shape[0] * prev_w / max(1, frame.shape[1])))
                small = cv2.resize(frame, (prev_w, ph), interpolation=cv2.INTER_AREA)
                okj, jpg = cv2.imencode(".jpg", small, [int(cv2.IMWRITE_JPEG_QUALITY), 62])
                if okj:
                    sender.send_preview(jpg.tobytes())

            stats["frames"] += 1
            stats["frames_win"] += 1
            stats["infer_ms_win"] += infer_ms
            now2 = time.perf_counter()
            if now2 - stats["last_report"] >= 3.0:
                el = now2 - stats["last_report"]
                if args.stats:
                    log("fps=%.1f infer=%.1f ms maos=%d rosto=%d" % (
                        stats["frames_win"] / max(el, 1e-6),
                        stats["infer_ms_win"] / max(1, stats["frames_win"]),
                        len(hands), 1 if payload["f"].get("ok") else 0), log_path)
                stats["frames_win"] = 0
                stats["infer_ms_win"] = 0.0
                stats["last_report"] = now2
            next_frame += frame_period
            sleep = next_frame - time.perf_counter()
            if sleep > 0.001:
                time.sleep(min(sleep, 0.05))
            else:
                next_frame = time.perf_counter()
            if args.max_seconds > 0 and (time.perf_counter() - t0) >= args.max_seconds:
                break
            if args.parent_pid and (stats["frames"] % 15) == 0 and not parent_alive(args.parent_pid):
                log("processo do jogo encerrou; tracker saindo", log_path)
                break
    finally:
        cap.release()
        if replay_file is not None:
            replay_file.close()
        log("encerrado frames=%d" % stats["frames"], log_path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
