#!/usr/bin/python3 -I
"""Enroll or remove the calling administrator's local Jiva PIN."""

from argparse import ArgumentParser
from getpass import getpass
from hmac import compare_digest
from importlib.util import find_spec
import os
from pathlib import Path
from subprocess import run
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from jiva_pin_protocol import pin_format, request


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=('enroll', 'remove', 'status'))
    args = parser.parse_args()
    if args.action == 'status':
        uid = os.getuid()
        print('Device PIN enrolled.' if request(b'S', uid) else 'No available device PIN.')
        return

    caller = os.environ.get('SUDO_UID', '')
    if os.geteuid() != 0 or not caller.isascii() or not caller.isdecimal() or not 0 < int(caller) < 2**32:
        raise SystemExit(f'Run sudo -k {Path(__file__).resolve()} {args.action} from your own account.')

    if args.action == 'remove':
        if not request(b'R', int(caller)):
            raise SystemExit('The device PIN broker could not finish removal.')
        print('Device PIN removed.')
        return

    if not sys.stdin.isatty() or not sys.stderr.isatty():
        raise SystemExit('PIN enrollment requires an interactive terminal.')
    pin = getpass('New device PIN (6 to 12 digits): ').encode('utf-8')
    if not pin_format(pin):
        raise SystemExit('Use 6 to 12 digits.')
    if not compare_digest(pin, getpass('Confirm device PIN: ').encode('utf-8')):
        raise SystemExit('The PIN entries differed.')
    if not Path('/dev/tpmrm0').is_char_device():
        raise SystemExit('Jiva needs the installed Linux TPM 2.0 resource manager to enroll a device PIN.')
    if find_spec('tpm2_pytss') is None:
        raise SystemExit('Install python3-tpm2-pytss from your Kubuntu repositories, then run enrollment again.')
    enable = Path(__file__).resolve().with_name('enable-pam.py')
    run([str(enable), '--check'], check=True)
    run(['/usr/bin/systemctl', 'enable', '--now', 'jiva-pin.socket'], check=True)
    if not request(b'E', int(caller), pin):
        raise SystemExit('The device PIN broker could not enroll this PIN.')
    run([str(enable)], check=True)
    print('Device PIN enrolled.')


if __name__ == '__main__':
    main()
