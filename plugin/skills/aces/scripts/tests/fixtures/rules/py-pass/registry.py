class Registry:
    def __init__(self):
        self._factories = {}

    def register(self, type_url, factory):
        if type_url in self._factories:
            raise ValueError(f"duplicate registration: {type_url}")
        self._factories[type_url] = factory
