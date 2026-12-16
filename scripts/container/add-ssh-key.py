"""Install a validated public key in the persistent home as the login user."""
import os
import stat
import sys
import tempfile

key = sys.stdin.buffer.read().strip()
kind, blob = key.split()
os.umask(0o077)
os.chdir(sys.argv[1])
try:
    os.mkdir('.ssh', 0o700)
except FileExistsError:
    pass
directory = os.open('.ssh', os.O_DIRECTORY | os.O_NOFOLLOW | os.O_RDONLY)
os.fchdir(directory)
os.fchmod(directory, 0o700)
os.close(directory)

name = 'authorized_keys'
original = b''
try:
    fd = os.open(name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
except FileNotFoundError:
    pass
else:
    with os.fdopen(fd, 'rb') as existing:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1 or info.st_uid != os.getuid():
            sys.exit('Expected a regular authorized_keys file owned by the login user')
        original = existing.read()
        for line in original.splitlines():
            fields = line.split()
            if not fields or fields[0].startswith(b'#'):
                continue
            if fields[:2] == [kind, blob]:
                os.fchmod(fd, 0o600)
                print('Public key already authorized.')
                sys.exit(0)
            if blob in fields:
                sys.exit('Key already present with options. Preserving its restrictions.')

with tempfile.NamedTemporaryFile(dir='.', delete=False) as out:
    try:
        out.write(original)
        if original and not original.endswith(b'\n'):
            out.write(b'\n')
        out.write(key + b'\n')
        out.flush()
        os.fchmod(out.fileno(), 0o600)
        os.replace(out.name, name)
    except BaseException:
        os.unlink(out.name)
        raise
print('Public key added to ~/.ssh/authorized_keys.')
