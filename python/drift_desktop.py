import ctypes
import ctypes.util
import os
import sys
from pathlib import Path
from typing import Optional

from PySide6.QtCore import Qt, QRect, QSize
from PySide6.QtGui import QIcon, QMovie, QPainter
from PySide6.QtWidgets import (
    QApplication,
    QFileDialog,
    QFrame,
    QHBoxLayout,
    QLabel,
    QMainWindow,
    QMessageBox,
    QPushButton,
    QVBoxLayout,
    QWidget,
)


def resource_path(name: str) -> str:
    root = Path(getattr(sys, "_MEIPASS", Path(__file__).parent))
    return str(root / "assets" / name)


class GifCanvas(QWidget):
    def __init__(self, path: str, parent=None):
        super().__init__(parent)
        self.movie = QMovie(path)
        self.movie.frameChanged.connect(self.update)
        self.movie.start()
        self.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents, True)

    def paintEvent(self, _event):
        frame = self.movie.currentPixmap()
        if frame.isNull():
            return
        source = QSize(frame.width(), frame.height())
        target = self.size()
        scaled = source.scaled(target, Qt.AspectRatioMode.KeepAspectRatioByExpanding)
        image = frame.scaled(scaled, Qt.AspectRatioMode.KeepAspectRatioByExpanding, Qt.TransformationMode.SmoothTransformation)
        x = max(0, (image.width() - target.width()) // 2)
        y = max(0, (image.height() - target.height()) // 2)
        painter = QPainter(self)
        painter.drawPixmap(QRect(0, 0, target.width(), target.height()), image, QRect(x, y, target.width(), target.height()))

    def stop(self):
        self.movie.stop()


class DesktopLayer:
    """Platform helpers that position a Qt window at the desktop layer."""

    @staticmethod
    def attach(window):
        if sys.platform == "win32":
            DesktopLayer._attach_windows(window)
        elif sys.platform.startswith("linux"):
            DesktopLayer._attach_x11(window)

    @staticmethod
    def _attach_windows(window):
        user32 = ctypes.windll.user32
        progman = user32.FindWindowW("Progman", None)
        result = ctypes.c_ulong()
        user32.SendMessageTimeoutW(progman, 0x052C, 0, 0, 0, 1000, ctypes.byref(result))

        class_name = ctypes.create_unicode_buffer(256)
        desktop_view = 0

        @ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)
        def find_desktop(hwnd, _lparam):
            nonlocal desktop_view
            user32.GetClassNameW(hwnd, class_name, 256)
            if class_name.value == "SHELLDLL_DefView":
                desktop_view = hwnd
                return False
            return True

        user32.EnumWindows(find_desktop, 0)
        worker = user32.FindWindowExW(0, desktop_view, "WorkerW", None) if desktop_view else 0
        if not worker:
            worker = progman
        user32.SetParent(int(window.winId()), worker)
        user32.SetWindowPos(int(window.winId()), 1, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010)

    @staticmethod
    def _attach_x11(window):
        if os.environ.get("XDG_SESSION_TYPE", "").lower() == "wayland":
            raise RuntimeError("Drift's Linux desktop layer currently requires an X11 session. Sign out and choose an X11 session to use animated wallpaper.")
        from Xlib import X, display, Xatom

        connection = display.Display()
        native = connection.create_resource_object("window", int(window.winId()))
        atom = connection.intern_atom
        native.change_property(atom("_NET_WM_WINDOW_TYPE"), Xatom.ATOM, 32, [atom("_NET_WM_WINDOW_TYPE_DESKTOP")])
        native.change_property(atom("_NET_WM_STATE"), Xatom.ATOM, 32, [
            atom("_NET_WM_STATE_BELOW"), atom("_NET_WM_STATE_STICKY"),
            atom("_NET_WM_STATE_SKIP_TASKBAR"), atom("_NET_WM_STATE_SKIP_PAGER"),
        ])
        native.configure(stack_mode=X.Below)
        connection.sync()
        connection.close()


class WallpaperWindow(QWidget):
    def __init__(self, screen, gif_path: str):
        super().__init__(None)
        self.screen = screen
        self.canvas = GifCanvas(gif_path)
        self.setWindowFlags(Qt.WindowType.FramelessWindowHint | Qt.WindowType.Tool)
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground, False)
        self.setGeometry(screen.geometry())
        if sys.platform.startswith("linux") and (
            os.environ.get("XDG_SESSION_TYPE", "").lower() == "wayland"
            or QApplication.platformName().lower().startswith("wayland")
        ):
            raise RuntimeError("Drift's Linux desktop layer currently requires an X11 session. Sign out and choose an X11 session to use animated wallpaper.")
        self.winId()
        DesktopLayer.attach(self)
        layout = QVBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)
        layout.addWidget(self.canvas)
        self.show()

    def closeEvent(self, event):
        self.canvas.stop()
        super().closeEvent(event)


class DriftWindow(QMainWindow):
    def __init__(self):
        super().__init__()
        self.wallpapers: list[WallpaperWindow] = []
        self.current_gif: Optional[str] = None
        self.setWindowTitle("Drift")
        self.setWindowIcon(QIcon(resource_path("drift.png")))
        self.setMinimumSize(590, 440)
        self.setStyleSheet("""
            QMainWindow, QWidget { background: #171b35; color: #f5f4ff; font-family: -apple-system, 'Segoe UI', sans-serif; }
            QLabel#subtitle, QLabel#status { color: #b9b9d1; }
            QFrame#preview { background: #242743; border: 1px solid #393d5d; border-radius: 16px; }
            QPushButton { color: #f8f7ff; background: #333653; border: 0; border-radius: 9px; padding: 11px 16px; font-weight: 600; }
            QPushButton#choose { color: #13223a; background: #81e8df; }
            QPushButton:hover { background: #474c70; }
            QPushButton#choose:hover { background: #a4f6ed; }
            QPushButton:disabled { color: #888ca5; background: #292c44; }
        """)

        root = QWidget()
        layout = QVBoxLayout(root)
        layout.setContentsMargins(26, 24, 26, 22)
        layout.setSpacing(15)

        title_row = QHBoxLayout()
        title = QLabel("✦  Drift")
        title.setStyleSheet("font-size: 25px; font-weight: 650; color: #a2f0e8;")
        title_row.addWidget(title)
        title_row.addStretch()
        self.live = QLabel("PAUSED")
        self.live.setStyleSheet("font-size: 11px; letter-spacing: 1px; color: #c5c7d6;")
        title_row.addWidget(self.live)
        layout.addLayout(title_row)

        subtitle = QLabel("A little motion for your desktop")
        subtitle.setObjectName("subtitle")
        layout.addWidget(subtitle)

        preview = QFrame()
        preview.setObjectName("preview")
        preview_layout = QVBoxLayout(preview)
        preview_layout.setContentsMargins(20, 26, 20, 26)
        preview_layout.addStretch()
        self.preview_title = QLabel("Your desktop, in motion")
        self.preview_title.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self.preview_title.setStyleSheet("font-size: 18px; font-weight: 600;")
        preview_layout.addWidget(self.preview_title)
        self.preview_detail = QLabel("Pick an animated GIF to set it as your wallpaper.")
        self.preview_detail.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self.preview_detail.setStyleSheet("color: #b9b9d1; font-size: 12px;")
        preview_layout.addWidget(self.preview_detail)
        preview_layout.addStretch()
        layout.addWidget(preview, 1)

        self.status = QLabel("Choose a GIF to get started")
        self.status.setObjectName("status")
        self.status.setStyleSheet("font-size: 11px;")
        layout.addWidget(self.status)

        buttons = QHBoxLayout()
        self.choose_button = QPushButton("＋  Choose GIF")
        self.choose_button.setObjectName("choose")
        self.choose_button.clicked.connect(self.choose_gif)
        self.play_button = QPushButton("▶  Play")
        self.play_button.setEnabled(False)
        self.play_button.clicked.connect(self.play)
        self.stop_button = QPushButton("■  Pause")
        self.stop_button.clicked.connect(self.pause)
        buttons.addWidget(self.choose_button, 2)
        buttons.addWidget(self.play_button, 1)
        buttons.addWidget(self.stop_button, 1)
        layout.addLayout(buttons)

        foot = QLabel("GIF wallpapers · All connected displays")
        foot.setStyleSheet("font-size: 10px; color: #8186a4;")
        layout.addWidget(foot)
        self.setCentralWidget(root)

    def choose_gif(self):
        path, _ = QFileDialog.getOpenFileName(self, "Choose an animated GIF", "", "GIF images (*.gif)")
        if path:
            self.current_gif = path
            self.preview_title.setText(Path(path).name)
            self.preview_detail.setText("Playing behind the desktop icons on every display.")
            self.play_button.setEnabled(True)
            self.play()

    def play(self):
        if not self.current_gif:
            return self.choose_gif()
        self.pause()
        try:
            self.wallpapers = [WallpaperWindow(screen, self.current_gif) for screen in QApplication.screens()]
        except Exception as error:
            self.pause()
            QMessageBox.warning(self, "Could not place wallpaper", str(error))
            return
        self.live.setText("LIVE")
        self.live.setStyleSheet("font-size: 11px; letter-spacing: 1px; color: #81e8a5;")
        self.status.setText("Animated wallpaper is running")

    def pause(self):
        for wallpaper in self.wallpapers:
            wallpaper.close()
        self.wallpapers.clear()
        self.live.setText("PAUSED")
        self.live.setStyleSheet("font-size: 11px; letter-spacing: 1px; color: #c5c7d6;")
        if self.current_gif:
            self.status.setText("Wallpaper paused")

    def closeEvent(self, event):
        self.pause()
        super().closeEvent(event)


if __name__ == "__main__":
    app = QApplication(sys.argv)
    app.setApplicationName("Drift")
    app.setWindowIcon(QIcon(resource_path("drift.png")))
    window = DriftWindow()
    window.show()
    sys.exit(app.exec())
