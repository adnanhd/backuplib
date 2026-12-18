"""tool_dir takes its variable, then SDMR_CACHE_HOME for the cache only, then the XDG home, then the default."""

import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parent.parent


def tool_dir(kind: str, how: str = "path", **env: str) -> str:
    """tool_dir KIND HOW of PROG=snapshotctl in a shell that holds only HOME=/h and ENV."""
    script = f'PROG=snapshotctl; source "$1"; tool_dir {kind} {how}'
    run = subprocess.run(["bash", "-c", script, "x", str(REPO / "common.sh")], capture_output=True, text=True,
                         env={"HOME": "/h", "PATH": "/usr/bin:/bin", **env})
    assert run.returncode == 0, run.stderr
    return run.stdout.rstrip("\n")


def test_unset_it_is_the_home_default():
    assert tool_dir("cache") == "/h/.cache/snapshotctl"
    assert tool_dir("cache", "source") == "default"


def test_the_cache_follows_its_variable_then_sdmr_cache_home_then_xdg_then_home():
    xdg = {"XDG_CACHE_HOME": "/x"}
    assert tool_dir("cache", "record", **xdg) == "cache\t/x/snapshotctl\txdg"
    assert tool_dir("cache", "record", **xdg, SDMR_CACHE_HOME="/r") == "cache\t/r/snapshotctl\tsdmr"
    assert tool_dir("cache", "record", **xdg, SDMR_CACHE_HOME="/r", SNAPSHOTCTL_CACHE_DIR="/e") == "cache\t/e\tenv"


def test_a_relative_sdmr_cache_home_is_ignored():
    assert tool_dir("cache", "record", SDMR_CACHE_HOME="r/c", XDG_CACHE_HOME="/x") == "cache\t/x/snapshotctl\txdg"
    assert tool_dir("cache", "source", SDMR_CACHE_HOME="r/c") == "default"


@pytest.mark.parametrize("kind", ["state", "config", "data"])
def test_the_other_folders_do_not_read_sdmr_cache_home(kind):
    assert tool_dir(kind, "source", SDMR_CACHE_HOME="/r") == "default"
