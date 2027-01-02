from opentelemetry import context, metrics, trace
from opentelemetry.trace import SpanKind, StatusCode

tracer = trace.get_tracer("component")
