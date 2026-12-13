"""Run Jiva's device PIN broker under the system service account."""

from base64 import b64decode, b64encode
from dataclasses import dataclass
from hashlib import sha256
from hmac import compare_digest
import json
import os
from pathlib import Path
import pwd
from secrets import randbelow, token_hex
import socket
from stat import S_ISDIR, S_ISREG
from time import time

from tpm2_pytss import ESAPI, TPM2_CAP, TSS2_Exception

from jiva_pin_protocol import DENIED, HEADER, MAX_PIN, SUCCESS, peer_uid, pin_format
from jiva_pin_tpm import PinRecord, enroll, retire_after_password_authorization, verify


STATE_LIMIT = 25_000
STATE_DIR = Path('/var/lib/jiva-pin')
TPM = 'device:/dev/tpmrm0'


def local_account(uid):
    """Bind a PIN to an active local account and its current password generation."""
    try:
        account = pwd.getpwuid(uid)
    except KeyError:
        return None
    if uid == 0 or Path(account.pw_shell).name in ('nologin', 'false'):
        return None
    for row in Path('/etc/shadow').read_text(encoding='utf-8').splitlines():
        fields = row.split(':')
        if len(fields) != 9 or fields[0] != account.pw_name:
            continue
        secret = fields[1]
        if not secret or secret.startswith(('!', '*')) or fields[2] == '0':
            return None
        today = int(time() // 86_400)
        if fields[7] and int(fields[7]) <= today:
            return None
        if fields[2] and fields[4] and int(fields[2]) + int(fields[4]) <= today:
            return None
        return sha256((account.pw_name + '\0' + secret).encode('utf-8')).digest()
    return None


@dataclass
class AccountState:
    identity: bytes = b''
    active: PinRecord | None = None
    retired: PinRecord | None = None


def encode(record):
    return b64encode(record.to_bytes()).decode('ascii') if record else ''


def decode(encoded):
    return PinRecord.from_bytes(b64decode(encoded, validate=True)) if encoded else None


class Store:
    def __init__(self, directory):
        descriptor = os.open(directory, os.O_DIRECTORY | os.O_RDONLY | os.O_NOFOLLOW)
        info = os.fstat(descriptor)
        if info.st_uid != 0 or info.st_mode & 0o077 or not S_ISDIR(info.st_mode):
            os.close(descriptor)
            raise PermissionError('The PIN state directory must be private to root.')
        self.directory = descriptor

    def load(self, uid):
        try:
            descriptor = os.open(f'{uid}.json', os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=self.directory)
        except FileNotFoundError:
            return AccountState()
        with os.fdopen(descriptor, 'rb') as stream:
            info = os.fstat(stream.fileno())
            if info.st_uid != 0 or info.st_mode & 0o077 or not S_ISREG(info.st_mode) or info.st_size > STATE_LIMIT:
                raise PermissionError('The PIN record must be a private root-owned file.')
            data = json.loads(stream.read(STATE_LIMIT + 1))
        if not isinstance(data, dict) or data.get('version') != 1 or data.get('uid') != uid:
            raise ValueError('Unexpected PIN record.')
        identity = bytes.fromhex(data['identity'])
        active, retired = decode(data['active']), decode(data['retired'])
        if active and len(identity) != 32:
            raise ValueError('Missing PIN account identity.')
        return AccountState(identity, active, retired)

    def save(self, uid, state):
        destination = f'{uid}.json'
        temporary = '.' + destination + '.' + token_hex(8)
        data = {'version': 1, 'uid': uid, 'identity': state.identity.hex(),
                'active': encode(state.active), 'retired': encode(state.retired)}
        descriptor = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600,
                             dir_fd=self.directory)
        try:
            with os.fdopen(descriptor, 'w', encoding='ascii') as stream:
                json.dump(data, stream, separators=(',', ':'))
                stream.flush()
                os.fsync(stream.fileno())
            os.replace(temporary, destination, src_dir_fd=self.directory, dst_dir_fd=self.directory)
            os.fsync(self.directory)
        finally:
            try:
                os.unlink(temporary, dir_fd=self.directory)
            except FileNotFoundError:
                pass


def index_used(tpm, index):
    _, data = tpm.get_capability(TPM2_CAP.HANDLES, index, 1)
    handles = data.data.handles
    return len(handles) > 0 and handles[0] == index


class Broker:
    def __init__(self, store, tcti, account=local_account):
        self.store = store
        self.tcti = tcti
        self.account = account

    def tidy(self, uid, state, tpm):
        if state.retired is None:
            return
        if index_used(tpm, state.retired.index):
            retire_after_password_authorization(tpm, state.retired)
        state.retired = None
        self.store.save(uid, state)

    def configure(self, operation, uid, state, identity, pin):
        if state.retired and state.active:
            with ESAPI(self.tcti) as tpm:
                self.tidy(uid, state, tpm)
        if operation == b'R' and state.active:
            # Disable verification on disk before attempting cleanup on the TPM.
            self.store.save(uid, AccountState(retired=state.active))
            state = self.store.load(uid)
        if operation == b'R' and state.retired is None:
            return True
        with ESAPI(self.tcti) as tpm:
            self.tidy(uid, state, tpm)
            if operation == b'R':
                return True
            for _ in range(16):
                index = 0x01800000 + randbelow(0x10000)
                if not index_used(tpm, index):
                    break
            else:
                return False
            replacement = enroll(tpm, index, pin.decode('ascii'))
            # The prior credential stays available until the replacement reaches disk.
            try:
                self.store.save(uid, AccountState(identity, replacement, state.active))
            except OSError:
                # An fsync error can follow the atomic rename. Keep an already published record usable.
                if self.store.load(uid).active != replacement:
                    retire_after_password_authorization(tpm, replacement)
                raise
            try:
                self.tidy(uid, self.store.load(uid), tpm)
            except (OSError, ValueError, TSS2_Exception):
                # The saved retirement record permits a later configuration call to retry cleanup.
                pass
            return True

    def handle(self, connection):
        connection.settimeout(0.4)
        try:
            peer = peer_uid(connection)
            packet = connection.recv(HEADER.size + MAX_PIN + 1)
            if not HEADER.size <= len(packet) <= HEADER.size + MAX_PIN:
                return
            operation, uid = HEADER.unpack_from(packet)
            pin = packet[HEADER.size:]
            if uid == 0 or (peer != 0 and (peer != uid or operation not in (b'S', b'V'))):
                connection.sendall(DENIED)
                return
            if operation not in (b'S', b'V', b'E', b'R') or (
                    operation in (b'V', b'E') and not pin_format(pin)) or (operation in (b'S', b'R') and pin):
                connection.sendall(DENIED)
                return
            identity = self.account(uid)
            state = self.store.load(uid)
            accepted = False
            if operation == b'R' or (operation == b'E' and identity):
                accepted = self.configure(operation, uid, state, identity, pin)
            elif identity and state.active and compare_digest(identity, state.identity):
                if operation == b'S':
                    accepted = True
                else:
                    with ESAPI(self.tcti) as tpm:
                        accepted = verify(tpm, state.active, pin.decode('ascii'))
            connection.sendall(SUCCESS if accepted else DENIED)
        except (OSError, ValueError, KeyError, TypeError, TSS2_Exception):
            # A missing TPM, malformed record or timed-out peer leaves password authentication available.
            return


def serve(listener, broker):
    while True:
        connection, _ = listener.accept()
        with connection:
            broker.handle(connection)


def main():
    if os.geteuid() != 0 or os.environ.get('LISTEN_PID') != str(os.getpid()) or os.environ.get('LISTEN_FDS') != '1':
        raise SystemExit('The PIN broker requires its systemd socket.')
    with socket.socket(fileno=3) as listener:
        if listener.family != socket.AF_UNIX or listener.type != socket.SOCK_SEQPACKET:
            raise SystemExit('Unexpected systemd socket.')
        serve(listener, Broker(Store(STATE_DIR), TPM))


if __name__ == '__main__':
    main()
