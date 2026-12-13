import QtQuick
import QtQuick.VirtualKeyboard

InputPanel {
    active: InputMethod.visible
    function open() { Qt.inputMethod.show(); }
}
