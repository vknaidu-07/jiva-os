import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "Design.js" as Design

Controls.Popup {
    id: launcher
    objectName: "jivaLauncher"
    required property var home
    required property var catalog
    required property var personal

    property string editingCategory: ""
    property string categoryError: ""
    property var editingApp: null
    property var draggedApp: null
    property point dragPoint: Qt.point(0, 0)
    property string dropCategory: ""
    property int pendingProject: -1
    property bool external: false

    parent: external ? home.systemOverlay.mainItem : home
    width: Math.min(910, home.width - 48)
    height: Math.min(616, home.usableHeight - 32)
    x: external ? 0 : (home.width - width) / 2
    y: external ? 0 : (home.usableHeight - height) / 2
    padding: 16
    modal: true
    dim: !external
    focus: true
    closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside

    background: Rectangle { radius: 26; color: "#f3171719"; border.color: Design.color.edge }
    Controls.Overlay.modal: Rectangle { color: "#99000000" }
    enter: Transition {
        NumberAnimation { properties: "opacity"; from: 0; to: 1; duration: home.reducedMotion ? 0 : 170 }
        NumberAnimation {
            properties: "scale"; from: 0.985; to: 1
            duration: home.reducedMotion ? 0 : 200; easing.type: Easing.OutCubic
        }
    }
    exit: Transition {
        NumberAnimation { properties: "opacity"; from: 1; to: 0; duration: home.reducedMotion ? 0 : 120 }
    }

    LauncherState {
        id: launcherState
        configuration: home.configuration
        catalog: launcher.catalog
        projects: personal.projects
        query: input.text
        onTermsChanged: {
            if (launcher.catalog && launcher.opened)
                launcher.catalog.search(terms);
        }
        onCategoryChanged: {
            appGrid.positionViewAtBeginning();
            appGrid.currentIndex = 0;
            if (launcher.opened && !home.reducedMotion) {
                contentArrival.restart();
            }
        }
    }

    function activate(entry) {
        if (!entry || entry.heading)
            return;
        if (entry.kind === "project") {
            pendingProject = entry.projectIndex;
            close();
        } else if (catalog && catalog.activate(entry)) {
            close();
        }
    }

    function openCategoryEditor() {
        const selected = launcherState.categories.find(item => item.id === launcherState.category);
        editingCategory = selected && selected.id !== "all" ? selected.id : "";
        categoryName.text = editingCategory ? selected.label : "";
        categoryError = "";
        categoryEditor.open();
    }

    function moveDrag(entry, point) {
        draggedApp = entry;
        dragPoint = body.mapFromItem(null, point.x, point.y);
        const railPoint = rail.mapFromItem(null, point.x, point.y);
        const inRail = rail.contentItem.mapFromItem(null, point.x, point.y);
        const target = rail.contains(railPoint) ? rail.itemAt(inRail.x, inRail.y) : null;
        dropCategory = target && target.modelData.id !== "all" ? target.modelData.id : "";
    }

    function finishDrag(commit) {
        if (commit && draggedApp && dropCategory)
            launcherState.setMembership(draggedApp, dropCategory, true);
        draggedApp = null;
        dropCategory = "";
    }

    onAboutToShow: {
        input.clear();
        if (catalog) {
            catalog.refresh();
            catalog.search("");
        }
    }
    onOpened: body.forceActiveFocus()
    onClosed: {
        const inWindow = external;
        const project = pendingProject;
        pendingProject = -1;
        finishDrag(false);
        membershipEditor.close();
        categoryEditor.close();
        if (catalog)
            catalog.search("");
        input.clear();
        home.markActivity();
        external = false;
        if (inWindow && home.systemOverlay && project < 0)
            home.systemOverlay.visible = false;
        if (project >= 0)
            Qt.callLater(() => home.openDialog("editProject", project, inWindow));
    }

    component NativeIcon: Loader {
        required property var value
        sourceComponent: launcher.catalog ? launcher.catalog.iconComponent : null
        property var launcherIcon: value
        asynchronous: true
    }

    contentItem: FocusScope {
        id: body
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Down && !input.activeFocus) {
                if (launcherState.searching)
                    results.forceActiveFocus();
                else
                    appGrid.forceActiveFocus();
                event.accepted = true;
            } else if (!input.activeFocus && !categoryEditor.opened && !membershipEditor.opened &&
                    event.text && event.text >= " " &&
                    !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                input.forceActiveFocus();
                input.insert(input.cursorPosition, event.text);
                event.accepted = true;
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                JivaField {
                    id: input
                    objectName: "jivaLauncherSearch"
                    Layout.fillWidth: true
                    implicitHeight: 48
                    placeholderText: "Search apps, files, projects, and settings"
                    Accessible.name: placeholderText
                    Keys.onDownPressed: (event) => {
                        if (launcherState.searching)
                            results.forceActiveFocus();
                        else
                            appGrid.forceActiveFocus();
                        event.accepted = true;
                    }
                    onAccepted: launcher.activate(launcherState.searchRows.find(row => !row.heading))
                }
                JivaButton { text: "Close"; onClicked: launcher.close() }
            }

            RowLayout {
                Layout.fillHeight: true
                Layout.fillWidth: true
                spacing: 14

                ColumnLayout {
                    readonly property int railWidth: launcher.width < 550 ? 115 : 176
                    Layout.fillHeight: true
                    Layout.minimumWidth: railWidth
                    Layout.preferredWidth: railWidth
                    Layout.maximumWidth: railWidth
                    visible: !launcherState.searching
                    spacing: 4

                    ListView {
                        id: rail
                        objectName: "jivaCategoryRail"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        model: launcherState.categories
                        spacing: 5
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true
                        delegate: JivaButton {
                            required property var modelData
                            width: ListView.view.width
                            implicitHeight: 42
                            primary: launcherState.category === modelData.id || launcher.dropCategory === modelData.id
                            quiet: !primary
                            text: modelData.label
                            Accessible.description: launcherState.category === modelData.id ? "Selected category" : ""
                            onClicked: launcherState.category = modelData.id
                            onPressAndHold: {
                                if (modelData.id !== "all") {
                                    launcherState.category = modelData.id;
                                    launcher.openCategoryEditor();
                                }
                            }
                        }

                        DragHandler {
                            id: categorySwipe
                            target: null
                            acceptedDevices: PointerDevice.TouchScreen
                            yAxis.enabled: false
                            property real distance: 0
                            onActiveTranslationChanged: if (active) distance = activeTranslation.x
                            onActiveChanged: {
                                if (active) {
                                    distance = 0;
                                } else if (Math.abs(distance) > 60) {
                                    launcherState.shiftCategory(distance < 0 ? 1 : -1);
                                }
                            }
                        }
                    }

                    JivaButton {
                        objectName: "jivaRenameCategory"
                        Layout.fillWidth: true
                        visible: launcherState.category !== "all"
                        quiet: true
                        text: "Rename category"
                        onClicked: launcher.openCategoryEditor()
                    }
                    JivaButton {
                        objectName: "jivaNewCategory"
                        Layout.fillWidth: true
                        quiet: true
                        text: "New category"
                        onClicked: {
                            launcher.editingCategory = "";
                            launcher.categoryError = "";
                            categoryName.clear();
                            categoryEditor.open();
                        }
                    }
                }

                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.maximumWidth: 1
                    visible: !launcherState.searching
                    color: Design.color.subtleEdge
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    GridView {
                        id: appGrid
                        objectName: "jivaAppGrid"
                        anchors.fill: parent
                        visible: !launcherState.searching
                        clip: true
                        activeFocusOnTab: visible
                        boundsBehavior: Flickable.StopAtBounds
                        readonly property int columns: Math.max(2, Math.floor(width / 102))
                        cellWidth: width / columns
                        cellHeight: 98
                        model: launcherState.displayedApps
                        Keys.onReturnPressed: launcher.activate(launcherState.displayedApps[currentIndex])
                        NumberAnimation on opacity {
                            id: contentArrival
                            running: false; from: 0.36; to: 1; duration: 160
                        }

                        delegate: Controls.Button {
                            id: card
                            required property var modelData
                            objectName: "jivaAppCard"
                            width: appGrid.cellWidth - 6
                            height: appGrid.cellHeight - 6
                            text: modelData.label
                            hoverEnabled: true
                            onClicked: if (!membershipEditor.opened && !appDrag.active)
                                launcher.activate(modelData)
                            onPressAndHold: launcher.openMembership(modelData)

                            MouseArea {
                                anchors.fill: parent
                                z: 2
                                acceptedButtons: Qt.RightButton
                                onClicked: launcher.openMembership(card.modelData)
                            }
                            DragHandler {
                                id: appDrag
                                target: null
                                yAxis.enabled: false
                                grabPermissions: PointerHandler.CanTakeOverFromItems |
                                                 PointerHandler.CanTakeOverFromHandlersOfDifferentType
                                onCentroidChanged: if (active)
                                    launcher.moveDrag(card.modelData, centroid.scenePosition)
                                onActiveChanged: {
                                    if (active)
                                        launcher.moveDrag(card.modelData, centroid.scenePosition);
                                    else if (launcher.draggedApp && launcher.draggedApp.id === card.modelData.id)
                                        launcher.finishDrag(true);
                                }
                                onCanceled: launcher.finishDrag(false)
                            }
                            background: Rectangle {
                                color: card.down ? Design.color.accentSoft :
                                    card.hovered || card.visualFocus ? "#29292d" : "transparent"
                                radius: 15
                                border.color: card.visualFocus || (appGrid.activeFocus && card.GridView.isCurrentItem)
                                    ? Design.color.accent : "transparent"
                            }
                            contentItem: Column {
                                spacing: 7
                                NativeIcon { anchors.horizontalCenter: parent.horizontalCenter; width: 40; height: 40; value: card.modelData.icon }
                                Text {
                                    width: parent.width
                                    text: card.text
                                    textFormat: Text.PlainText
                                    font.family: Design.bodyFont
                                    font.pixelSize: 13
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    color: Design.color.text
                                }
                            }
                        }
                    }

                    ListView {
                        id: results
                        objectName: "jivaLauncherResults"
                        anchors.fill: parent
                        visible: launcherState.searching
                        clip: true
                        spacing: 2
                        activeFocusOnTab: visible
                        model: launcherState.searchRows
                        boundsBehavior: Flickable.StopAtBounds
                        onCountChanged: currentIndex = count > 1 ? 1 : -1
                        Keys.onReturnPressed: launcher.activate(launcherState.searchRows[currentIndex])
                        delegate: Loader {
                            id: resultRow
                            required property var modelData
                            width: results.width
                            height: modelData.heading ? 32 : 51
                            property bool selected: results.activeFocus && ListView.isCurrentItem
                            sourceComponent: modelData.heading ? sectionHeading : resultButton
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: launcherState.searching ? launcherState.resultCount === 0 : launcherState.displayedApps.length === 0
                        width: Math.max(10, parent.width - 40)
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        color: Design.color.secondary
                        font.family: Design.bodyFont
                        text: launcherState.searching ? (launcher.catalog.searching ? "Searching…" : "No matching results")
                            : launcherState.category === "all" ? "No applications are available"
                            : "Add apps here from All Apps"
                    }
                }
            }
        }

        Rectangle {
            x: launcher.dragPoint.x + 13
            y: launcher.dragPoint.y + 13
            width: Math.min(160, dragLabel.implicitWidth + 30)
            height: 38
            radius: 10
            color: Design.color.deep
            border.color: Design.color.accent
            visible: launcher.draggedApp !== null
            Text {
                id: dragLabel
                anchors.fill: parent
                anchors.margins: 7
                verticalAlignment: Text.AlignVCenter
                text: launcher.draggedApp ? launcher.draggedApp.label : ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Design.color.text
                font.family: Design.bodyFont
            }
        }
    }

    Component {
        id: sectionHeading
        Text {
            text: parent.modelData.label
            color: Design.color.secondary
            font.family: Design.bodyFont
            font.pixelSize: 13
            font.weight: Font.DemiBold
            topPadding: 8
        }
    }

    Component {
        id: resultButton
        Controls.Button {
            id: resultAction
            objectName: "jivaLauncherResult"
            readonly property var entry: parent.modelData
            text: entry.label
            hoverEnabled: true
            onClicked: launcher.activate(entry)
            background: Rectangle {
                radius: 11
                color: resultAction.down ? Design.color.accentSoft :
                    resultAction.hovered || resultAction.visualFocus || resultAction.parent.selected
                    ? "#29292d" : "transparent"
            }
            contentItem: RowLayout {
                spacing: 11
                NativeIcon { Layout.preferredWidth: 30; Layout.preferredHeight: 30; value: resultAction.entry.icon }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: resultAction.entry.label
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Design.color.text
                        font.family: Design.bodyFont
                        font.pixelSize: 14
                    }
                    Text {
                        Layout.fillWidth: true
                        text: resultAction.entry.subtitle || ""
                        visible: text.length > 0
                        textFormat: Text.PlainText
                        elide: Text.ElideMiddle
                        color: Design.color.secondary
                        font.family: Design.bodyFont
                        font.pixelSize: 11
                    }
                }
            }
        }
    }

    function openMembership(app) {
        editingApp = app;
        membershipEditor.open();
    }

    Controls.Popup {
        id: membershipEditor
        objectName: "jivaAppCategories"
        parent: body
        modal: true
        focus: true
        padding: 16
        width: Math.min(360, body.width - 20)
        height: Math.min(430, body.height - 16)
        x: (body.width - width) / 2
        y: (body.height - height) / 2
        background: Rectangle { radius: 18; color: "#222225"; border.color: Design.color.edge }
        contentItem: ColumnLayout {
            Text {
                Layout.fillWidth: true
                text: launcher.editingApp ? launcher.editingApp.label : ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Design.color.text
                font.family: Design.bodyFont
                font.pixelSize: 18
            }
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: launcherState.categories.slice(1)
                clip: true
                delegate: JivaCheck {
                    required property var modelData
                    objectName: "jivaMembershipChoice"
                    width: ListView.view.width
                    text: modelData.label
                    checked: launcher.editingApp ? launcherState.groupsFor(launcher.editingApp).includes(modelData.id) : false
                    onClicked: launcherState.setMembership(launcher.editingApp, modelData.id, checked)
                }
            }
            JivaButton { objectName: "jivaCategoriesDone"; text: "Done"; onClicked: membershipEditor.close() }
        }
        onClosed: launcher.editingApp = null
    }

    Controls.Popup {
        id: categoryEditor
        parent: body
        modal: true
        focus: true
        padding: 16
        width: Math.min(360, body.width - 20)
        height: implicitContentHeight + topPadding + bottomPadding
        x: (body.width - width) / 2
        y: (body.height - height) / 2
        background: Rectangle { radius: 18; color: "#222225"; border.color: Design.color.edge }
        onOpened: { categoryName.forceActiveFocus(); categoryName.selectAll(); }

        function save() {
            launcher.categoryError = launcherState.saveCategory(launcher.editingCategory, categoryName.text);
            if (!launcher.categoryError)
                close();
        }

        contentItem: ColumnLayout {
            spacing: 10
            JivaField {
                id: categoryName
                objectName: "jivaCategoryName"
                Layout.fillWidth: true
                placeholderText: "Category name"
                maximumLength: 24
                Accessible.name: placeholderText
                onAccepted: categoryEditor.save()
            }
            Text {
                Layout.fillWidth: true
                visible: launcher.categoryError.length > 0
                text: launcher.categoryError
                wrapMode: Text.WordWrap
                color: Design.color.text
                font.family: Design.bodyFont
            }
            RowLayout {
                JivaButton { objectName: "jivaSaveCategory"; text: "Save"; primary: true; onClicked: categoryEditor.save() }
                JivaButton { text: "Cancel"; onClicked: categoryEditor.close() }
            }
        }
    }
}
