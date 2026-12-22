// SPDX-FileCopyrightText: 2026 ARVV-source
// SPDX-License-Identifier: GPL-3.0-or-later
// A random comic panel from public Lemmy communities.
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.kwindowsystem
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root

    // ---- Settings ----
    // A folder chosen in the settings wins: then only its images show and nothing is downloaded.
    readonly property string server: "https://lemmy.world"
    readonly property int minutes: 30
    // weight: how often it shows up. pages: of 50 posts each. sort: Lemmy sort order.
    // title: if set, only posts whose title matches it.
    // Peanuts: only the original Schulz strips, posted daily with the date as the title.
    // Comic Strips: only the best voted of the month.
    readonly property var sources: [
        { community: "peanuts@discuss.online", weight: 1, pages: 8, sort: "TopAll", title: /^\d{4}-\d{2}-\d{2}$/ },
        { community: "comicstrips", weight: 1, pages: 2, sort: "TopMonth" }
    ]
    // -----------------

    property var queues: ({})     // posts already fetched and not shown yet, per community
    property var localQueue: []   // images of the folder not shown yet, shuffled

    // Images in the folder chosen in the settings. New files show up by themselves.
    readonly property string folder: Plasmoid.configuration.folder
    readonly property bool useFolder: folder !== ""
    // FolderListModel decodes the path twice, so % # ? need to be encoded twice
    function encodeName(name) { return encodeURIComponent(name.replace(/[%#?]/g, encodeURIComponent)); }
    FolderListModel {
        id: localFiles
        folder: root.useFolder ? (root.folder.startsWith("file:") ? root.folder : "file://" + root.folder.split("/").map(root.encodeName).join("/")) : ""
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.gif", "*.JPG", "*.JPEG", "*.PNG", "*.WEBP"]
        showDirs: false
        onStatusChanged: if (status === FolderListModel.Ready) { root.localQueue = []; root.changedAt = 0; root.check(); }
    }
    onFolderChanged: { retry.stop(); localQueue = []; current = null; changedAt = 0; check(); }
    property var current: null    // { title, image, link }
    property bool loading: false
    property int failures: 0
    property double changedAt: 0     // when it last changed

    property bool ready: false
    readonly property bool isActive: ready && (KWindowSystem.showingDesktop || covering.covers === 0)
    onIsActiveChanged: check()

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground // the card is drawn below, sized to the image
    preferredRepresentation: fullRepresentation
    toolTipMainText: current ? current.title : ""
    toolTipSubText: current ? i18n("Click: enlarge. Double click: see the original") : ""
    toolTipTextFormat: Text.PlainText

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.TasksModel { // visible windows on this desktop
        id: visibleWindows
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterMinimized: true
        filterByVirtualDesktop: true
        virtualDesktop: desktops.currentDesktop
    }
    Instantiator { // the ones that cover the screen: maximized or full screen (videos, games)
        id: covering
        model: visibleWindows
        delegate: QtObject {
            required property var model
            readonly property bool covers: model.IsMaximized === true || model.IsFullScreen === true
        }
        readonly property int covers: {
            let n = 0;
            for (let i = 0; i < count; i++) { const w = objectAt(i); if (w && w.covers) n++; }
            return n;
        }
    }

    Timer { interval: 3000; running: true; onTriggered: root.ready = true } // at startup the open windows are not known yet
    Timer { interval: 60000; repeat: true; running: root.isActive; onTriggered: root.check() }

    function check() {
        if (isActive && Date.now() - changedAt > minutes * 60000) next();
    }

    function nextLocal() {
        const n = localFiles.count;
        if (!n) { current = null; return; }
        if (!localQueue.length) { // all shown: shuffle again
            const l = [];
            for (let i = 0; i < n; i++) l.push(i);
            for (let i = n - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [l[i], l[j]] = [l[j], l[i]]; }
            localQueue = l;
        }
        const i = localQueue.pop();
        const url = String(localFiles.get(i, "fileUrl"));
        current = { title: String(localFiles.get(i, "fileBaseName")), image: url, link: url };
    }

    function pick() {
        let n = Math.random() * sources.reduce((s, f) => s + f.weight, 0);
        for (const f of sources) if ((n -= f.weight) < 0) return f;
        return sources[0];
    }

    function next() {
        if (loading && !useFolder) return;
        changedAt = Date.now();
        if (useFolder) return nextLocal();
        const f = pick();
        const queue = queues[f.community] || [];
        if (queue.length) current = queue.pop();
        else fetch(f, 1 + Math.floor(Math.random() * f.pages));
    }

    function fetch(f, page) {
        loading = true;
        const x = new XMLHttpRequest();
        x.timeout = 15000;
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return;
            loading = false;
            if (useFolder) return; // a folder was chosen while this was downloading
            let l = [];
            try { if (x.status === 200) l = parse(JSON.parse(x.responseText), f.title); } catch (e) {}
            if (!l.length) return fail();
            queues[f.community] = l;
            current = l.pop();
        };
        x.open("GET", server + "/api/v3/post/list?sort=" + f.sort + "&limit=50&community_name="
               + encodeURIComponent(f.community) + "&page=" + page);
        x.send();
    }

    // Only https images; skip adult and deleted posts, and titles that do not match. Returns the list shuffled.
    function parse(response, title) {
        const l = [];
        for (const { post: p, community: c } of response.posts || []) {
            if (p.nsfw || c.nsfw || p.removed || p.deleted) continue;
            if (title && !title.test(String(p.name).trim())) continue;
            if (!/^https:\/\/[^\s]+\.(jpe?g|png|webp)(\?[^\s]*)?$/i.test(p.url || "")) continue;
            l.push({ title: String(p.name), image: p.url, link: String(p.ap_id) });
        }
        for (let i = l.length - 1; i > 0; i--) {
            const j = Math.floor(Math.random() * (i + 1));
            [l[i], l[j]] = [l[j], l[i]];
        }
        return l;
    }

    // If something fails to load, try another, up to 4 times in a row; then wait 5 minutes
    function fail() {
        if (++failures <= 4) retry.start();
        else { failures = 0; changedAt = Date.now() - (minutes - 5) * 60000; }
    }
    Timer { id: retry; interval: 2000; onTriggered: root.next() }

    fullRepresentation: Item {
        id: area
        Layout.minimumWidth: Kirigami.Units.gridUnit * 8
        Layout.minimumHeight: Kirigami.Units.gridUnit * 8
        Layout.preferredWidth: Kirigami.Units.gridUnit * 16.5
        Layout.preferredHeight: Kirigami.Units.gridUnit * 22

        // Card in the center; takes the shape of the image without leaving the area
        KSvg.FrameSvgItem {
            id: card
            readonly property real borderX: margins.left + margins.right
            readonly property real borderY: margins.top + margins.bottom
            readonly property bool hasImage: image.implicitWidth > 0 && image.implicitHeight > 0
            readonly property real imageScale: hasImage ? Math.min((area.width - borderX) / image.implicitWidth, (area.height - borderY) / image.implicitHeight) : 0

            anchors.centerIn: parent
            imagePath: "widgets/background"
            width: hasImage ? Math.round(image.implicitWidth * imageScale + borderX) : area.width
            height: hasImage ? Math.round(image.implicitHeight * imageScale + borderY) : Math.min(area.height, Kirigami.Units.gridUnit * 6)
            Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }

            Image {
                id: image
                anchors.fill: parent
                anchors.leftMargin: card.margins.left
                anchors.rightMargin: card.margins.right
                anchors.topMargin: card.margins.top
                anchors.bottomMargin: card.margins.bottom
                source: root.current ? root.current.image : ""
                // Decoded at the size it is shown: less memory, no mipmaps needed
                sourceSize: Qt.size(Math.ceil(area.width * Screen.devicePixelRatio), Math.ceil(area.height * Screen.devicePixelRatio))
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                retainWhileLoading: true // keeps the previous one until the new one is ready
                smooth: true
                onStatusChanged: {
                    if (status === Image.Ready) root.failures = 0;
                    else if (status === Image.Error) root.fail();
                }
            }
            PC.Label {
                anchors.centerIn: parent
                visible: !card.hasImage
                text: root.loading || image.status === Image.Loading ? i18n("Looking for a comic...")
                    : root.useFolder ? i18n("No images in the folder. Click to look again") : i18n("No connection. Click to retry")
                opacity: 0.6
            }

            MouseArea {
                anchors.fill: parent
                Accessible.role: Accessible.Button
                Accessible.name: card.hasImage ? i18n("Enlarge comic") : i18n("Another comic")
                // Pressing here already closes the enlarged comic (it loses focus): do not open it again
                property bool closing: false
                onPressed: closing = zoom.visible || Date.now() - zoom.closedAt < 300
                // A single click waits a bit, in case a second one comes
                onClicked: {
                    if (closing) zoom.visible = false;
                    else clickDelay.restart();
                }
                onDoubleClicked: {
                    clickDelay.stop();
                    if (root.current && /^(https|file):\/\//.test(root.current.link)) Qt.openUrlExternally(root.current.link);
                }
                Timer { id: clickDelay; interval: 300; onTriggered: card.hasImage ? zoom.toggle() : root.next() }
            }

            // Next comic button: only on mouse hover
            HoverHandler { id: hover }
            Rectangle {
                id: button
                readonly property bool busy: root.loading || image.status === Image.Loading
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: card.margins.right + Kirigami.Units.smallSpacing
                width: Kirigami.Units.gridUnit * 2
                height: width
                radius: width / 2
                color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.88)
                border.width: 1
                border.color: buttonArea.containsMouse ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.2)
                opacity: hover.hovered ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }

                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.small
                    height: width
                    source: "view-refresh-symbolic"
                    color: buttonArea.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                    isMask: true
                    opacity: button.busy ? 0.4 : 1
                }
                MouseArea {
                    id: buttonArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !button.busy
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: i18n("Change comic")
                    onClicked: root.next()
                }
            }
        }
    }

    // Enlarged view: a card in the middle of the screen, no title bar.
    // Click on it, click outside or Esc closes it. The big image exists only while it is open.
    PlasmaCore.Dialog {
        id: zoom
        location: PlasmaCore.Types.Floating
        flags: Qt.WindowStaysOnTopHint
        hideOnWindowDeactivate: true
        backgroundHints: PlasmaCore.Types.StandardBackground

        readonly property rect screen: Plasmoid.containment.screenGeometry
        x: screen.x + Math.round((screen.width - width) / 2)
        y: screen.y + Math.round((screen.height - height) / 2)

        property double closedAt: 0
        onVisibleChanged: if (!visible) closedAt = Date.now()
        function toggle() { visible = !visible; }

        mainItem: MouseArea {
            id: zoomArea
            readonly property real maxW: zoom.screen.width * 0.6
            readonly property real maxH: zoom.screen.height * 0.75
            readonly property real ratio: big.implicitHeight > 0 ? big.implicitWidth / big.implicitHeight : 1
            width: Math.round(Math.min(maxW, maxH * ratio))
            height: Math.round(width / ratio)
            focus: true
            Accessible.role: Accessible.Button
            Accessible.name: i18n("Close")
            onClicked: zoom.visible = false
            Keys.onEscapePressed: zoom.visible = false

            Image {
                id: big
                anchors.fill: parent
                source: zoom.visible && root.current ? root.current.image : ""
                // Decoded for the biggest size it can take on this screen
                sourceSize: Qt.size(Math.ceil(zoomArea.maxW * Screen.devicePixelRatio), Math.ceil(zoomArea.maxH * Screen.devicePixelRatio))
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
            }
            PC.BusyIndicator {
                anchors.centerIn: parent
                running: big.status === Image.Loading
                visible: running
            }
        }
    }
}
