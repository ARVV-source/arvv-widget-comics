// SPDX-FileCopyrightText: 2026 ARVV-source
// SPDX-License-Identifier: GPL-3.0-or-later
// Settings: an optional folder with your own images.
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    property alias cfg_folder: path.text

    RowLayout {
        Kirigami.FormData.label: i18n("Folder:")
        QQC.TextField {
            id: path
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            placeholderText: i18n("None: comics from the internet")
        }
        QQC.Button {
            icon.name: "document-open-folder"
            text: i18n("Choose...")
            onClicked: dialog.open()
        }
        QQC.Button {
            icon.name: "edit-clear"
            text: i18n("Clear")
            enabled: path.text !== ""
            onClicked: path.text = ""
        }
    }
    QQC.Label {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        wrapMode: Text.Wrap
        opacity: 0.7
        text: i18n("With a folder, it shows its images at random and downloads nothing. Images you add later show up by themselves.")
    }

    FolderDialog {
        id: dialog
        title: i18n("Folder with images")
        currentFolder: path.text ? "file://" + path.text.split("/").map(encodeURIComponent).join("/") : ""
        onAccepted: path.text = decodeURIComponent(String(selectedFolder).replace(/^file:\/\//, ""))
    }
}
