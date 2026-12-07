"""Fit a private multi-expression atlas from an owner's single-shot performance."""
import argparse
import json
import struct
from pathlib import Path

import cv2
import mediapipe as mp
import numpy as np
from mediapipe.tasks.python import vision


def track(path, model):
    video = cv2.VideoCapture(str(path))
    fps = video.get(cv2.CAP_PROP_FPS)
    options = vision.FaceLandmarkerOptions(
        base_options=mp.tasks.BaseOptions(model_asset_path=str(model)),
        running_mode=vision.RunningMode.VIDEO, output_face_blendshapes=True)
    result = []
    with vision.FaceLandmarker.create_from_options(options) as detector:
        index = 0
        while True:
            ok, frame = video.read()
            if not ok:
                break
            image = mp.Image(image_format=mp.ImageFormat.SRGB, data=cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))
            detection = detector.detect_for_video(image, round(index * 1000 / fps))
            if detection.face_landmarks:
                result.append(dict(i=index, pts=[(p.x, p.y, p.z) for p in detection.face_landmarks[0]],
                                   blend={b.category_name: b.score for b in detection.face_blendshapes[0]}))
            index += 1
    video.release()
    return result


def choose(frames):
    # Geometry gives a more reliable lip seal than 'jawOpen' alone.
    p = np.array([f['pts'] for f in frames])
    mouth = np.linalg.norm(p[:, 13, :2] - p[:, 14, :2], axis=1)
    width = np.linalg.norm(p[:, 61, :2] - p[:, 291, :2], axis=1)
    def feature(name):
        return np.array([f['blend'][name] for f in frames])
    blink = (feature('eyeBlinkLeft') + feature('eyeBlinkRight')) / 2
    furrow = feature('browDownLeft') + feature('browDownRight')
    smile = (feature('mouthSmileLeft') + feature('mouthSmileRight')) / 2
    brow = feature('browInnerUp')
    funnel = feature('mouthFunnel')
    opening = mouth / width
    scores = {
        'rest': -14 * opening - blink - .3 * brow - .25 * furrow,
        'blink': blink - .20 * brow - .12 * opening,
        'brow': brow - .6 * blink - .45 * opening,
        'serious': furrow - .3 * blink - .5 * opening,
        'smile': smile - .4 * blink - .15 * opening,
        'attend': -8 * opening - blink + .22 * brow,
        'open': opening - .12 * blink,
        'round': funnel - 2 * abs(opening - .22) - width,
        'wide': smile + width - 1.1 * abs(opening - .12),
    }
    # Listening uses a different real head pose, with sealed lips.
    scores['attend'] += np.clip((p[:, 1, 0] - np.median(p[:, 1, 0])) * -12, -.45, .45)
    return {name: frames[int(np.argmax(score))] for name, score in scores.items()}


def brown_wall(image):
    h, w = image.shape[:2]
    backdrop = np.median(image[:20, :], axis=(0, 1))
    distance = np.max(np.abs(image.astype(float) - backdrop), axis=2)
    # Replace only background-connected colour, retaining dark hair and shirt.
    count, labels = cv2.connectedComponents((distance < 26).astype(np.uint8))
    border = np.unique(np.r_[labels[0], labels[:, 0], labels[:, -1]])
    background = np.isin(labels, border[border != 0])
    alpha = cv2.GaussianBlur((~background).astype(np.float32), (5, 5), .95)[:, :, None]
    y, x = np.mgrid[:h, :w]
    light = np.exp(-((x/w-.27)**2 + (y/h-.25)**2) * 1.8)[:, :, None]
    wall = np.array([32, 43, 58]) + light * np.array([21, 23, 28])
    return np.uint8(image * alpha + wall * (1-alpha))


def triangles(positions, width, height):
    mesh = cv2.Subdiv2D((0, 0, width, height))
    for x, y in positions:
        mesh.insert((float(x), float(y)))
    indices = []
    for triangle in mesh.getTriangleList().reshape(-1, 3, 2):
        diff = np.sum((positions[None, :, :] - triangle[:, None, :]) ** 2, axis=2)
        found = np.argmin(diff, axis=1)
        if np.max(np.min(diff, axis=1)) < .1 and len(set(found)) == 3:
            indices.extend(int(i) for i in found)
    return indices


def fit(video_path, frames, output, teeth=None):
    chosen = choose(frames)
    video = cv2.VideoCapture(str(video_path))
    w, h = int(video.get(3)), int(video.get(4))
    top = int(max(0, min(f['pts'][10][1] for f in chosen.values())-.14)*h)
    scale = min(1, 600/w)
    width, height = round(w*scale), round((h-top)*scale)
    faces, raw, shapes = {}, {}, {}
    # Include inner lip and eyelid boundaries and stable anchors across the face.
    connections = vision.FaceLandmarksConnections
    ids = sorted({n for edges in (
        connections.FACE_LANDMARKS_CONTOURS, connections.FACE_LANDMARKS_LEFT_IRIS,
        connections.FACE_LANDMARKS_RIGHT_IRIS) for e in edges for n in (e.start,e.end)}
        | {1,2,4,5,98,327,168,205,425,50,280,101,330,123,352,187,411,214,434})
    for name, frame in chosen.items():
        video.set(cv2.CAP_PROP_POS_FRAMES, frame['i'])
        ok, image = video.read()
        if not ok: raise ValueError('Reference frame could not be read')
        pts = (np.array(frame['pts'])[:, :2] * [w,h] - [0,top])*[width/w,height/(h-top)]
        faces[name] = pts
        raw[name] = cv2.resize(image[top:], (width,height), interpolation=cv2.INTER_AREA)
    video.release()
    if teeth:
        # Retain the owner's actual dental pixels for the visible-tooth smile.
        src_image, src_quad = teeth
        dest = faces['wide'][[78,13,308,14]].astype(np.float32)
        matrix = cv2.getPerspectiveTransform(src_quad, dest)
        mapped = cv2.warpPerspective(src_image, matrix,(width,height))
        mask = np.zeros((height,width),np.uint8)
        cv2.fillConvexPoly(mask,np.int32(dest),255)
        mask = cv2.GaussianBlur(cv2.erode(mask,np.ones((3,3),np.uint8)),(3,3),.65)[:,:,None]/255
        raw['wide'] = np.uint8(mapped*mask+raw['wide']*(1-mask))
    base = cv2.cvtColor(raw['rest'], cv2.COLOR_BGR2GRAY)
    chin = faces['rest'][152,1]
    support = np.zeros_like(base)
    support[int(chin):] = 255
    support[:int(faces['rest'][10,1])] = 255
    corners = cv2.goodFeaturesToTrack(base, 80, .018, width*.037, mask=support)
    anchors = np.float32(corners).reshape(-1,2)
    edges = np.float32([(0,0),(width//2,0),(width-1,0),(width-1,height//2),
                        (width-1,height-1),(width//2,height-1),(0,height-1),(0,height//2)])
    data = []
    for name, image in raw.items():
        target = cv2.cvtColor(image,cv2.COLOR_BGR2GRAY)
        moved, valid, _ = cv2.calcOpticalFlowPyrLK(base,target,anchors,None)
        back, back_ok, _ = cv2.calcOpticalFlowPyrLK(target,base,moved,None)
        keep = (valid.ravel()>0) & (back_ok.ravel()>0) & (np.linalg.norm(back-anchors,axis=1)<2)
        moved = np.where(keep[:,None],moved,anchors)
        pos = np.vstack([faces[name][ids], moved, edges]).clip([0,0],[width-1,height-1])
        shapes[name] = pos
        ok, encoded = cv2.imencode('.jpg',brown_wall(image),[cv2.IMWRITE_JPEG_QUALITY,91])
        if not ok: raise ValueError('Unable to encode expression texture')
        data.append((name, encoded.tobytes()))
    ref = np.mean(list(shapes.values()), axis=0)
    tri = triangles(ref, width, height)
    # Lower-face textures meet the upper-face textures across the cheeks. Neck
    # and shoulders follow the selected whole-head pose, independently of speech.
    face = faces['rest']
    blend = np.clip((face[ids,1]-face[1,1]) / max(1,face[13,1]-face[1,1]),0,1)
    lower = np.r_[blend,np.zeros(len(anchors)+len(edges))]
    header = dict(version=1,width=width,height=height,triangles=tri,lower=lower.round(4).tolist(),
                  chin=float(chin),center=float(face[1,0]),
                  poses=[dict(name=n,size=len(b),xy=shapes[n].round(2).ravel().tolist()) for n,b in data])
    header = json.dumps(header,separators=(',',':')).encode()
    with output.open('wb') as f:
        f.write(b'BCA1'+struct.pack('>I',len(header))+header)
        for _,blob in data: f.write(blob)
    output.chmod(0o600)
    print('Source frame indices:', {n:f['i'] for n,f in chosen.items()})
    print('Fitted',len(ref),'landmarks and',len(tri)//3,'triangles')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--video',type=Path,required=True)
    parser.add_argument('--model',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--teeth-reference',type=Path)
    args=parser.parse_args()
    teeth=None
    if args.teeth_reference:
        ref=cv2.imread(str(args.teeth_reference))
        with vision.FaceLandmarker.create_from_options(vision.FaceLandmarkerOptions(
            base_options=mp.tasks.BaseOptions(model_asset_path=str(args.model)))) as detector:
            detection=detector.detect(mp.Image(image_format=mp.ImageFormat.SRGB,
                                      data=cv2.cvtColor(ref,cv2.COLOR_BGR2RGB)))
        if len(detection.face_landmarks)!=1: raise ValueError('Expected one face in teeth reference')
        pts=np.float32([(p.x*ref.shape[1],p.y*ref.shape[0]) for p in detection.face_landmarks[0]])
        quad=pts[[78,13,308,14]]
        if np.linalg.norm(quad[1]-quad[3])<8: raise ValueError('Teeth reference needs a visible open smile')
        teeth=(ref,quad)
    fit(args.video,track(args.video,args.model),args.output,teeth)
