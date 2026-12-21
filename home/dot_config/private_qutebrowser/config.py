# ===========================================================================
# Requirements
# ===========================================================================

# This configuration depends on the following external tools/packages:
# - python-adblock        : Brave's adblock (python-adblock library)
# - python-beautifulsoup4 : HTML parsing (openfeeds userscript)
# - python-pyperclip      : Clipboard access (qute-code-hint userscript)
# - python-requests       : HTTP client (qute-translate-popup userscript)
# - fuzzel                : Menu backend (gopass-menu, qute-downloads)
# - gopass                : Password store (gopass-menu)
# - hyprctl, jq           : Active window check (gopass-menu)
# - qrencode              : QR code generation (qr userscript)
# - wl-clipboard          : Clipboard access (acb-add-rule userscript)
# - wtype                 : Autotype (gopass-menu)

from urllib.parse import urlsplit

from qutebrowser import app as qutebrowser_app
from qutebrowser.api import cmdutils
from qutebrowser.commands import runners
from qutebrowser.completion import completiondelegate as qute_completiondelegate
from qutebrowser.config import config as qute_config
from qutebrowser.config.config import ConfigContainer
from qutebrowser.config.configfiles import ConfigAPI
from qutebrowser.mainwindow import mainwindow as qute_mainwindow
from qutebrowser.mainwindow import prompt as qute_prompt_module
from qutebrowser.misc import objects
from qutebrowser.qt.core import QEvent, QObject, QRect, QRectF, Qt
from qutebrowser.qt.gui import (
    QAbstractTextDocumentLayout,
    QColor,
    QIcon,
    QPalette,
)
from qutebrowser.qt.widgets import QApplication, QMenu, QSizePolicy, QStyle, QTreeView
from qutebrowser.utils import message, objreg

# ===========================================================================
# Avoiding errors
# ===========================================================================

# ---------------------------------------------------------------------------
# Linter errors
# ---------------------------------------------------------------------------

# Additional info:
# https://github.com/qutebrowser/qutebrowser/blob/main/doc/help/configuring.asciidoc#avoiding-flake8-errors
# pylint: disable=C0111,E0602,C0103
c: ConfigContainer = c  # type: ignore  # noqa: F821, PLW0127
config: ConfigAPI = config  # type: ignore  # noqa: F821, PLW0127

# ===========================================================================
# Autoconfig
# ===========================================================================

# Load autoconfig first so this file takes precedence.
config.load_autoconfig()

# ===========================================================================
# Theme
# ===========================================================================

config.source("gruvbox.py")

# ===========================================================================
# UI patches
# ===========================================================================


def _blend_color(foreground, background, alpha):
    fg = QColor(foreground)
    bg = QColor(background)
    return QColor(
        round(fg.red() * alpha + bg.red() * (1 - alpha)),
        round(fg.green() * alpha + bg.green() * (1 - alpha)),
        round(fg.blue() * alpha + bg.blue() * (1 - alpha)),
    ).name()


def _qss_border_color():
    return qute_config.val.colors.completion.category.border.top


def _scrollbar_qss():
    colors = qute_config.val.colors
    background = colors.prompts.bg
    base = colors.completion.scrollbar.fg
    thumb = _blend_color(base, background, 0.45)
    thumb_hover = _blend_color(base, background, 0.62)
    return f"""
        QScrollBar:vertical {{
            width: 6px;
            background: transparent;
            border: none;
            margin: 0px;
        }}
        QScrollBar::handle:vertical {{
            background: {thumb};
            border: none;
            border-radius: 0px;
            min-height: 20px;
        }}
        QScrollBar::handle:vertical:hover {{
            background: {thumb_hover};
        }}
        QScrollBar::add-line:vertical, QScrollBar::sub-line:vertical {{
            height: 0px;
            background: none;
            border: none;
        }}
        QScrollBar::add-page:vertical, QScrollBar::sub-page:vertical {{
            background: transparent;
        }}
        QScrollBar:horizontal {{
            height: 6px;
            background: transparent;
            border: none;
            margin: 0px;
        }}
        QScrollBar::handle:horizontal {{
            background: {thumb};
            border: none;
            border-radius: 0px;
            min-width: 20px;
        }}
        QScrollBar::handle:horizontal:hover {{
            background: {thumb_hover};
        }}
        QScrollBar::add-line:horizontal, QScrollBar::sub-line:horizontal {{
            width: 0px;
            background: none;
            border: none;
        }}
        QScrollBar::add-page:horizontal, QScrollBar::sub-page:horizontal {{
            background: transparent;
        }}
    """


# Hide icons in Qt menus, and clear them from QMenu actions so Qt does not
# reserve a left icon column.
def _clear_menu_icons(menu):
    for action in menu.actions():
        submenu = action.menu()
        if submenu is not None:
            _clear_menu_icons(submenu)
        if not action.icon().isNull():
            action.setIcon(QIcon())


def _menu_stylesheet():
    colors = qute_config.val.colors.contextmenu
    border = _qss_border_color()
    return f"""
        QMenu {{
            background-color: {colors.menu.bg};
            color: {colors.menu.fg};
            border: 1px solid {border};
            padding: 4px 0px;
        }}
        QMenu::item {{
            padding: 4px 14px 4px 10px;
            background-color: transparent;
        }}
        QMenu::item:selected {{
            background-color: {colors.selected.bg};
            color: {colors.selected.fg};
        }}
        QMenu::item:disabled {{
            background-color: {colors.disabled.bg};
            color: {colors.disabled.fg};
        }}
        QMenu::icon {{
            width: 0px;
        }}
        QMenu::separator {{
            height: 1px;
            background: {border};
            margin: 4px 8px;
        }}
    """


class _MenuIconFilter(QObject):
    def eventFilter(self, obj, event):
        if isinstance(obj, QMenu) and event.type() in (
            QEvent.Type.Polish,
            QEvent.Type.Show,
        ):
            _clear_menu_icons(obj)
            qss = _menu_stylesheet()
            if obj.styleSheet() != qss:
                obj.setStyleSheet(qss)
        return False


class _PromptTreeFilter(QObject):
    ITEM_QSS = "QTreeView::item { padding: 0px; margin: 0px; border: 0px; }"
    TREE_HEIGHT = 132

    def eventFilter(self, obj, event):
        if isinstance(obj, QTreeView) and event.type() in (
            QEvent.Type.Polish,
            QEvent.Type.Show,
        ):
            parent = obj.parentWidget()
            in_prompt = False
            while parent is not None:
                if parent.objectName() == "PromptContainer":
                    in_prompt = True
                    break
                parent = parent.parentWidget()
            if not in_prompt:
                return False
            if obj.rootIsDecorated() or obj.indentation() != 0:
                obj.setRootIsDecorated(False)
                obj.setIndentation(0)
            if obj.horizontalScrollBarPolicy() != Qt.ScrollBarPolicy.ScrollBarAlwaysOff:
                obj.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
            scrollbar_qss = _scrollbar_qss()
            qss = self.ITEM_QSS + scrollbar_qss
            if obj.styleSheet() != qss:
                obj.setStyleSheet(qss)
            for scrollbar in (
                obj.verticalScrollBar(),
                obj.horizontalScrollBar(),
            ):
                if scrollbar is not None and scrollbar.styleSheet() != scrollbar_qss:
                    scrollbar.setStyleSheet(scrollbar_qss)
            if obj.height() != self.TREE_HEIGHT:
                obj.setFixedHeight(self.TREE_HEIGHT)
        return False


def _tooltip_stylesheet():
    colors = qute_config.val.colors.tooltip
    border = _qss_border_color()
    rules = []
    if colors.bg:
        rules.append(f"background-color: {colors.bg};")
    if colors.fg:
        rules.append(f"color: {colors.fg};")
    rules.append(f"border: 1px solid {border};")
    rules.append("border-radius: 0px;")
    rules.append("padding: 0px 2px;")
    tooltip_rules = " ".join(rules)
    return (
        f"QToolTip {{ {tooltip_rules} }} "
        f"QWidget#PromptContainer {{ border: 1px solid {border}; }}"
    )


class _TooltipFilter(QObject):
    def eventFilter(self, obj, event):
        if obj.metaObject().className() == "QTipLabel" and event.type() in (
            QEvent.Type.Polish,
            QEvent.Type.Show,
        ):
            colors = qute_config.val.colors.tooltip
            border = _qss_border_color()
            qss = (
                "QLabel { "
                f"background-color: {colors.bg}; "
                f"color: {colors.fg}; "
                f"border: 1px solid {border}; "
                "border-radius: 0px; "
                "padding: 0px 2px; "
                "}"
            )
            if obj.styleSheet() != qss:
                obj.setStyleSheet(qss)
                obj.adjustSize()
        return False


def _configure_qapp(app):
    app.setAttribute(Qt.ApplicationAttribute.AA_DontShowIconsInMenus, True)
    app.setStyleSheet(_tooltip_stylesheet())
    if getattr(qutebrowser_app, "_qute_menu_filter", None) is None:
        menu_filter = _MenuIconFilter(app)
        app.installEventFilter(menu_filter)
        qutebrowser_app._qute_menu_filter = menu_filter  # type: ignore
    old_prompt_filter = getattr(qutebrowser_app, "_qute_prompt_tree_filter", None)
    if old_prompt_filter is not None:
        app.removeEventFilter(old_prompt_filter)
    prompt_tree_filter = _PromptTreeFilter(app)
    app.installEventFilter(prompt_tree_filter)
    qutebrowser_app._qute_prompt_tree_filter = prompt_tree_filter  # type: ignore
    old_tooltip_filter = getattr(qutebrowser_app, "_qute_tooltip_filter", None)
    if old_tooltip_filter is not None:
        app.removeEventFilter(old_tooltip_filter)
    tooltip_filter = _TooltipFilter(app)
    app.installEventFilter(tooltip_filter)
    qutebrowser_app._qute_tooltip_filter = tooltip_filter  # type: ignore


if not getattr(qutebrowser_app.Application, "_qute_menu_configured", False):
    _application_init = qutebrowser_app.Application.__init__

    def _init_application(self, *args, **kwargs):
        _application_init(self, *args, **kwargs)
        _configure_qapp(self)

    qutebrowser_app.Application.__init__ = _init_application
    qutebrowser_app.Application._qute_menu_configured = True  # type: ignore

_qapp = QApplication.instance()
if _qapp is not None:
    _configure_qapp(_qapp)

# Prompt overlay: max width 660px, min width 560px for compact prompts,
# centered both horizontally and vertically.
_PROMPT_MAX_WIDTH = 660
_PROMPT_MIN_WIDTH = 560

_orig_update_overlay_geometry = getattr(
    qute_mainwindow.MainWindow,
    "_qute_original_update_overlay_geometry",
    qute_mainwindow.MainWindow._update_overlay_geometry,
)
qute_mainwindow.MainWindow._qute_original_update_overlay_geometry = (  # type: ignore
    _orig_update_overlay_geometry
)


def _update_overlay_geometry(self, widget, centered, padding):
    if widget.objectName() == "PromptContainer" and widget.isVisible():
        size_hint = widget.sizeHint()
        if widget.sizePolicy().horizontalPolicy() == QSizePolicy.Policy.Expanding:
            width = min(_PROMPT_MAX_WIDTH, self.width() - 2 * padding)
        else:
            width = min(
                max(size_hint.width(), _PROMPT_MIN_WIDTH),
                _PROMPT_MAX_WIDTH,
                self.width() - 2 * padding,
            )
        height = size_hint.height()
        if widget.hasHeightForWidth():
            height_for_width = widget.heightForWidth(width)
            if height_for_width > 0:
                height = height_for_width
        height = min(height, self.height() - 2 * padding)
        left = (self.width() - width) // 2
        top = (self.height() - height) // 2
        top = max(padding, min(top, self.height() - padding - height))
        rect = QRect(left, top, width, height)
        if rect.isValid():
            widget.setGeometry(rect)
        return
    _orig_update_overlay_geometry(self, widget, centered, padding)


qute_mainwindow.MainWindow._update_overlay_geometry = _update_overlay_geometry

# Move key hints to the bottom of filename/download prompts.
_orig_filename_init_fileview = getattr(
    qute_prompt_module.FilenamePrompt,
    "_qute_original_init_fileview",
    qute_prompt_module.FilenamePrompt._init_fileview,
)
qute_prompt_module.FilenamePrompt._qute_original_init_fileview = (  # type: ignore
    _orig_filename_init_fileview
)


def _filename_init_fileview(self):
    _orig_filename_init_fileview(self)
    key_grid = getattr(self, "_key_grid", None)
    if key_grid is None:
        return
    for i in range(self._vbox.count()):
        item = self._vbox.itemAt(i)
        if item is not None and item.layout() is key_grid:
            taken = self._vbox.takeAt(i)
            self._vbox.addItem(taken)
            return


qute_prompt_module.FilenamePrompt._init_fileview = _filename_init_fileview

for _window in objreg.window_registry.values():
    _prompt_container = getattr(_window, "_prompt_container", None)
    if _prompt_container is None:
        continue
    old_slot = getattr(_prompt_container, "_qute_geometry_slot", None)
    if old_slot is not None:
        try:
            _prompt_container.update_geometry.disconnect(old_slot)
        except (TypeError, RuntimeError):
            pass
    slot = lambda w=_window: _update_overlay_geometry(w, w._prompt_container, True, 10)
    _prompt_container.update_geometry.connect(slot)
    _prompt_container._qute_geometry_slot = slot
    if _prompt_container.isVisible():
        _update_overlay_geometry(_window, _prompt_container, True, 10)


# Keep column colors for selected completion rows; use the selected color for
# the second column only.
def _draw_completion_textdoc(self, rect, col):
    assert self._painter is not None
    assert self._doc is not None
    assert self._opt is not None

    clip = QRectF(0, 0, rect.width(), rect.height())
    self._painter.save()

    if self._opt.state & QStyle.StateFlag.State_Selected:
        colors = qute_config.cache["colors.completion.fg"]
        if col == 1:
            color = qute_config.cache["colors.completion.item.selected.fg"]
        else:
            color = colors[col % len(colors)]
    elif not self._opt.state & QStyle.StateFlag.State_Enabled:
        color = qute_config.cache["colors.completion.category.fg"]
    else:
        colors = qute_config.cache["colors.completion.fg"]
        color = colors[col % len(colors)]
    self._painter.setPen(color)

    ctx = QAbstractTextDocumentLayout.PaintContext()
    ctx.palette.setColor(QPalette.ColorRole.Text, self._painter.pen().color())
    if clip.isValid():
        self._painter.setClipRect(clip)
        ctx.clip = clip
    self._doc.documentLayout().draw(self._painter, ctx)
    self._painter.restore()


qute_completiondelegate.CompletionItemDelegate._draw_textdoc = _draw_completion_textdoc

# ---------------------------------------------------------------------------
# Web-sites errors
# ---------------------------------------------------------------------------

# Fix 'TrustedHTML' error
c.content.javascript.log_message.excludes = {
    "userscript:_qute_stylesheet": [
        "*Refused to apply inline style because it violates the following Content Security Policy directive: *"
    ],
    "userscript:_qute_js": ["*TrustedHTML*"],
}

# ===========================================================================
# Content settings
# ===========================================================================

# fmt: off

config.set("content.cookies.accept", "all", "chrome-devtools://*")
config.set("content.cookies.accept", "all", "devtools://*")

config.set("content.images", True, "chrome-devtools://*")
config.set("content.images", True, "devtools://*")

config.set("content.javascript.enabled", True, "chrome-devtools://*")
config.set("content.javascript.enabled", True, "devtools://*")
config.set("content.javascript.enabled", True, "chrome://*/*")
config.set("content.javascript.enabled", True, "qute://*/*")

# fmt: on

# ===========================================================================
# Advertising blocking
# ===========================================================================

c.content.blocking.method = "adblock"
c.content.blocking.hosts.lists = []
c.content.blocking.adblock.lists = [
    # EasyList
    "https://easylist-downloads.adblockplus.org/abp-filters-anti-cv.txt",
    "https://easylist-downloads.adblockplus.org/antiadblockfilters.txt",
    "https://easylist-downloads.adblockplus.org/bitblock.txt",
    "https://easylist-downloads.adblockplus.org/cntblock.txt",
    "https://easylist-downloads.adblockplus.org/ruadlist.txt",
    "https://easylist.to/easylist/easylist.txt",
    "https://easylist.to/easylist/easyprivacy.txt",
    # uBlock Origin
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/privacy.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/filters-general.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/filters.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/filters-2020.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/filters-2021.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/filters-2022.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/filters-2023.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/filters-2024.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/filters-2025.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/filters-2026.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/filters-mobile.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/ubo-link-shorteners.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/badlists.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/quick-fixes.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/resource-abuse.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/unbreak.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/annoyances-cookies.txt",
    "https://raw.githubusercontent.com/uBlockOrigin/uAssets/refs/heads/master/filters/annoyances-others.txt",
    # Annoyances
    "https://secure.fanboy.co.nz/fanboy-annoyance.txt",
]

c.content.user_stylesheets = [str(config.configdir / "user.css")]

# ===========================================================================
# General settings
# ===========================================================================

# ---------------------------------------------------------------------------
# UI / Behavior
# ---------------------------------------------------------------------------

c.tabs.background = True
c.tabs.padding = {"top": 0, "bottom": 0, "left": 0, "right": 5}
c.tabs.indicator.width = 1
c.tabs.indicator.padding = {"top": 0, "bottom": 0, "left": 0, "right": 6}
c.tabs.pinned.shrink = False
c.tabs.title.format_pinned = "{audio}{index}: {current_title}"
c.statusbar.show = "always"
c.prompt.radius = 0

c.completion.shrink = True
c.completion.cmd_history_max_items = 10000
c.completion.scrollbar.width = 6
c.completion.scrollbar.padding = 0

c.scrolling.smooth = True

c.downloads.position = "bottom"

c.hints.radius = 0
c.keyhint.radius = 0
c.hints.border = f"2px solid {c.colors.hints.fg}"
c.hints.padding = {"top": 1, "bottom": 1, "left": 4, "right": 4}
c.hints.selectors["code"] = [
    # Selects all code tags whose direct parent is not a pre tag
    ":not(pre) > code",
    "pre",
]

c.fonts.hints = "bold 12px Monospace"

c.window.title_format = "{perc}{current_title}{title_sep}qutebrowser"

c.new_instance_open_target = "tab"

c.content.headers.accept_language = "ru-RU,ru;q=0.9"
c.content.autoplay = False
c.content.fullscreen.overlay_timeout = 0

c.auto_save.session = True

c.session.lazy_restore = True

# ---------------------------------------------------------------------------
# QtWebEngine
# ---------------------------------------------------------------------------

# Keep zero-copy buffers and hardware video encoding; decoding is already
# accelerated with QtWebEngine defaults.
c.qt.args = [
    "enable-native-gpu-memory-buffers",
    "enable-zero-copy",
    "enable-features=AcceleratedVideoEncoder",
]

# ---------------------------------------------------------------------------
# Language & defaults
# ---------------------------------------------------------------------------

c.spellcheck.languages = ["en-US", "ru-RU"]

c.tabs.last_close = "close"

# ---------------------------------------------------------------------------
# File chooser
# ---------------------------------------------------------------------------

# fmt: off

c.fileselect.handler = "external"

yazi_chooser = ["xdg-terminal-exec", "--", "--title", "footclient-center-half-float-yazi", "yazi", "--chooser-file", "{}"]

c.fileselect.single_file.command = yazi_chooser
c.fileselect.multiple_files.command = yazi_chooser
c.fileselect.folder.command = yazi_chooser

# ---------------------------------------------------------------------------
# Editor
# ---------------------------------------------------------------------------

c.editor.command = ["emacsclient", "-c", "+{line}:{column}", "{file}"]

# c.editor.command = ["xdg-terminal-exec", "nvim", "{file}", "-c", "normal {line}G{column0}l"]

# fmt: on

# ---------------------------------------------------------------------------
# Keyboard langmap (Russian → English)
# ---------------------------------------------------------------------------

config.unbind(".")

en_keys = "qwertyuiop[]asdfghjkl;'zxcvbnm,./" + 'QWERTYUIOP{}ASDFGHJKL:"ZXCVBNM<>?'
ru_keys = "йцукенгшщзхъфывапролджэячсмитьбю." + "ЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮ,"

c.bindings.key_mappings.update(zip(ru_keys, en_keys))

# ---------------------------------------------------------------------------
# Web history exclude
# ---------------------------------------------------------------------------

exclude_file = config.configdir / "web_exclude.txt"
web_exclude = []

if exclude_file.exists():
    with open(exclude_file) as f:
        web_exclude = [stripped for line in f if (stripped := line.strip())]

c.completion.web_history.exclude = web_exclude

# ===========================================================================
# Search engines
# ===========================================================================

config.source("searchengines.py")

# ===========================================================================
# Aliases
# ===========================================================================

objects.commands.pop("gopass-pass", None)


def _is_editable_field(elem) -> bool:
    if elem is None:
        return False
    return bool(
        elem.is_editable(strict=True)
        or (elem.is_content_editable_prop() and elem.is_writable())
    )


@cmdutils.register(name="gopass-pass")
@cmdutils.argument("win_id", value=cmdutils.Value.win_id)
@cmdutils.argument("tab", value=cmdutils.Value.cur_tab)
def _gopass_pass(win_id, tab, mode: str, source: str = "") -> None:
    """Run qute-gopass only when an editable field is focused."""
    if mode not in {"login", "username", "password", "otp"}:
        raise cmdutils.CommandError(f"gopass: invalid mode: {mode}")
    if source not in {"", "path", "secret"}:
        raise cmdutils.CommandError(f"gopass: invalid username source: {source}")

    def _on_focused(elem) -> None:
        if not _is_editable_field(elem):
            message.error("gopass: no focused input field")
            return
        command = f"spawn -u qute-gopass {mode}"
        if source:
            command += f" {source}"
        runners.CommandRunner(win_id).run_safely(command)

    tab.elements.find_focused(_on_focused)


gopass = "gopass-pass"

# Mozhi instance comes from .chezmoidata/searchengines.yaml.
_mozhi_search_url = urlsplit(c.url.searchengines["trans-mozhi"])
mozhi_instance = f"{_mozhi_search_url.scheme}://{_mozhi_search_url.netloc}"

c.aliases.update(
    {
        "kinopoisk-to-cx": 'jseval window.location.href = window.location.href.replace("kinopoisk.ru", "kinopoisk.cx");',
        "git-clone": 'spawn xdg-open "git+{url}"',
        "qr": "spawn -u qr",
        "translate": f"spawn -u qute-translate-popup --provider mozhi "
        f"--mozhi_url {mozhi_instance} --mozhi_engine yandex "
        "--palette ~/.config/qutebrowser/qute-translate-popup/gruvbox-dark.json",
        "gopass-login-path": f"{gopass} login path",
        "gopass-login-secret": f"{gopass} login secret",
        "gopass-username-path": f"{gopass} username path",
        "gopass-username-secret": f"{gopass} username secret",
        "gopass-password": f"{gopass} password",
        "gopass-otp": f"{gopass} otp",
    }
)

# ===========================================================================
# Keybindings
# ===========================================================================

bind = config.bind
unbind = config.unbind

# fmt: off

# ---------------------------------------------------------------------------
# Unbind defaults
# ---------------------------------------------------------------------------

unbind("<Alt-m>")
unbind(";i")
unbind(";I")
unbind("go")
unbind("gO")

# ---------------------------------------------------------------------------
# Configuration management
# ---------------------------------------------------------------------------

bind("\\ce", "config-edit")
bind("\\rc", "config-source")
bind("\\rC", "config-source --clear")
bind("\\ra", "adblock-update")
bind("\\rg", "greasemonkey-reload")

# ---------------------------------------------------------------------------
# Content blocker picker
# ---------------------------------------------------------------------------

bind("\\bp", "jseval --quiet --world main window.__acbStartPick()")
bind("\\bq", "jseval --quiet --world main window.__acbStopPick()")
bind("\\ba", "spawn -u acb-add-rule")

# ---------------------------------------------------------------------------
# Toggle
# ---------------------------------------------------------------------------

bind("tbh", "config-cycle -p -t -u *://{url:host}/* content.blocking.enabled true false ;; reload")
bind("tBh", "config-cycle -p -u *://{url:host}/* content.blocking.enabled true false ;; reload")
bind("tbH", "config-cycle -p -t -u *://*.{url:host}/* content.blocking.enabled true false ;; reload")
bind("tBH", "config-cycle -p -u *://*.{url:host}/* content.blocking.enabled true false ;; reload")
bind("tbu", "config-cycle -p -t -u {url} content.blocking.enabled true false ;; reload")
bind("tBu", "config-cycle -p -u {url} content.blocking.enabled true false ;; reload")
bind("tqt", "config-cycle tabs.show multiple switching")
bind("tqs", "config-cycle statusbar.show always in-mode")

# ---------------------------------------------------------------------------
# External editor
# ---------------------------------------------------------------------------

bind("<Alt-e>", "edit-text")
bind("<Alt-v>", "edit-text")
bind("<Alt-c>", "cmd-edit")
bind("<Alt-u>", "edit-url")
bind("<Alt-e>", "edit-text", mode="insert")
bind("<Alt-v>", "edit-text", mode="insert")

# ---------------------------------------------------------------------------
# Tabs
# ---------------------------------------------------------------------------

bind("gT", "cmd-set-text -s :tab-take")
bind("gG", "cmd-set-text -s :tab-give")
bind("gl", "tab-focus last")
bind("gp", "tab-pin")
bind("gc", "cmd-set-text :open {url:pretty}")
bind("gC", "cmd-set-text :open -t -r {url:pretty}")
bind("<Ctrl-m>", "tab-mute")

# ---------------------------------------------------------------------------
# Media
# ---------------------------------------------------------------------------

bind("\\m", "spawn umpv {url}")
bind(";m", "hint --rapid links spawn umpv {hint-url}")

# ---------------------------------------------------------------------------
# Navigation
# ---------------------------------------------------------------------------

bind("<Shift-Left>", "back")
bind("<Shift-Down>", "tab-prev")
bind("<Shift-Up>", "tab-next")
bind("<Shift-Right>", "forward")
bind("<Shift-h>", "back")
bind("<Shift-j>", "tab-prev")
bind("<Shift-k>", "tab-next")
bind("<Shift-l>", "forward")

# ---------------------------------------------------------------------------
# Command mode
# ---------------------------------------------------------------------------

bind("<Ctrl-n>", "completion-item-focus next", mode="command")
bind("<Ctrl-p>", "completion-item-focus prev", mode="command")
bind("<Ctrl-j>", "completion-item-focus next", mode="command")
bind("<Ctrl-k>", "completion-item-focus prev", mode="command")
bind("<Ctrl-Down>", "command-history-next", mode="command")
bind("<Ctrl-Up>", "command-history-prev", mode="command")

# ---------------------------------------------------------------------------
# Downloads
# ---------------------------------------------------------------------------

bind("gD", "spawn -u qute-downloads")

# ---------------------------------------------------------------------------
# Images
# ---------------------------------------------------------------------------

bind(";ii", "hint images")
bind(";iy", "hint images yank")
bind(";it", "hint images tab")
bind(";id", "hint images download")
bind(";iT", "hint --rapid images tab")
bind(";iD", "hint --rapid images download")

# ---------------------------------------------------------------------------
# RSS
# ---------------------------------------------------------------------------

bind("gF", "spawn -u openfeeds")

# ---------------------------------------------------------------------------
# Password management
# ---------------------------------------------------------------------------

bind("\\pl", "gopass-login-path")
bind("\\pL", "gopass-login-secret")
bind("\\pu", "gopass-username-path")
bind("\\pU", "gopass-username-secret")
bind("\\pp", "gopass-password")
bind("\\po", "gopass-otp")

# ---------------------------------------------------------------------------
# Kinopoisk
# ---------------------------------------------------------------------------

bind("\\k", "kinopoisk-to-cx")

# ---------------------------------------------------------------------------
# Git
# ---------------------------------------------------------------------------

bind("\\gc", "git-clone")

# ---------------------------------------------------------------------------
# Misc
# ---------------------------------------------------------------------------

bind("\\qr", "qr")
bind("tt", "translate")
bind("tt", "translate", mode="caret")
bind("cm", "clear-messages")
bind(";c", "hint code userscript qute-code-hint")

# fmt: on
