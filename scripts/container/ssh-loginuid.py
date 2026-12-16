"""Check the stock SSH session rule inside the container before starting sshd."""
import ctypes
import os
from pathlib import Path
import re
import sys
import tempfile


# Never replace rules with module arguments (e.g. require_auditd) or custom controls.
STOCK = re.compile(r'[ \t]*session[ \t]+required[ \t]+pam_loginuid\.so[ \t]*')
MANAGED = ('session [success=ok ignore=ignore session_err=ignore default=bad] '
           'pam_loginuid.so # dev-container loginuid')
SESSION_ERR = 14


def probe(user):
    # Use a separate, short-lived process for this module only. No credentials,
    # auth/account stack, system PAM service files or interactive shell involved.
    lib = ctypes.CDLL('libpam.so.0')
    if not hasattr(lib, 'pam_start_confdir'):
        return None
    handle = ctypes.c_void_p()
    conversation = (ctypes.c_void_p * 2)()
    with tempfile.TemporaryDirectory(dir='/run') as directory:
        Path(directory, 'probe').write_text('session required pam_loginuid.so\n')
        if lib.pam_start_confdir(b'probe', user.encode(), ctypes.byref(conversation),
                                 os.fsencode(directory), ctypes.byref(handle)):
            return None
        result = lib.pam_open_session(handle, 0)
        if result == 0:
            lib.pam_close_session(handle, 0)
        lib.pam_end(handle, result)
        return result


def configure(path, user, uid, mode, inherited):
    if mode not in ('auto', 'strict'):
        raise ValueError('Invalid SSH loginuid mode')
    if not path.is_file() or path.is_symlink():
        return
    original = path.read_text()
    lines = original.split('\n')
    # Re-evaluate a managed rule on every boot, including restored snapshots.
    lines = ['session required pam_loginuid.so' if line == MANAGED else line for line in lines]
    rules = [i for i, line in enumerate(lines) if 'pam_loginuid.so' in line.split('#', 1)[0]]
    if (mode == 'auto' and inherited.isdigit() and inherited not in (uid, '4294967295')
            and len(rules) == 1 and STOCK.fullmatch(lines[rules[0]])):
        try:
            status = probe(user)
        except OSError as error:
            print('Could not probe pam_loginuid: {}'.format(error), file=sys.stderr)
            status = None
        if status == SESSION_ERR:
            print('[WARN] pam_loginuid returned PAM_SESSION_ERR. SSH may retain audit '
                  'loginuid {}. Use --ssh-loginuid strict for mandatory attribution.'.format(
                      inherited), file=sys.stderr)
            lines[rules[0]] = MANAGED
    updated = '\n'.join(lines)
    if updated == original:
        return
    with tempfile.NamedTemporaryFile(mode='w', dir=str(path.parent), delete=False) as out:
        try:
            out.write(updated)
            out.flush()
            info = path.stat()
            os.fchown(out.fileno(), info.st_uid, info.st_gid)
            os.fchmod(out.fileno(), info.st_mode & 0o777)
            os.replace(out.name, str(path))
        except Exception:
            os.unlink(out.name)
            raise


if __name__ == '__main__':
    if os.getppid() != 1 or os.geteuid() != 0:
        sys.exit('Only the container entrypoint may run this check')
    try:
        inherited = Path('/proc/self/loginuid').read_text().strip()
    except OSError:
        inherited = ''
    configure(Path('/etc/pam.d/sshd'), sys.argv[1], sys.argv[2], sys.argv[3], inherited)
