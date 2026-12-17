from pathlib import Path
import pytest


def pytest_addoption(parser):
    for name in ("toolbox", "output", "fixtures", "expected"):
        parser.addoption("--fg-" + name, required=True)


@pytest.fixture(scope="session")
def fg_paths(pytestconfig):
    return {name: Path(pytestconfig.getoption("--fg-" + name)).resolve()
            for name in ("toolbox", "output", "fixtures", "expected")}
