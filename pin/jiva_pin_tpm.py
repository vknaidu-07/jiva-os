"""Experimental Jiva PIN primitives. Call only with a disposable TPM in this build."""

from contextlib import contextmanager
from dataclasses import dataclass
from hashlib import sha256
from hmac import compare_digest
import re
from secrets import token_bytes
from struct import Struct, pack, unpack

from tpm2_pytss import (
    ESYS_TR, TPM2_ALG, TPM2_CAP, TPM2_CC, TPM2_NT, TPM2_PT, TPM2_SE,
    TPM2B_NV_PUBLIC, TPM2B_PRIVATE, TPM2B_PUBLIC, TPM2B_SENSITIVE_CREATE,
    TPMA_NV, TPMA_OBJECT, TPMA_PERMANENT, TPMA_SESSION, TPMS_NV_PUBLIC,
    TPMS_SENSITIVE_CREATE, TSS2_Exception,
)


PIN_FORMAT = re.compile(r'[0-9]{6,12}\Z')
PIN_LIMIT = 5
RECORD_MAGIC = b'JIVAPIN\0\x01'
RECORD_HEADER = Struct('>9sI34s32s32sHH')
COUNTER_ATTRS = TPMA_NV.OWNERREAD | TPMA_NV.POLICYWRITE | TPMA_NV.NO_DA | (int(TPM2_NT.PIN_FAIL) << 4)
STORAGE_ATTRS = (TPMA_OBJECT.FIXEDTPM | TPMA_OBJECT.FIXEDPARENT | TPMA_OBJECT.SENSITIVEDATAORIGIN |
                 TPMA_OBJECT.USERWITHAUTH | TPMA_OBJECT.RESTRICTED | TPMA_OBJECT.DECRYPT | TPMA_OBJECT.NODA)
SEALED_ATTRS = TPMA_OBJECT.FIXEDTPM | TPMA_OBJECT.FIXEDPARENT | TPMA_OBJECT.ADMINWITHPOLICY | TPMA_OBJECT.NODA


@dataclass(frozen=True)
class PinRecord:
    index: int
    name: bytes
    salt: bytes
    public: bytes
    private: bytes
    proof_digest: bytes

    def to_bytes(self):
        header = RECORD_HEADER.pack(RECORD_MAGIC, self.index, self.name, self.salt, self.proof_digest,
                                    len(self.public), len(self.private))
        return header + self.public + self.private

    @classmethod
    def from_bytes(cls, data):
        if len(data) < RECORD_HEADER.size:
            raise ValueError('The Jiva PIN record is incomplete.')
        magic, index, name, salt, digest, public_size, private_size = RECORD_HEADER.unpack_from(data)
        public_end = RECORD_HEADER.size + public_size
        if (magic != RECORD_MAGIC or not 0x01800000 <= index <= 0x0180ffff or
                not 1 <= public_size <= 4096 or not 1 <= private_size <= 4096 or
                len(data) != public_end + private_size):
            raise ValueError('The Jiva PIN record is invalid.')
        return cls(index, name, salt, data[RECORD_HEADER.size:public_end], data[public_end:], digest)


def property_value(tpm, key):
    _, response = tpm.get_capability(TPM2_CAP.TPM_PROPERTIES, key, 1)
    values = response.data.tpmProperties
    if len(values) != 1 or values[0].property != key:
        raise ValueError('Required TPM property is unavailable.')
    return values[0].value


def check_owner(tpm):
    if property_value(tpm, TPM2_PT.PERMANENT) & TPMA_PERMANENT.OWNERAUTHSET:
        raise ValueError('TPM owner authorization is already set.')


@contextmanager
def flush_after(tpm, handle):
    try:
        yield handle
    finally:
        tpm.flush_context(handle)


def session(tpm, kind, primary=ESYS_TR.NONE, encryption=0):
    handle = tpm.start_auth_session(primary, ESYS_TR.NONE, kind, 'aes128cfb' if encryption else None, TPM2_ALG.SHA256)
    if encryption:
        tpm.trsess_set_attributes(handle, TPMA_SESSION.CONTINUESESSION | encryption)
    return flush_after(tpm, handle)


def primary_key(tpm):
    template = TPM2B_PUBLIC.parse('ecc256:aes128cfb', objectAttributes=STORAGE_ATTRS, nameAlg='sha256')
    handle, *_ = tpm.create_primary(None, template)
    return flush_after(tpm, handle)


def write_once(tpm, session_handle):
    tpm.policy_command_code(session_handle, TPM2_CC.NV_Write)
    tpm.policy_nv_written(session_handle, False)


def pin_authorization(pin, salt):
    return sha256(b'Jiva device PIN v1\0' + salt + pin.encode('ascii')).digest()


def enroll(tpm, index, pin):
    if not PIN_FORMAT.fullmatch(pin) or not 0x01800000 <= index <= 0x0180ffff:
        raise ValueError('Expected a six- to twelve-digit PIN and a Jiva test NV index.')
    check_owner(tpm)
    salt = token_bytes(32)
    proof = token_bytes(32)
    authorization = pin_authorization(pin, salt)
    with session(tpm, TPM2_SE.TRIAL) as trial:
        write_once(tpm, trial)
        write_policy = tpm.policy_get_digest(trial)
    public = TPM2B_NV_PUBLIC(nvPublic=TPMS_NV_PUBLIC(
        nvIndex=index, nameAlg=TPM2_ALG.SHA256, attributes=COUNTER_ATTRS, authPolicy=write_policy, dataSize=8))

    with primary_key(tpm) as primary:
        with session(tpm, TPM2_SE.HMAC, primary, TPMA_SESSION.DECRYPT) as protected:
            handle = tpm.nv_define_space(authorization, public, session1=protected)
        try:
            with session(tpm, TPM2_SE.POLICY) as write:
                write_once(tpm, write)
                tpm.nv_write(handle, pack('>II', 0, PIN_LIMIT), session1=write)
            _, index_name = tpm.nv_read_public(handle)
            tpm.tr_set_auth(handle, authorization)
            with session(tpm, TPM2_SE.TRIAL) as trial:
                with session(tpm, TPM2_SE.HMAC, primary) as protected:
                    tpm.policy_secret(handle, trial, policy_ref=salt, expiration=0, session1=protected)
                tpm.policy_auth_value(trial)
                tpm.policy_command_code(trial, TPM2_CC.Unseal)
                unseal_policy = tpm.policy_get_digest(trial)
            template = TPM2B_PUBLIC.parse('keyedhash', objectAttributes=SEALED_ATTRS,
                                          nameAlg='sha256', authPolicy=bytes(unseal_policy))
            sensitive = TPM2B_SENSITIVE_CREATE(sensitive=TPMS_SENSITIVE_CREATE(userAuth=authorization, data=proof))
            with session(tpm, TPM2_SE.HMAC, primary, TPMA_SESSION.DECRYPT) as protected:
                private, public, *_ = tpm.create(primary, sensitive, template, session1=protected)
            record = PinRecord(index, bytes(index_name), salt, public.marshal(), private.marshal(), sha256(proof).digest())
        except Exception:
            tpm.nv_undefine_space(handle)
            raise
        else:
            tpm.tr_close(handle)
            return record


def verify(tpm, record, pin):
    if not PIN_FORMAT.fullmatch(pin):
        return False
    try:
        check_owner(tpm)
        handle = tpm.tr_from_tpmpublic(record.index)
        try:
            _, index_name = tpm.nv_read_public(handle)
            if not compare_digest(bytes(index_name), record.name):
                return False
            private, _ = TPM2B_PRIVATE.unmarshal(record.private)
            public, _ = TPM2B_PUBLIC.unmarshal(record.public)
            auth = pin_authorization(pin, record.salt)
            with primary_key(tpm) as primary:
                with flush_after(tpm, tpm.load(primary, private, public)) as sealed:
                    tpm.tr_set_auth(handle, auth)
                    tpm.tr_set_auth(sealed, auth)
                    with session(tpm, TPM2_SE.POLICY, primary, TPMA_SESSION.ENCRYPT) as policy:
                        with session(tpm, TPM2_SE.HMAC, primary) as protected:
                            tpm.policy_secret(handle, policy, policy_ref=record.salt, expiration=0, session1=protected)
                        tpm.policy_auth_value(policy)
                        tpm.policy_command_code(policy, TPM2_CC.Unseal)
                        proof = bytes(tpm.unseal(sealed, session1=policy))
            return compare_digest(sha256(proof).digest(), record.proof_digest)
        finally:
            tpm.tr_close(handle)
    except (TSS2_Exception, ValueError):
        return False


def retry_count(tpm, index):
    check_owner(tpm)
    handle = tpm.tr_from_tpmpublic(index)
    try:
        return unpack('>II', bytes(tpm.nv_read(handle, 8, auth_handle=ESYS_TR.OWNER)))
    finally:
        tpm.tr_close(handle)


def retire_after_password_authorization(tpm, record):
    """Retire an enrolled PIN after a caller has authenticated its account owner."""
    check_owner(tpm)
    handle = tpm.tr_from_tpmpublic(record.index)
    try:
        _, index_name = tpm.nv_read_public(handle)
        if not compare_digest(bytes(index_name), record.name):
            raise ValueError('The retry counter does not match this enrollment.')
        private, _ = TPM2B_PRIVATE.unmarshal(record.private)
        public, _ = TPM2B_PUBLIC.unmarshal(record.public)
        with primary_key(tpm) as primary:
            with flush_after(tpm, tpm.load(primary, private, public)):
                pass
        tpm.nv_undefine_space(handle)
    except Exception:
        tpm.tr_close(handle)
        raise
