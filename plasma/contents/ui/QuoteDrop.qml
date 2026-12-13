import QtQuick
import "Finance.js" as Finance

DropArea {
    signal quotesDropped(var codes)

    function dropAction(event) {
        if (event.supportedActions & Qt.CopyAction)
            return Qt.CopyAction;
        if (event.supportedActions & Qt.LinkAction)
            return Qt.LinkAction;
        return Qt.IgnoreAction;
    }

    onEntered: (event) => {
        const action = dropAction(event);
        if (action !== Qt.IgnoreAction && Finance.symbolsFromDrag(event).length)
            event.accept(action);
        else
            event.accepted = false;
    }

    onDropped: (event) => {
        const action = dropAction(event);
        const codes = Finance.symbolsFromDrag(event);
        if (action === Qt.IgnoreAction || !codes.length)
            return;
        quotesDropped(codes);
        event.accept(action);
    }
}
