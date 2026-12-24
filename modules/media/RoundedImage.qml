import QtQuick
import QtQuick.Effects
import "../../theme"

Item {
    id: root

    property string source: ""
    property real radius: Theme.radiusSm
    property real fallbackIconSize: Theme.iconSize
    property color fallbackIconColor: Theme.textSecondary
    property string fallbackIconName: "music"

    readonly property bool hasImage: artImage.status === Image.Ready && root.source.length > 0

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.surfaceElevated
        border.width: Theme.borderWidth
        border.color: Theme.borderSubtle
    }

    Image {
        id: artImage
        anchors.fill: parent
        anchors.margins: Theme.borderWidth
        source: root.source
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
        cache: true
        visible: false
    }

    Rectangle {
        id: artMask
        anchors.fill: artImage
        radius: Math.max(0, root.radius - Theme.borderWidth)
        color: Theme.surfaceAccent
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: artImage
        visible: root.hasImage
        source: artImage
        maskEnabled: true
        maskSource: artMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }

    MediaGlyph {
        anchors.centerIn: parent
        visible: !root.hasImage
        name: root.fallbackIconName
        size: Math.round(root.fallbackIconSize)
        strokeColor: root.fallbackIconColor
    }
}
