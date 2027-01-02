from ..domain.messages import Message


class ModelPort:
    def complete(self, messages: list[Message]) -> Message: ...
