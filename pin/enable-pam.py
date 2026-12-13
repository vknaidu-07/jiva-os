#!/usr/bin/python3 -I
"""Enable Jiva PIN on the expected Kubuntu SDDM and KDE PAM auth stacks."""

import os
from pathlib import Path
import sys
from tempfile import NamedTemporaryFile


ROOT = Path('/etc/pam.d')
VENDOR = Path('/usr/lib/pam.d')
EXPECTED = [
    'auth requisite pam_nologin.so',
    'auth required pam_succeed_if.so user != root quiet_success',
]
INCLUDE = '@include common-auth'
RULE = 'auth sufficient pam_exec.so quiet quiet_log expose_authtok /usr/lib/jiva/pin/pam-pin.py'
UI_FLAGS = (
    Path('/usr/share/sddm/themes/jiva/PinSupport.js'),
    Path('/usr/share/plasma/shells/local.jiva.shell/contents/lockscreen/PinSupport.js'),
)


def prepare(service):
    target = ROOT / service
    if target.is_symlink():
        raise SystemExit(f'Unexpected symbolic link in {target}.')
    source = target if target.is_file() else VENDOR / service
    original = source.read_text(encoding='utf-8')
    lines = original.splitlines(keepends=True)
    fields = [' '.join(line.partition('#')[0].split()) for line in lines]
    if fields.count(INCLUDE) != 1:
        raise SystemExit(f'Unexpected password include in {source}.')
    position = fields.index(INCLUDE)
    gates = [line for line in fields[:position] if line]
    if gates == [*EXPECTED, RULE]:
        return target, None
    if gates != EXPECTED or RULE in fields:
        raise SystemExit(f'Unexpected pre-authentication policy in {source}.')
    lines.insert(position, RULE + '\n')
    return target, ''.join(lines)


def main():
    if os.geteuid() != 0:
        raise SystemExit('Root is required to enable Jiva PAM authentication.')
    changes = [prepare(service) for service in ('sddm', 'kde')]
    for target in UI_FLAGS:
        if not target.is_file() or target.is_symlink():
            raise SystemExit(f'Missing Jiva PIN configuration in {target}.')
        text = target.read_text(encoding='utf-8')
        if 'var available = true;' in text.splitlines():
            continue
        if text.splitlines().count('var available = false;') != 1:
            raise SystemExit(f'Unexpected Jiva PIN configuration in {target}.')
        changes.append((target, text.replace('var available = false;', 'var available = true;', 1)))
    if sys.argv[1:] == ['--check']:
        return
    if len(sys.argv) != 1:
        raise SystemExit('Usage: enable-pam.py [--check]')
    for target, text in changes:
        if text is None:
            continue
        with NamedTemporaryFile(mode='w', encoding='utf-8', dir=target.parent, delete=False) as pending:
            temporary = Path(pending.name)
            try:
                pending.write(text)
                pending.flush()
                os.fchmod(pending.fileno(), 0o644)
                os.fsync(pending.fileno())
                os.replace(temporary, target)
            finally:
                temporary.unlink(missing_ok=True)


if __name__ == '__main__':
    main()
