#!/usr/bin/python3 -I
"""Send a PIN to Jiva's local broker from an opt-in PAM stack."""

import os
from pathlib import Path
import pwd
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from jiva_pin_protocol import PIN_PREFIX, MAX_PIN, pin_format, request


def check(path):
    if os.environ.get('PAM_TYPE') != 'auth':
        return False
    credential = sys.stdin.buffer.read(len(PIN_PREFIX) + MAX_PIN + 1)
    if not credential.startswith(PIN_PREFIX):
        return False
    pin = credential[len(PIN_PREFIX):]
    if not pin_format(pin):
        return False
    try:
        uid = pwd.getpwnam(os.environ['PAM_USER']).pw_uid
    except KeyError:
        return False
    return request(b'V', uid, pin, path)


if __name__ == '__main__':
    from jiva_pin_protocol import SOCKET
    raise SystemExit(int(not check(SOCKET)))
