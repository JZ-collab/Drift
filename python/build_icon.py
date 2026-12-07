from pathlib import Path
import os
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")

from PIL import Image
from PySide6.QtCore import QSize
from PySide6.QtGui import QGuiApplication, QImage, QPainter
from PySide6.QtSvg import QSvgRenderer

root = Path(__file__).resolve().parents[1]
assets = Path(__file__).parent / "assets"
assets.mkdir(parents=True, exist_ok=True)
app = QGuiApplication([])
renderer = QSvgRenderer(str(root / "Sources/Drift/Resources/AppIcon.svg"))
image_qt = QImage(QSize(512, 512), QImage.Format.Format_ARGB32_Premultiplied)
image_qt.fill(0)
painter = QPainter(image_qt)
renderer.render(painter)
painter.end()
image_qt.save(str(assets / "drift.png"), "PNG")
image = Image.open(assets / "drift.png").convert("RGBA")
image.save(assets / "drift.ico", sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
