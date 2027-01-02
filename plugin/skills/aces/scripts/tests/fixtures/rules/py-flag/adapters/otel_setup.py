from opentelemetry import trace
from opentelemetry.sdk.trace import TracerProvider


def install() -> None:
    trace.set_tracer_provider(TracerProvider())
