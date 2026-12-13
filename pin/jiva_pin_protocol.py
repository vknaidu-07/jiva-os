"""Local protocol shared by Jiva's PIN broker, PAM client and enrollment command."""

import socket
from struct import Struct


SOCKET = '/run/jiva-pin/verify.sock'
HEADER = Struct('!cI')
PEER = Struct('iII')
PIN_PREFIX = b'\x1fJivaDevicePIN:'
MAX_PIN = 12
SUCCESS = b'1'
DENIED = b'0'


def pin_format(pin):
    return 6 <= len(pin) <= MAX_PIN and pin.isdigit()


def peer_uid(connection):
    _, uid, _ = PEER.unpack(connection.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, PEER.size))
    return uid


def request(operation, uid, pin=b'', path=SOCKET):
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as connection:
            # Enrollment creates TPM objects. Verification may need a cold broker start.
            connection.settimeout(20 if operation in (b'E', b'R') else 8)
            connection.connect(str(path))
            if peer_uid(connection) != 0:
                return False
            connection.sendall(HEADER.pack(operation, uid) + pin)
            return connection.recv(2) == SUCCESS
    except OSError:
        return False
