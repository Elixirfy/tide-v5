import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../config"
import "Calculator.js" as Calculator

Item {
    id: launcher
    objectName: "island-launcher"
    property alias queryText: searchInput.text
    required property bool shown
    property bool active: shown
    property string selectedId: ""
    property string selectionQuery: ""
    property bool selectionInitialized: false
    readonly property int selectedIndex: selectedId ? entries.findIndex(entry => entry?.id === selectedId) : -1
    property point lastHoverPosition: Qt.point(-100000, -100000)
    signal backRequested
    signal launched
    signal themeRequested
    signal powerRequested
    signal wallpaperRequested
    signal openPanel(string panel)
    // Prewarm DesktopEntries; coalesce model bursts before filtering.
    property var applicationSnapshot: []
    function refreshApplicationSnapshot(): void {
        applicationSnapshot = DesktopEntries.applications.values || [];
    }
    Component.onCompleted: refreshApplicationSnapshot()
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { Qt.callLater(launcher.refreshApplicationSnapshot); }
    }
    readonly property bool calculatorMode: searchInput.text.trim().startsWith("=")
    readonly property var result: calculatorMode
        ? Calculator.calculate(I18n.calculatorExpression(searchInput.text.trim().slice(1))) : {ok:false,value:"",error:""}
    // Keep sorting independent of the query; release the index when not browsing apps.
    readonly property var searchOrder: {
        if (!active || calculatorMode) return { ordered: [], empty: [], ties: false };
        const values = applicationSnapshot.filter(entry => entry && !entry.noDisplay && !!entry.name);
        values.sort((a, b) => a.name.localeCompare(b.name));
        const ties = values.some((entry, i) => i > 0 && entry.name.localeCompare(values[i - 1].name) === 0);
        return { ordered: ties ? [] : values, empty: values.slice(0, 100), ties: ties };
    }
    readonly property var entries: {
        if (!active || calculatorMode) return [];
        const query = searchInput.text.toLocaleLowerCase().trim();
        if (!query) return searchOrder.empty;
        const words = query.split(/\s+/);
        function matches(entry) {
            const haystack = [entry.name, entry.comment, entry.genericName, ...(entry.keywords || [])]
                .join(" ").toLocaleLowerCase();
            return words.every(word => haystack.includes(word));
        }
        if (searchOrder.ties) {
            // QV4 sort may reorder equal display names; retain the original
            // filtered-input ordering in that case, including app identity.
            const found = applicationSnapshot.filter(entry => entry && !entry.noDisplay && !!entry.name && matches(entry));
            found.sort((a, b) => {
                const ap = a.name.toLocaleLowerCase().startsWith(query);
                const bp = b.name.toLocaleLowerCase().startsWith(query);
                return ap !== bp ? (ap ? -1 : 1) : a.name.localeCompare(b.name);
            });
            return found.slice(0, 100);
        }
        const prefix = [], others = [];
        for (const entry of searchOrder.ordered) {
            if (!entry || !matches(entry)) continue;
            // Stable partition has the same prefix-first, locale-name order.
            if (entry.name.toLocaleLowerCase().startsWith(query)) {
                prefix.push(entry);
                if (prefix.length === 100) return prefix;
            } else if (others.length < 100) {
                others.push(entry);
            }
        }
        return prefix.concat(others.slice(0, 100 - prefix.length));
    }

    readonly property int recommendedHeight: calculatorMode ? 160 : Math.min(424, Math.max(238, 164 + entries.length * 53))

    function selectIndex(index: int): void {
        const entry = entries?.[index];
        if (!entry?.id) return;
        selectedId = entry.id;
        selectionInitialized = true;
    }
    function synchronizeSelection(): void {
        if (!active || calculatorMode || selectionQuery !== searchInput.text) {
            selectedId = "";
            selectionQuery = searchInput.text;
            selectionInitialized = false;
        }
        if (!active || calculatorMode || !entries) return;
        if (!selectionInitialized && entries.length) selectIndex(0);
        else if (selectedId && !entries.some(entry => entry?.id === selectedId)) selectedId = "";
    }
    function moveSelection(delta: int): void {
        if (!entries?.length) return;
        const index = selectedIndex < 0 ? (delta < 0 ? entries.length - 1 : 0)
            : (selectedIndex + entries.length + delta) % entries.length;
        selectIndex(index);
    }
    function hoverSelection(index: int, scenePosition: point): void {
        // Model reordering under a stationary cursor is not a new selection.
        if (lastHoverPosition.x === scenePosition.x && lastHoverPosition.y === scenePosition.y) return;
        lastHoverPosition = scenePosition;
        selectIndex(index);
    }
    function revealSelection(): void {
        if (active && selectedIndex >= 0 && list) list.positionViewAtIndex(selectedIndex, ListView.Contain);
    }
    function activate(entry): void {
        if (!entry) return;
        // Terminal-required entries hand off to Noctalia; never guess a command.
        if (entry.runInTerminal) {
            openPanel("launcher");
            return;
        }
        launched();
        entry.execute();
    }
    function activateSelected(): void {
        if (calculatorMode && result.ok) {
            resultText.forceActiveFocus();
            resultText.selectAll();
        } else if (!calculatorMode) activate(entries[selectedIndex]);
    }
    onActiveChanged: {
        selectedId = "";
        selectionInitialized = false;
        if (active) searchInput.text = "";
        synchronizeSelection();
    }
    onShownChanged: {
        if (shown) Qt.callLater(() => { if (launcher.shown) searchInput.forceActiveFocus(); });
    }
    onEntriesChanged: synchronizeSelection()
    onSelectedIndexChanged: Qt.callLater(launcher.revealSelection)

    ColumnLayout {
        anchors.fill: parent; anchors.margins: Theme.padding
        spacing: 9
        RowLayout {
            Layout.fillWidth: true; spacing: 7
            ActionButton {
                glyph: "left"; hint: I18n.tr("Back"); buttonSize: 28; cornerRadius: 14
                onClicked: launcher.backRequested()
            }
            Glyph { name: "search"; size: 17; color: Theme.muted }
            TextInput {
                id: searchInput
                Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredHeight: 34
                font.family: Theme.bodyFont; font.pixelSize: 16; color: Theme.text
                selectionColor: Theme.selectedCard; selectedTextColor: Theme.text
                verticalAlignment: TextInput.AlignVCenter
                clip: true; selectByMouse: true; maximumLength: 256
                Accessible.name: I18n.tr("Search apps or enter an expression starting with equals")
                Text {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Search apps or = expression"); visible: !searchInput.text.length
                    color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: 14; elide: Text.ElideRight
                    width: parent.width
                }
                Keys.onDownPressed: launcher.moveSelection(1)
                Keys.onUpPressed: launcher.moveSelection(-1)
                Keys.onReturnPressed: launcher.activateSelected()
                Keys.onEnterPressed: launcher.activateSelected()
            }
            Rectangle {
                Layout.preferredHeight: 24; Layout.preferredWidth: 88
                radius: 12; color: Theme.subtleCard; visible: launcher.calculatorMode
                Text {
                    anchors.centerIn: parent
                    text: I18n.tr("Calculator"); color: Theme.accent; font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize
                }
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.stroke }

        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: !launcher.calculatorMode
            clip: true; spacing: 3; boundsBehavior: Flickable.StopAtBounds
            model: launcher.entries; currentIndex: launcher.selectedIndex
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                width: list.width; height: 50; radius: 10
                color: launcher.selectedIndex === row.index || rowHover.hovered ? Theme.card : "transparent"
                Rectangle {
                    width: 3; radius: 2; height: 24; x: 2; anchors.verticalCenter: parent.verticalCenter
                    color: Theme.accent; visible: launcher.selectedIndex === row.index
                }
                RowLayout {
                    anchors.fill: parent; anchors.margins: 7; anchors.leftMargin: 12
                    spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 9
                        color: Theme.subtleCard
                        IconImage {
                            id: icon
                            anchors.centerIn: parent; width: 25; height: 25
                            source: row.modelData.icon ? Quickshell.iconPath(row.modelData.icon, true) : ""
                        }
                        Glyph { anchors.centerIn: parent; name: "apps"; visible: icon.status !== Image.Ready; color: Theme.muted }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                        Text { Layout.fillWidth: true; text: row.modelData.name; color: Theme.text; font.family: Theme.bodyFont; font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideRight }
                        Text { Layout.fillWidth: true; text: row.modelData.runInTerminal ? I18n.tr("Open with Noctalia") + " ↗" : (row.modelData.comment || row.modelData.genericName || I18n.tr("Application")); color: Theme.muted; font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize; elide: Text.ElideRight }
                    }
                }
                HoverHandler {
                    id: rowHover; cursorShape: Qt.PointingHandCursor
                    onPointChanged: { if (hovered) launcher.hoverSelection(row.index, point.scenePosition); }
                    onHoveredChanged: { if (hovered) launcher.hoverSelection(row.index, point.scenePosition); }
                }
                TapHandler { onTapped: launcher.activate(row.modelData) }
                Accessible.role: Accessible.Button
                Accessible.name: row.modelData.name
                Accessible.description: row.modelData.runInTerminal ? I18n.tr("Opens Noctalia") : ""
                Accessible.onPressAction: launcher.activate(row.modelData)
            }
            Text {
                anchors.centerIn: parent; visible: !launcher.entries.length
                text: I18n.tr("No apps found"); font.family: Theme.bodyFont; font.pixelSize: 13; color: Theme.muted
            }
        }

        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 64; visible: launcher.calculatorMode
            radius: 12; color: Theme.card
            RowLayout {
                anchors.fill: parent; anchors.margins: 12; spacing: 9
                Glyph { name: "adjust"; color: Theme.accent }
                ColumnLayout {
                    Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 2
                    TextInput {
                        id: resultText
                        Layout.fillWidth: true; Layout.minimumWidth: 0
                        text: launcher.result.ok ? I18n.calculatorResult(launcher.result.value) : I18n.tr("Enter an expression")
                        readOnly: true; selectByMouse: true
                        font.family: Theme.displayFont; font.pixelSize: 20; font.weight: Font.DemiBold
                        color: Theme.text; clip: true
                        selectionColor: Theme.selectedCard; selectedTextColor: Theme.text
                        Accessible.name: I18n.tr("Calculation result")
                    }
                    Text {
                        Layout.fillWidth: true
                        text: launcher.result.ok ? I18n.tr("Enter to select result, Ctrl+C to copy")
                            : searchInput.text.trim().length <= 1 ? I18n.tr("Example: = 2+2 · sqrt(16) · pi*3")
                            : I18n.tr(launcher.result.error)
                        font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize; color: Theme.muted; elide: Text.ElideRight
                    }
                }
            }
        }
        Item { Layout.fillHeight: true; visible: launcher.calculatorMode }
        RowLayout {
            Layout.fillWidth: true; spacing: 5
            visible: !launcher.calculatorMode
            ActionButton { Layout.fillWidth: true; Layout.minimumWidth: 0; keyboardAccessible: true; glyph: "photo"; label: I18n.tr("Wallpaper"); hint: I18n.tr("Wallpaper"); onClicked: launcher.wallpaperRequested() }
            ActionButton { Layout.fillWidth: true; Layout.minimumWidth: 0; keyboardAccessible: true; glyph: "adjust"; label: I18n.tr("Theme"); hint: I18n.tr("Choose appearance"); onClicked: launcher.themeRequested() }
            ActionButton { Layout.fillWidth: true; Layout.minimumWidth: 0; keyboardAccessible: true; glyph: "power"; label: I18n.tr("Power"); hint: I18n.tr("Power menu"); onClicked: launcher.powerRequested() }
            ActionButton { Layout.fillWidth: true; Layout.minimumWidth: 0; keyboardAccessible: true; external: true; glyph: "clipboard"; label: I18n.tr("Clipboard"); hint: I18n.tr("Open Noctalia clipboard"); onClicked: launcher.openPanel("clipboard") }
            ActionButton { Layout.fillWidth: true; Layout.minimumWidth: 0; keyboardAccessible: true; external: true; glyph: "wallhaven"; label: "Wallhaven"; hint: "Wallhaven"; onClicked: launcher.openPanel("wallhaven") }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            visible: !launcher.calculatorMode
            Text {
                Layout.fillWidth: true; text: I18n.tr("↑↓ Select · Enter Open · Tab Tools · Esc Close")
                font.family: Theme.bodyFont; font.pixelSize: Theme.smallSize; color: Theme.muted; elide: Text.ElideRight
            }
            NavButton { glyph: "apps"; label: "Noctalia ↗"; keyboardAccessible: true; external: true; hint: I18n.tr("Open Noctalia launcher"); onClicked: launcher.openPanel("launcher") }
        }
    }
}
