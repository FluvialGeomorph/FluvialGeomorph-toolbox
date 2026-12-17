def pytest_addoption(parser):
    for name in ("bundle", "output", "fixtures"):
        parser.addoption("--fg-" + name, required=True)
