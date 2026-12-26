import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../theme"

Item {
    id: root

    property string title: ""
    property string description: ""
    property color descriptionColor: Theme.textSecondary
    property bool descriptionMono: false
    property bool showDivider: true
    property bool hoverable: true
    property bool dimmed: false
    property bool stackContent: false
    property int extraBottomSpacing: 0

    readonly property int padH: Math.round(Theme.settingsRowPaddingH * Config.uiScale)
    readonly property int padV: Math.round(Theme.settingsRowPaddingV * Config.uiScale)
    readonly property int padBottom: Math.round((Theme.settingsRowPaddingV + root.extraBottomSpacing) * Config.uiScale)

    default property alias control: controlContainer.data

    Layout.fillWidth: true
    Layout.fillHeight: false
    Layout.preferredHeight: root.implicitHeight
    implicitHeight: Math.round(
        Math.max(
            root.stackContent ? 0 : Math.round(Theme.settingsRowHeight * Config.uiScale),
            outerCol.implicitHeight + root.padV + root.padBottom
        )
    )
    opacity: root.dimmed ? Theme.mutedOpacity : 1.0

    Behavior on opacity {
        NumberAnimation { duration: Theme.animFast }
    }

    // Fondo de hover suave por fila
    Rectangle {
        anchors.fill: parent
        color: (root.hoverable && rowHover.hovered) ? Theme.settingsRowHover : Theme.transparent

        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }
    }

    HoverHandler {
        id: rowHover
        enabled: root.hoverable
    }

    ColumnLayout {
        id: outerCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.padH
        anchors.rightMargin: root.padH
        anchors.topMargin: root.padV
        spacing: Math.round(Theme.spacingSm * Config.uiScale)

        // Modo horizontal: título/descripción a la izquierda y control a la derecha
        RowLayout {
            visible: !root.stackContent
            Layout.fillWidth: true
            spacing: Math.round(Theme.spacingLg * Config.uiScale)

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(2 * Config.uiScale)

                Text {
                    visible: root.title.length > 0
                    Layout.fillWidth: true
                    text: root.title
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                Text {
                    visible: root.description.length > 0
                    Layout.fillWidth: true
                    text: root.description
                    renderType: Text.NativeRendering
                    color: root.descriptionColor
                    font.family: root.descriptionMono ? Theme.monoFamily : Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    wrapMode: Text.WordWrap
                }
            }

            RowLayout {
                id: inlineControlSlot
                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                spacing: Math.round(Theme.spacingSm * Config.uiScale)
            }
        }

        // Modo apilado: cabecera arriba y contenido amplio abajo (paletas, inputs, resultados)
        ColumnLayout {
            visible: root.stackContent
            Layout.fillWidth: true
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            RowLayout {
                visible: root.title.length > 0 || root.description.length > 0
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(2 * Config.uiScale)

                    Text {
                        visible: root.title.length > 0
                        Layout.fillWidth: true
                        text: root.title
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: root.description.length > 0
                        Layout.fillWidth: true
                        text: root.description
                        renderType: Text.NativeRendering
                        color: root.descriptionColor
                        font.family: root.descriptionMono ? Theme.monoFamily : Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        wrapMode: Text.WordWrap
                    }
                }
            }

            ColumnLayout {
                id: stackedControlSlot
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Math.round(Theme.spacingSm * Config.uiScale)
            }
        }
    }

    // Reparentado automático según modo para reutilizar el mismo slot default
    Item {
        id: controlContainer
        visible: false
    }

    Component.onCompleted: root._mountControls()
    onStackContentChanged: root._mountControls()

    function _mountControls() {
        const target = root.stackContent ? stackedControlSlot : inlineControlSlot;
        const list = [];
        for (let i = 0; i < controlContainer.children.length; i++)
            list.push(controlContainer.children[i]);
        for (let j = 0; j < list.length; j++)
            list[j].parent = target;
    }

    // Separador sutil entre opciones dentro de la misma tarjeta
    Rectangle {
        visible: root.showDivider
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Math.round(Theme.settingsRowPaddingH * Config.uiScale)
        anchors.rightMargin: Math.round(Theme.settingsRowPaddingH * Config.uiScale)
        height: Theme.borderWidth
        color: Theme.divider
    }
}
