import QtQuick
import QtQuick.Layouts
import "../config"

Item {
    id: power
    required property bool shown
    property var control: null
    property string pending: ""
    readonly property var actions: [
        {id:"lock",icon:"lock",label:I18n.tr("Lock"),short:I18n.tr("Lock")},
        {id:"suspend",icon:"moon",label:I18n.tr("Sleep"),short:I18n.tr("Sleep")},
        {id:"logout",icon:"logout",label:I18n.tr("Log out"),short:I18n.tr("Logout")},
        {id:"reboot",icon:"reset",label:I18n.tr("Restart"),short:I18n.tr("Reboot")},
        {id:"powerOff",icon:"power",label:I18n.tr("Shut down"),short:I18n.tr("Off")}
    ]
    signal backRequested
    signal completed
    signal openPanel(string panel)
    onShownChanged: { if (!shown) pending = ""; }

    function can(action: string): bool {
        return !!control && (control.sessionAvailable ?? false)
            && typeof control.canSessionAction === "function" && control.canSessionAction(action);
    }
    function request(action: string): void {
        if (!can(action)) { openPanel("session"); return; }
        if (action !== "lock") { pending = action; return; }
        if (control.sessionAction(action, false)) completed();
    }
    function confirmPending(): void {
        if (!pending || !can(pending)) return;
        const action = pending;
        pending = "";
        if (control.sessionAction(action, true)) completed();
    }

    ColumnLayout {
        anchors.fill: parent; anchors.margins: Theme.padding
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                glyph: "left"; hint: I18n.tr("Back"); buttonSize: 26
                onClicked: { if (power.pending) power.pending = ""; else power.backRequested(); }
            }
            Text {
                Layout.fillWidth: true
                text: power.pending ? I18n.tr("Confirm action") : I18n.tr("Session")
                color: Theme.text; font.family: Theme.displayFont; font.pixelSize: 16; font.weight: Font.DemiBold
            }
            NavButton { glyph: "adjust"; label: "Noctalia ↗"; external: true; keyboardAccessible: true; hint: I18n.tr("Noctalia power menu"); onClicked: power.openPanel("session") }
        }
        RowLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            spacing: 6; visible: !power.pending
            Repeater {
                model: power.actions
                delegate: ActionButton {
                    required property var modelData
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumWidth: 0
                    glyph: modelData.icon
                    label: power.width < 450 ? modelData.short : modelData.label
                    hint: modelData.label
                    selected: modelData.id === "lock"
                    external: !power.can(modelData.id)
                    onClicked: power.request(modelData.id)
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 5
            visible: !!power.pending
            Text {
                Layout.fillWidth: true
                text: I18n.format("%1? Save your open work first.", [power.actions.find(a => a.id === power.pending)?.label || ""])
                color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: Theme.labelSize; elide: Text.ElideRight
            }
            RowLayout {
                Layout.fillWidth: true
                NavButton { Layout.fillWidth: true; glyph: "left"; label: I18n.tr("Cancel"); onClicked: power.pending = "" }
                NavButton { Layout.fillWidth: true; glyph: "power"; label: I18n.tr("Confirm"); accented: true; onClicked: power.confirmPending() }
            }
        }
    }
}
