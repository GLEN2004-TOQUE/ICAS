"""Optional plain camera server. The ICAS app does not use this file.

The phone reads the YOLO page from `detection/yolo_web.py` on port 5001.
Do not run this at the same time. The two programs would fight over the camera.
"""

import cv2
from flask import Flask, Response

VIDEO_DEVICE = 0
PORT = 8080

app = Flask(__name__)
capture = cv2.VideoCapture(VIDEO_DEVICE)


def frames():
    while True:
        ok, frame = capture.read()
        if not ok:
            continue
        ok, encoded = cv2.imencode(
            ".jpg",
            frame,
            [int(cv2.IMWRITE_JPEG_QUALITY), 70],
        )
        if not ok:
            continue
        yield (
            b"--frame\r\n"
            b"Content-Type: image/jpeg\r\n\r\n" + encoded.tobytes() + b"\r\n"
        )


@app.route("/stream")
def stream():
    return Response(
        frames(),
        mimetype="multipart/x-mixed-replace; boundary=frame",
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=PORT, threaded=True)
