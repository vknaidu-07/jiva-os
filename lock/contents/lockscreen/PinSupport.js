.pragma library

var available = false;

function encode(pin) {
    return "\u001fJivaDevicePIN:" + pin;
}
