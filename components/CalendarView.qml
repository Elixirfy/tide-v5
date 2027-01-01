import QtQuick
import QtQuick.Layouts
import "../config"

Item {
    id: calendar
    required property date now
    required property bool shown
    signal closeRequested
    property date month: new Date(now.getFullYear(), now.getMonth(), 1)
    readonly property string todayKey: now.toDateString()
    readonly property date firstCell: new Date(month.getFullYear(), month.getMonth(),
        1 - (month.getDay() - I18n.firstDayOfWeek + 7) % 7)

    onShownChanged: {
        if (shown) month = new Date(now.getFullYear(), now.getMonth(), 1);
    }

    function step(delta: int): void {
        month = new Date(month.getFullYear(), month.getMonth() + delta, 1);
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.padding
        spacing: 7

        RowLayout {
            Layout.fillWidth: true
            ActionButton { glyph: "left"; hint: I18n.tr("Previous month"); onClicked: calendar.step(-1) }
            Text {
                Layout.fillWidth: true
                text: I18n.month(calendar.month)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.family: Theme.displayFont
                font.weight: Font.DemiBold
                font.pixelSize: 18
                color: headerHover.hovered ? Theme.accent : Theme.text
                Accessible.role: Accessible.Button
                Accessible.name: I18n.tr("Back to overview")
                Accessible.onPressAction: calendar.closeRequested()
                HoverHandler { id: headerHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: calendar.closeRequested() }
            }
            ActionButton { glyph: "right"; hint: I18n.tr("Next month"); onClicked: calendar.step(1) }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7
            columnSpacing: 2
            rowSpacing: 2

            Repeater {
                model: 7
                delegate: Text {
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 20
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: I18n.locale.dayName((I18n.firstDayOfWeek + index) % 7, Locale.ShortFormat)
                    color: Theme.muted
                    font.family: Theme.bodyFont
                    font.pixelSize: Theme.smallSize
                }
            }

            Repeater {
                model: 42
                delegate: Rectangle {
                    id: cell
                    required property int index
                    readonly property date day: new Date(calendar.firstCell.getFullYear(),
                        calendar.firstCell.getMonth(), calendar.firstCell.getDate() + index)
                    readonly property bool today: day.toDateString() === calendar.todayKey
                    readonly property bool inMonth: day.getMonth() === calendar.month.getMonth()
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 29
                    radius: 9
                    color: today ? Theme.accent : Theme.subtleCard
                    opacity: today || inMonth ? 1 : 0.40

                    Text {
                        anchors.centerIn: parent
                        text: I18n.digits(String(cell.day.getDate()), true)
                        color: cell.today ? Theme.accentInk : Theme.text
                        font.family: Theme.bodyFont
                        font.pixelSize: Theme.labelSize
                        font.weight: cell.today ? Font.Bold : Font.Normal
                    }
                }
            }
        }
    }
}
