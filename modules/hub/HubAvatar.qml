import QtQuick
import QtQuick.Effects
import "../../config"
import "../../services"
import "../../theme"

Item {
    id: root

    property int size: Math.round(Theme.hubAvatarSize * Config.uiScale)
    property string avatarUrl: SystemService.effectiveAvatarUrl
    property string initials: SystemService.profileInitialsText

    readonly property int pixelSize: Math.max(1, Math.round(root.size))
    readonly property int innerSize: Math.max(1, root.pixelSize - Theme.borderWidth * 2)
    readonly property bool hasImage: root.avatarUrl.length > 0 && avatarImage.status === Image.Ready

    implicitWidth: root.pixelSize
    implicitHeight: root.pixelSize
    width: root.pixelSize
    height: root.pixelSize

    // Fondo circular con iniciales (fallback automático si no hay imagen o falla la carga)
    Rectangle {
        anchors.fill: parent
        radius: Math.min(Theme.hubAvatarRadius, Math.round(root.pixelSize / 2))
        color: Theme.hubAvatarBg
    }

    Text {
        anchors.centerIn: parent
        visible: !root.hasImage
        text: root.initials
        renderType: Text.NativeRendering
        color: Theme.surfaceAccent
        font.family: Theme.fontFamily
        font.pixelSize: Math.max(
            Math.round(Theme.fontSizeXs * Config.uiScale),
            Math.round(root.pixelSize * 0.36)
        )
        font.weight: Font.Bold
    }

    // Imagen decodificada de forma asíncrona con resolución acotada (96×96) para cuidar RAM
    Image {
        id: avatarImage
        anchors.fill: parent
        anchors.margins: Theme.borderWidth
        source: root.avatarUrl
        sourceSize: Qt.size(Theme.hubAvatarDecodeSize, Theme.hubAvatarDecodeSize)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        mipmap: true
        visible: false
    }

    Rectangle {
        id: avatarMask
        anchors.fill: avatarImage
        radius: Math.min(Theme.hubAvatarRadius, Math.round(root.innerSize / 2))
        color: Theme.surfaceAccent
        visible: false
        layer.enabled: root.hasImage
    }

    MultiEffect {
        anchors.fill: avatarImage
        visible: root.hasImage
        source: avatarImage
        maskEnabled: true
        maskSource: avatarMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }

    // Borde hairline de acento por encima de la foto recortada
    Rectangle {
        anchors.fill: parent
        radius: Math.min(Theme.hubAvatarRadius, Math.round(root.pixelSize / 2))
        color: Theme.transparent
        border.width: Theme.borderWidth
        border.color: Theme.hubAvatarBorder
        z: 2
    }
}
