#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
python3 -B - <<'PY'
import importlib.util
import pathlib
import tempfile
from unittest.mock import Mock
spec = importlib.util.spec_from_file_location("loginuid", "scripts/container/ssh-loginuid.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
with tempfile.TemporaryDirectory() as folder:
    config = pathlib.Path(folder, "sshd")
    rule = "session    required     pam_loginuid.so"
    base = "@include common-auth\n" + rule + "\nsession required pam_limits.so\n"
    def run(status, initial=base, mode="auto", inherited="0"):
        config.write_text(initial)
        config.chmod(0o644)
        mod.probe = Mock(return_value=status)
        mod.configure(config, "sheen", "1000", mode, inherited)
        assert config.stat().st_mode & 0o777 == 0o644
        return config.read_text()
    for status in (None, 0, 4, 7, 25):
        assert run(status) == base
    for inherited in ("4294967295", "", "1000"):
        assert run(14, inherited=inherited) == base
        mod.probe.assert_not_called()
    for custom in (base + rule, base.replace(rule,rule+" require_auditd"), base.replace("required", "requisite")):
        assert run(14, custom) == custom
        mod.probe.assert_not_called()
    assert run(14, mode="strict") == base
    mod.probe.assert_not_called()
    patched = run(14)
    assert patched == base.replace(rule,mod.MANAGED)
    assert run(14, patched) == patched
    for mode in ("strict","auto"):
        assert run(0, patched, mode) == base.replace(rule,"session required pam_loginuid.so")
print("SSH loginuid policy tests passed")
PY
