# Observability built in, off by default

Open this when a component will emit traces or metrics, when a model call sits inside one, or when wiring the root
that decides whether telemetry is exported. The aim is a component that can be watched from outside, and that costs
next to nothing until somebody turns the watching on.

The rules come from the OpenTelemetry specification and its conventions for generative AI, and from four components of
our own that we read: matrix, which runs models and agents; hardline, which calls model providers; ix, which runs
experiments; and matra, a text tool. Putting them together in this form is our practice. We have no study to cite for it.

## 1. The component depends on the API; the root installs the SDK

You want spans from a library. The quickest way to see one is to set up a provider and an exporter on the spot. In a
library, that decides for every program that embeds it where the traces go.

OpenTelemetry is split to prevent this. Libraries depend on its API alone. The application adds the SDK and the
exporters, or adds neither, even though the libraries in it are instrumented. Without an SDK the API's calls do
nothing, at minimal overhead by the specification's intent, and return values that need no checking; only the parent's
trace context still passes through. We have not measured that overhead in any of our components. With an SDK, on and
off are configuration: it reads the standard `OTEL_*` variables, and `OTEL_SDK_DISABLED=true` turns every signal off.

So a component's instrumentation uses the OpenTelemetry API and nothing more. The root, or the entry point that owns
the process, installs the SDK and the exporters from configuration. Telemetry is then off until configuration turns it
on, and a component embedded in someone else's program sends its spans where that program sends its own.

matrix shows one variation. The SDK and an exporter are hard dependencies of its package, because that project chose
to have no optional extras, but they are imported only inside the function an application calls to turn telemetry on.
Composing, wiring and running install nothing. We think an optional SDK is lighter for whoever installs it. Either is sound as long as importing or building the component installs no provider.

- **TO1.** Does the component's code import only the OpenTelemetry API, the SDK and exporters appearing only where the
  root or the application installs them?
- **TO2.** With no configuration, does building and running the component export nothing and install nothing? Do the
  standard variables turn export on, and `OTEL_SDK_DISABLED=true` turn it off?

## 2. Where instrumentation lives inside the component

The interesting moments are in the domain, so that is where the first span gets written. The domain then has an
opinion about its host's telemetry, and a port that traces forces the same opinion on everyone who implements it. That
is the reason matra gives for forbidding its tracing library in the domain and the ports, by a rule its checks
enforce.

Make it an adapter: a decorator around a port's implementation, or an observer that the root attaches, chosen in the
root like any other. hardline has one of each. One wraps any model backend and traces it, the other observes the call
as a whole, and the domain names no telemetry. In a small script that nobody embeds, we would not mind a span in the middle
of the code.

- **TO3.** Do the domain and the ports name no telemetry, the instrumentation sitting in adapters the root chooses?

## 3. Standard names, and the model-call conventions

Attribute names look like a detail, and then dashboards, and models reading traces, come to rely on them
(`model-readable.md` §3).

Use OpenTelemetry's semantic conventions where they define a name, and a prefix the component owns where they do not,
as matrix does with `matrix.*` and hardline with `hardline.*`. For model calls there are generative-AI conventions.
When we read them they were still marked as in development and had moved to a repository of their own
(`open-telemetry/semantic-conventions-genai`), so names may change. Write the version or commit you follow beside the
names, as both components do.

slick's early API proposes names for components and flows: `slick.component.name`, `slick.component.digest`,
`slick.operation` and `slick.member.path` on an operation's span, and `slick.frame.type_url` on the events
`slick.construct.read` and `slick.construct.write`. They are not settled, and neither is whether telemetry has any
place in a slick manifest.

- Does every attribute come from the conventions or from a prefix the component owns, with the conventions' version
  written beside the names?

## 4. Secret values never become attributes

A failing call is easier to debug with its headers and its prompt in the span. Traces go to other systems and other
people, and what has been sent there cannot be called back.

An attribute names a secret by the variable or key that holds it, never by its value, the same rule
`composition-root.md` has for configuration. OpenTelemetry says plainly that it cannot know what is sensitive in your
setting, and that the best protection is not to collect it.

Content needs the same care: prompts, task text, tool arguments, and error messages that may quote them. The
generative-AI conventions say instrumentation should not capture model instructions, inputs and outputs by default,
and should offer a way to opt in. matrix has such a switch, off unless set. hardline records no content and offers no
switch, which is simpler, and we think enough when nobody has asked to see it.

- **TO5.** Can any attribute, event or span status carry a secret value, a quoted error included?
- Is content captured only behind an explicit option that is off by default?

## 5. Metrics, logs and the way across

This section is widely shared practice, written from general knowledge and not drawn from a source we studied.

A metric's labels take few values. Each new value starts a series that is kept, so an id, a path or a digest belongs
on a span and never on a label. Count, duration and which of the port's errors are enough for most ports.

Logs are fields and not sentences, with the trace's id among them. A library logs through the language's own logger
and never sets it up; that is the root's.

Context has to be carried. Across a process, a queue or an outbox the trace breaks unless the adapter writes its
context beside the message and the other side reads it.

## 6. Checking it

"Only the root installs a provider" can be checked from the text of the code.
`templates/semgrep/otel-sdk-outside-root.yml` flags an SDK or exporter import, or a call that installs a global
provider, outside the paths you name as the root (`checks.md`). The builtin layer check cannot do this for Python,
because it reads `from opentelemetry import trace` as reaching the whole package and so cannot allow the API while
refusing the SDK. The other half, that the domain and the ports name no telemetry, is a layer map's `forbid`.

Expect hits that are not mistakes. Run on our components, the rule found nothing in matrix. In hardline and ix it
found setup functions that sit in an adapter's file and are called by the command line or the root. That is
deliberate, and a rule that reads only text cannot see who calls. Ask about each, and answer a deliberate one with a
suppression that gives its reason. Look at the tool's errors as well: one file of ix could not be parsed, so it was
not judged at all.

- **TO6.** Does a rule catch a provider installed outside the root, with every deliberate exception suppressed and its
  reason written?

## 7. In Rust

All of the above was read in Python, apart from matra's rule. We have not examined how a Rust component splits
OpenTelemetry's API from its SDK, or what the layer check sees there, so look at the crates before promising it.
Keeping the tracing library out of the domain and the ports carries over, since matra is written in Rust.
