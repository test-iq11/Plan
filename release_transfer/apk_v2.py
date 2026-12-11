#!/usr/bin/env python3
"""Prepare or attach an Android APK Signature Scheme v2 block.

References: https://source.android.com/docs/security/features/apksigning/v2
The RSA signature is produced on the machine holding the distribution key.
"""

import argparse
import hashlib
import json
from pathlib import Path
import struct
import zipfile

MAGIC = b'APK Sig Block 42'
SCHEME_V2 = 0x7109871A
RSA_PKCS1_SHA256 = 0x0103
CHUNK_SIZE = 1024 * 1024
EOCD = b'PK\x05\x06'


def u32(value):
    return struct.pack('<I', value)


def u64(value):
    return struct.pack('<Q', value)


def prefixed(data):
    return u32(len(data)) + data


def inspect_apk(data):
    for end in range(len(data) - 22, max(-1, len(data) - 65558), -1):
        if data[end:end + 4] == EOCD and end + 22 + struct.unpack_from('<H', data, end + 20)[0] == len(data):
            break
    else:
        raise ValueError('Missing ZIP end-of-central-directory record')
    disk, directory_disk, disk_entries, entries, length, directory = struct.unpack_from('<HHHHII', data, end + 4)
    if disk or directory_disk or disk_entries != entries or directory + length != end:
        raise ValueError('APK must be a single non-ZIP64 archive')
    if directory < 24 or data[directory - len(MAGIC):directory] == MAGIC:
        raise ValueError('Input must be an APK without a signing block')
    return directory, end


def content_digest(data, directory, end):
    chunks = []
    for segment in (memoryview(data)[:directory], memoryview(data)[directory:end], memoryview(data)[end:]):
        for offset in range(0, len(segment), CHUNK_SIZE):
            piece = segment[offset:offset + CHUNK_SIZE]
            digest = hashlib.sha256(b'\xa5' + u32(len(piece)))
            digest.update(piece)
            chunks.append(digest.digest())
    return hashlib.sha256(b'\x5a' + u32(len(chunks)) + b''.join(chunks)).digest()


def prepare(apk):
    data = apk.read_bytes()
    directory, end = inspect_apk(data)
    with zipfile.ZipFile(apk) as archive:
        if any(name.endswith(('.RSA', '.DSA', '.EC', '.SF')) and name.startswith('META-INF/')
               for name in archive.namelist()):
            raise ValueError('Input must be unsigned')
    return {'sha256': hashlib.sha256(data).hexdigest(),
            'content_digest': content_digest(data, directory, end).hex(),
            'size': len(data)}


def attach(apk, response, output):
    manifest = prepare(apk)
    for field in ('sha256', 'content_digest', 'size'):
        if response[field] != manifest[field]:
            raise ValueError(f'Signing response does not match APK {field}')
    data = apk.read_bytes()
    directory, end = inspect_apk(data)
    cert = bytes.fromhex(response['certificate'])
    public_key = bytes.fromhex(response['public_key'])
    signature = bytes.fromhex(response['signature'])
    digests = prefixed(u32(RSA_PKCS1_SHA256) + prefixed(bytes.fromhex(manifest['content_digest'])))
    signed_data = prefixed(digests) + prefixed(prefixed(cert)) + prefixed(b'')
    signatures = prefixed(u32(RSA_PKCS1_SHA256) + prefixed(signature))
    signer = prefixed(signed_data) + prefixed(signatures) + prefixed(public_key)
    value = prefixed(prefixed(signer))
    pair = u64(4 + len(value)) + u32(SCHEME_V2) + value
    # Pad the signing block to a multiple of 4096 using Android's verity padding entry.
    pad = (-(len(pair) + 32)) % 4096
    if 0 < pad < 12:
        pad += 4096
    if pad:
        pair += u64(pad - 8) + u32(0x42726577) + bytes(pad - 12)
    size = len(pair) + 24
    block = u64(size) + pair + u64(size) + MAGIC
    footer = bytearray(data[end:])
    struct.pack_into('<I', footer, 16, directory + len(block))
    with output.open('wb') as destination:
        destination.write(memoryview(data)[:directory])
        destination.write(block)
        destination.write(memoryview(data)[directory:end])
        destination.write(footer)


def main():
    arg = argparse.ArgumentParser()
    arg.add_argument('apk', type=Path)
    arg.add_argument('--response', type=Path)
    arg.add_argument('--out', type=Path)
    args = arg.parse_args()
    if args.response:
        if not args.out:
            arg.error('--out is required when attaching a signature')
        attach(args.apk, json.loads(args.response.read_text()), args.out)
    else:
        print(json.dumps(prepare(args.apk), sort_keys=True))


if __name__ == '__main__':
    main()
