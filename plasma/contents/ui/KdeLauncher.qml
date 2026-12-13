import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.kicker as Kicker

Item {
    id: catalog
    required property Item appletInterface
    visible: false

    property var apps: []
    property var files: []
    property var settings: []
    property string resultQuery: ""
    readonly property bool searching: waiting || fileSearch.querying || settingsSearch.querying
    property bool waiting: false
    readonly property Component iconComponent: nativeIcon

    // Roles from Kicker's AbstractModel in the Plasma 6.6 series.
    readonly property int descriptionRole: Qt.UserRole + 1
    readonly property int favoriteIdRole: Qt.UserRole + 3

    Kicker.RootModel {
        id: rootModel
        autoPopulate: false
        appletInterface: catalog.appletInterface
        appNameFormat: 0
        flat: true
        sorted: true
        showSeparators: false
        showTopLevelItems: false
        showAllApps: true
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        showFavoritesPlaceholder: false
        onRefreshed: catalog.buildCatalog()
    }

    Kicker.RunnerModel {
        id: fileSearch
        appletInterface: catalog.appletInterface
        runners: ["baloosearch"]
        mergeResults: true
        onQueryFinished: catalog.readMatches(fileSearch, "file")
    }
    Kicker.RunnerModel {
        id: settingsSearch
        appletInterface: catalog.appletInterface
        runners: ["krunner_systemsettings"]
        mergeResults: true
        onQueryFinished: catalog.readMatches(settingsSearch, "setting")
    }

    Timer {
        id: debounce
        interval: 170
        onTriggered: {
            fileSearch.query = catalog.resultQuery;
            settingsSearch.query = catalog.resultQuery;
            catalog.waiting = false;
        }
    }

    Component {
        id: nativeIcon
        Kirigami.Icon {
            source: parent ? parent.launcherIcon : ""
            animated: false
        }
    }

    function refresh() {
        rootModel.refresh();
        if (!apps.length && rootModel.count > 0)
            buildCatalog();
    }

    function categorySuggestions(label) {
        const name = label.toLocaleLowerCase();
        const groups = [];
        if (/office|internet|graphics|education|productivity/.test(name))
            groups.push("work");
        if (/develop|program/.test(name))
            groups.push("development", "work");
        if (/media|graphics|audio|video|music/.test(name))
            groups.push("media");
        if (/games/.test(name))
            groups.push("games");
        if (/system|settings|utilities|accessories/.test(name))
            groups.push("system");
        return groups;
    }

    function visitApps(model, depth, visit) {
        if (!model || depth > 8)
            return;
        for (let row = 0; row < model.count; row++) {
            const child = model.modelForRow(row);
            if (child) {
                visitApps(child, depth + 1, visit);
            } else {
                const index = model.index(row, 0);
                const id = model.data(index, favoriteIdRole) || "";
                const label = model.data(index, Qt.DisplayRole) || "";
                if (id && label)
                    visit(model, row, index, id, label);
            }
        }
    }

    function buildCatalog() {
        const result = [];
        const byId = Object.create(null);
        const all = rootModel.modelForRow(0);
        visitApps(all, 0, (model, row, index, id, label) => {
            if (byId[id])
                return;
            const entry = {
                id: id,
                label: label,
                subtitle: model.data(index, descriptionRole) || "",
                icon: model.data(index, Qt.DecorationRole),
                groups: [],
                kind: "app",
                sourceModel: model,
                sourceRow: row
            };
            byId[id] = entry;
            result.push(entry);
        });
        for (let row = 1; row < rootModel.count; row++) {
            const groups = categorySuggestions(rootModel.labelForRow(row));
            if (!groups.length)
                continue;
            visitApps(rootModel.modelForRow(row), 0, (model, sourceRow, index, id) => {
                const entry = byId[id];
                if (entry)
                    entry.groups = Array.from(new Set(entry.groups.concat(groups)));
            });
        }
        result.sort((a, b) => a.label.localeCompare(b.label));
        apps = result;
    }

    function search(query) {
        if (resultQuery === query)
            return;
        debounce.stop();
        resultQuery = query;
        files = [];
        settings = [];
        fileSearch.clear();
        settingsSearch.clear();
        waiting = query.length >= 2;
        if (waiting) {
            debounce.restart();
        } else {
            fileSearch.query = "";
            settingsSearch.query = "";
        }
    }

    function readMatches(runner, kind) {
        if (waiting || resultQuery.length < 2 || runner.query !== resultQuery)
            return;
        const matches = [];
        for (let group = 0; group < runner.count && matches.length < 30; group++) {
            const model = runner.modelForRow(group);
            if (!model)
                continue;
            for (let row = 0; row < model.rowCount() && matches.length < 30; row++) {
                const index = model.index(row, 0);
                const label = model.data(index, Qt.DisplayRole) || "";
                if (!label)
                    continue;
                matches.push({
                    label: label,
                    subtitle: model.data(index, descriptionRole) || "",
                    icon: model.data(index, Qt.DecorationRole),
                    kind: kind,
                    sourceModel: model,
                    sourceRow: row
                });
            }
        }
        if (kind === "file")
            files = matches;
        else
            settings = matches;
    }

    function activate(entry) {
        if (entry.kind === "app")
            entry = apps.find(app => app.id === entry.id);
        else if (!(entry.kind === "file" ? files : settings).includes(entry))
            return false;
        return Boolean(entry && entry.sourceModel && entry.sourceModel.trigger(entry.sourceRow, "", null));
    }
}
