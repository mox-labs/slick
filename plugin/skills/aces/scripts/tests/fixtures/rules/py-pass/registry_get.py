class Registry:
    def __init__(self):
        self._entries = {}

    def register(self, point, type_url, build):
        key = (point, type_url)
        existing = self._entries.get(key)
        if existing is not None:
            raise ValueError(f"{type_url!r} is registered twice")
        self._entries[key] = build
