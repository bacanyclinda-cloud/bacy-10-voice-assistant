"""Fit private portrait geometry locally. Only generic source belongs in Git."""
import argparse
import json
from pathlib import Path
import struct
import zlib

import cv2
import mediapipe as mp
import numpy as np
from mediapipe.tasks.python import vision

COLUMNS, ROWS = 32, 42
PNG = b"\x89PNG\r\n\x1a\n"
FACE_OVAL = [
    10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288,
    397, 365, 379, 378, 400, 377, 152, 148, 176, 149, 150, 136,
    172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109,
]


def rgb_frame(bgr):
    return mp.Image(image_format=mp.ImageFormat.SRGB,
                    data=cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB))


def fit_geometry(points, aspect):
    anchors = [points[i, :2].tolist() for i in [468, 473, 61, 291, 13, 14, 152, 1]]
    oval = points[FACE_OVAL, :2].astype(np.float32)
    center, chin = points[1, 0], points[152, 1]
    temple_depth = np.mean(points[[234, 454], 2])
    samples = points[:468, :2]
    # Relative facial depth is inferred from one view. The outer head and neck
    # use tapered support so the motion joins attached shoulders.
    depth = []
    for row in range(ROWS + 1):
        for column in range(COLUMNS + 1):
            x, y = column / COLUMNS, row / ROWS
            distances = np.sum((samples - (x, y)) ** 2, axis=1)
            nearby = np.argpartition(distances, 7)[:8]
            weights = 1 / (distances[nearby] + .00012)
            sample = np.average(points[nearby, 2], weights=weights)
            edge = cv2.pointPolygonTest(oval, (x, y), True)
            confidence = np.clip((edge + .055) / .085, 0, 1)
            inferred = np.clip((temple_depth - sample) * aspect * .68, -.035, .26)
            scalp = .07 * max(0, 1 - ((x-center)/.325)**2 - ((y-.23)/.25)**2)
            neck = .082 * max(0, 1 - ((x-center)/.224)**2 - ((y-chin-.11)/.18)**2)
            depth.append(round(float(confidence * inferred + (1-confidence) * (scalp+neck)), 5))
    return {"version": 1, "anchors": [[round(v, 5) for v in p] for p in anchors],
            "depth": depth}


def oral_texture(image, lip):
    """Warp only the visible inner mouth. No rest-of-face pixels are used."""
    target = np.float32([[0, 15], [55, 0], [111, 15], [55, 32]])
    warp = cv2.getPerspectiveTransform(lip.astype(np.float32), target)
    crop = cv2.warpPerspective(image, warp, (112, 33))
    mask = np.zeros(crop.shape[:2], np.uint8)
    cv2.fillConvexPoly(mask, target.astype(np.int32), 255)
    # Feather inward so pixels beyond the inner mouth cannot leak into the rig.
    crop = cv2.cvtColor(crop, cv2.COLOR_BGR2BGRA)
    crop[:, :, 3] = cv2.bitwise_and(
        cv2.GaussianBlur(mask, (5, 5), .95), mask)
    crop[crop[:, :, 3] == 0, :3] = 0
    return crop


def teeth_from_reference(file, base):
    photo = cv2.imread(str(file))
    if photo is None:
        raise ValueError("Could not open the teeth reference")
    with vision.FaceLandmarker.create_from_options(
            vision.FaceLandmarkerOptions(base_options=base)) as tracker:
        result = tracker.detect(rgb_frame(photo))
    if len(result.face_landmarks) != 1:
        raise ValueError("The teeth reference must contain one clear face")
    landmarks = np.array([(p.x, p.y) for p in result.face_landmarks[0]])
    lip = landmarks[[78, 13, 308, 14]] * (photo.shape[1], photo.shape[0])
    if np.linalg.norm(lip[2] - lip[0]) < 25 or np.linalg.norm(lip[3] - lip[1]) < 8:
        raise ValueError("The teeth reference must clearly show an open smile")
    return oral_texture(photo, lip)


def isolate_portrait(frame, model):
    opts = vision.ImageSegmenterOptions(
        base_options=mp.tasks.BaseOptions(model_asset_path=str(model)),
        output_confidence_masks=True, output_category_mask=False)
    with vision.ImageSegmenter.create_from_options(opts) as segmenter:
        masks = segmenter.segment(rgb_frame(frame)).confidence_masks
        if len(masks) not in (1, 2):
            raise ValueError("Expected a binary selfie segmentation model")
        confidence = masks[-1].numpy_view().copy()
    # Keep original RGB pixels. The background is composited by Android.
    alpha = np.clip((confidence - .15) / .70, 0, 1)
    if alpha.shape != frame.shape[:2]:
        alpha = cv2.resize(alpha, (frame.shape[1], frame.shape[0]))
    if not .15 < float(np.mean(alpha > .7)) < .9:
        raise ValueError("The portrait foreground could not be isolated reliably")
    portrait = cv2.cvtColor(frame, cv2.COLOR_BGR2BGRA)
    portrait[:, :, 3] = (alpha * 255).astype(np.uint8)
    portrait[portrait[:, :, 3] == 0, :3] = 0
    return portrait


def read_motion(video, options, mouth_frame=None):
    capture = cv2.VideoCapture(str(video))
    fps = capture.get(cv2.CAP_PROP_FPS)
    if fps <= 0:
        raise ValueError("Could not open movement reference")
    data = []
    mouth = None
    best_mouth = 0.0
    last_ms = -1
    with vision.FaceLandmarker.create_from_options(options) as tracker:
        index = 0
        while True:
            ok, image = capture.read()
            if not ok:
                break
            ms = max(last_ms + 1, round(capture.get(cv2.CAP_PROP_POS_MSEC)))
            if ms == 0 or (ms == last_ms + 1 and index):
                ms = max(ms, round(index * 1000 / fps))
            last_ms = ms
            index += 1
            result = tracker.detect_for_video(rgb_frame(image), ms)
            if not result.face_landmarks:
                continue
            transform = result.facial_transformation_matrixes[0][:3, :3]
            transform /= np.linalg.norm(transform, axis=0)
            data.append({
                "ms": ms,
                "yaw": float(np.arcsin(np.clip(-transform[2, 0], -1, 1))),
                "pitch": float(np.arctan2(transform[2, 1], transform[2, 2])),
                "roll": float(np.arctan2(transform[1, 0], transform[0, 0])),
                **{s.category_name: round(s.score, 4) for s in result.face_blendshapes[0]},
            })
            landmarks = np.array([(p.x, p.y) for p in result.face_landmarks[0]])
            lip = landmarks[[78, 13, 308, 14]] * (image.shape[1], image.shape[0])
            width = np.linalg.norm(lip[2] - lip[0])
            height = np.linalg.norm(lip[3] - lip[1])
            if width < 25 or height < 8:
                continue
            target = np.float32([[0, 15], [55, 0], [111, 15], [55, 32]])
            warp = cv2.getPerspectiveTransform(lip.astype(np.float32), target)
            candidate = cv2.warpPerspective(image, warp, (112, 33))
            hsv = cv2.cvtColor(candidate[6:15, 40:72], cv2.COLOR_BGR2HSV)
            visible_upper_teeth = np.mean((hsv[:, :, 1] < 80) & (hsv[:, :, 2] > 133))
            score = min(height / width, .42) + visible_upper_teeth * .42 - abs(data[-1]["yaw"]) * .25
            if (mouth_frame is None and score > best_mouth) or index - 1 == mouth_frame:
                best_mouth = score
                mask = np.zeros(candidate.shape[:2], np.uint8)
                cv2.fillConvexPoly(mask, target.astype(np.int32), 255)
                candidate = cv2.cvtColor(candidate, cv2.COLOR_BGR2BGRA)
                candidate[:, :, 3] = cv2.GaussianBlur(mask, (5, 5), .95)
                mouth = candidate
    capture.release()
    return data, mouth


def cut_black_background(frame):
    # Only near-black components connected to the top belong to the backdrop.
    dark = (np.max(frame, axis=2) < 16).astype(np.uint8)
    _, labels = cv2.connectedComponents(dark)
    border = np.unique(labels[0])
    backdrop = np.isin(labels, border[border != 0])
    alpha = cv2.GaussianBlur((~backdrop).astype(np.uint8) * 255, (3, 3), .63)
    portrait = cv2.cvtColor(frame, cv2.COLOR_BGR2BGRA)
    portrait[:, :, 3] = alpha
    return portrait


def write_png(output, frame, profile):
    encoded, buffer = cv2.imencode(".png", frame)
    if not encoded:
        raise ValueError("Portrait could not be encoded")
    data = buffer.tobytes()
    assert data.startswith(PNG) and data[12:16] == b"IHDR"
    payload = json.dumps(profile, separators=(",", ":")).encode()
    if len(payload) > 32768:
        raise ValueError("Portrait profile is too large")
    chunk = b"baCY" + payload
    output.write_bytes(data[:33] + struct.pack(">I", len(payload)) + chunk +
                       struct.pack(">I", zlib.crc32(chunk)) + data[33:])
    output.chmod(0o600)


def main():
    import base64
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--portrait", required=True, type=Path)
    parser.add_argument("--model", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--video", type=Path)
    parser.add_argument("--motion", type=Path)
    parser.add_argument("--mouth-frame", type=int)
    parser.add_argument("--teeth-reference", type=Path)
    background = parser.add_mutually_exclusive_group()
    background.add_argument("--remove-black-background", action="store_true")
    background.add_argument("--selfie-segmenter", type=Path)
    args = parser.parse_args()
    image = cv2.imread(str(args.portrait))
    if image is None:
        raise ValueError("Could not open portrait")
    h, w = image.shape[:2]
    if max(h, w) > 1280:
        scale = 1280 / max(h, w)
        image = cv2.resize(image, (round(w * scale), round(h * scale)),
                           interpolation=cv2.INTER_AREA)
        h, w = image.shape[:2]
    base = mp.tasks.BaseOptions(model_asset_path=str(args.model))
    with vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(
            base_options=base)) as tracker:
        result = tracker.detect(rgb_frame(image))
    if len(result.face_landmarks) != 1:
        raise ValueError("The frontal portrait must contain one visible face")
    points = np.array([(p.x, p.y, p.z) for p in result.face_landmarks[0]])
    profile = fit_geometry(points, w/h)
    mouth = None
    if args.video:
        data, mouth = read_motion(args.video, vision.FaceLandmarkerOptions(
            base_options=base, running_mode=vision.RunningMode.VIDEO,
            output_face_blendshapes=True, output_facial_transformation_matrixes=True), args.mouth_frame)
        if args.motion:
            args.motion.write_text(json.dumps(data, separators=(",", ":")))
            args.motion.chmod(0o600)
        print(f"Tracked motion in {len(data)} frames.")
    if args.teeth_reference:
        mouth = teeth_from_reference(args.teeth_reference, base)
    if mouth is not None:
        ok, encoded = cv2.imencode(".png", cv2.resize(
            mouth, (96, 28), interpolation=cv2.INTER_AREA),
            [cv2.IMWRITE_PNG_COMPRESSION, 9])
        if ok:
            profile["mouth"] = base64.b64encode(encoded).decode()
            print("Oral texture fitted from the supplied reference.")
    if args.selfie_segmenter:
        image = isolate_portrait(image, args.selfie_segmenter)
    elif args.remove_black_background:
        image = cut_black_background(image)
    write_png(args.output, image, profile)
    print(f"Private depth-fitted PNG written with {len(profile['depth'])} surface vertices.")


if __name__ == "__main__":
    main()
