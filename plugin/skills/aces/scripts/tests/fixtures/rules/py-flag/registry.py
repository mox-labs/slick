class Registry:
    def __init__(self):
        self._factories = {}

    def register(self, type_url, factory):
        self._factories[type_url] = factory
