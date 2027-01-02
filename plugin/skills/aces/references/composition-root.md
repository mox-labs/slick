# The composition root, driven by configuration

For deciding where a component's parts are chosen and wired, and what its configuration carries: §1 what others have
found, §2 how we do it, §3 three of our own roots, §4 starting and stopping, §5 the tests.

The root is a standard pattern under that name (Seemann 2011, *Dependency Injection in .NET*), and we take that as
common practice. Having configuration define the root is our own practice. We found no work that evaluates it, so
offer it as what we do and not as what is known.

## 1. What others have found

The first question is how the inside gets its technology without naming it. Cockburn describes his ports through
Configurable Dependency, a pattern he takes from Meszaros. The application receives an interface through its
constructor, with a mock or the real database behind it, and never learns which. Parnas's program families (1976) are
close to this: one member differs from another in the implementation inside a module, in parameters, or in which
subset is present.

Next is what the root should do besides. Very little, says Miller (2006), writing of authority: in a well-written
application the startup module holds everything the application was given, and should do essentially nothing but
import the top-level modules and hand each its portion. Whatever else it does, everything it hosts has to rely on. He
is one author. We set beside him the kernel builders, who speak of a different thing: Brinch Hansen (1970), Levin et al. (1975)
and Liedtke (1995) keep mechanism in the core and put policy in programs above it, where it can be replaced or run
beside an alternative. That works only while crossing the boundary is cheap.

Then comes the option that nobody asked for. Making something configurable feels kind to users, and when the real
reason is fear of setting a policy it moves the burden onto them, in functions of five or ten parameters (Henning
2009). There are two honest ways to meet variation. General software works unchanged in many situations and appears to
pay for it at run time; flexible software is easily changed and is paid for at design time (Parnas 1979). Choose
between them on purpose. Counting run-time configuration as the first kind is our reading.

Configuration also costs something once it exists. Files and flags may be out of reach in a hosted service, change
with the version and need a restart, so Kubernetes recommends a declarative API where one suits and configuration
files only when nothing else serves. In a mature learned system the lines of configuration can outnumber the lines of
code, each a possible mistake (Sculley et al. 2015). At Netflix, which pushes code and configuration changes hundreds
of times a day, any change can contribute to an interruption (Basiri et al. 2016). These authors mean different things
by the word, and none of them measured configuration against its alternative.

Where state can drift from what was wanted, Kubernetes keeps the two apart, desired and observed, and drives toward
the latest wish. That makes it robust to changes missed on the way. This is from Kubernetes' conventions alone.

Finally, power has a way of arriving unannounced. An environment default, or a magic name the loader honours, gives a
part something that nobody handed to it. Every authority a part starts with should trace to a holder who passed it on
(Dennis and Van Horn 1966; Miller 2006). What is left underneath, the loader and the host process, is relied on and
not checked, so name it, and state each claim of confinement as holding on that condition.

## 2. The practice

The wiring could be spread over the files that need it, which is quicker on the day. In a small script with one way
in, that is fine. Once a test or a second way in needs different parts, one place has to know the whole.

- **One place knows the whole.** It chooses which adapter stands behind each port, wires them, and holds the
  configuration. A second place that knew the wiring would drift from the first. In the layer check it is the only
  layer allowed to reach everything (`ports-and-adapters.md` §5).
- **Parts are handed what they need**, through the constructor, which is *dependency injection*. A part that asks a
  global registry is using a *service locator*, and that hides the need from everyone who reads its signature.
- **Configuration carries what holds for a run; what changes per call travels in the request.** In our own tools a
  model name and a query change per call, while the set of available models holds for the run. matra's configuration
  resolves locations and defaults and never behaviour: everything in it could have been passed as an argument.
- **Configuration chooses an implementation by a key**, and the value is that implementation's own configuration,
  checked against its own schema. Six of our tools have such a registry, one of them built on slick's own, which
  suggests the need is real, though only among our own.
- **Every option exists because a policy truly varies**, and not to avoid setting one. Prefer a declared intent to a
  flag. Keep configuration changed in small steps, easy to diff, versioned, open to assertions, and checked for
  settings nobody uses (Sculley et al. 2015).
- **Each resolved value says where it came from.** matra looks at an explicit argument, then named environment
  variables, then the configuration file, then defaults compiled in, and records which one answered. An environment
  variable that supplies a credential or a location is one of the unannounced routes of §1, so name it, and count
  whoever set it among what is relied on.
- **Locations and secrets stay in the root's configuration**, never in the component's declared contract. A slick
  manifest has no field for a location at all. Where a record has to mention a secret, it names the variable and never
  the value.
- **An extension's configuration lives in that extension's own type.** The root names the extension and passes its
  configuration on without declaring its fields. One version of matrix had a section for one provider library,
  hardline, at the top of its own configuration, and copied it into every runtime built on hardline that lacked its
  own. So matrix's schema had to change whenever hardline's did.
- **Telemetry is installed by the root, and only there.** Components use the OpenTelemetry API, which does nothing
  until the root installs an SDK and exporters, so it is off by default and on by configuration. `observability.md`
  has the rule and its check.
- **A test root is a root**: the same wiring with in-memory adapters on the driven ports and a harness on the driving
  ones. If the root cannot be replaced by one, the wiring is not in one place.

One further step is still a proposal of ours. The root's configuration describes what to build: named entries, each
an extension with its own typed configuration, where an entry may contain another or refer to a sibling by name, as an
agent runtime names the model runtime it runs on. That can be checked before anything runs, in the same way as a
wiring of components: every reference resolves, to the kind of extension the field asks for; references form no loop,
and what is referred to is built first; every configuration type refuses fields it does not know; and the verdict says
what it covered. `extensions.md` has the full rules.

## 3. Three of our own roots

These show the practice and its friction. They do not show that it beats another.

matra reads text and measures it. Its engine is a language-processing provider and a table of decomposers, and
building the engine is the whole of the wiring. After that there is no separate entry point per source or format,
since what varies is data. One constructor takes any provider and any table. Another builds the standard pipeline from
a resolved configuration, so that the standard choice is written down once and not at each call. The command line
reaches only the public surface and may not pick an adapter.

ix runs experiments on matrix, and its root builds four nodes that matrix's orchestrator runs. Keys choose its
sensors, and the kind of subject decides whether the agent is a live model, an agent session or a mock. The friction
is instructive. The experiment's configuration is data for one run. One field was a file path read relative to the
experiment's folder, which a contract cannot carry. A lab was found by walking the file system and not by a key. And
one string format served both as the type of a port's value and as the key of a factory. Another fault lay in matrix:
the root treated one adapter type as special, so a runtime written by a third party could not receive the shared
section on models. The repair proposed was for the registry to expose each entry's configuration class, and for the
root to hand the shared part to any runtime whose class declares the field.

geist, when we looked, had a pipeline of processors configured as a list of typed entries, written straight into the
program's main function. That is a root whose configuration had not yet left the code.

## 4. Starting and stopping

This section is common practice, written from general knowledge and not traced to a source.

What the root builds it also ends, since nothing else knows the whole.

- **Build, then start.** Building a part does no outside work, so that wiring can be checked without a network.
  Opening connections and workers is a second step, in the same order.
- **A start that fails halfway** closes what was already open, in reverse, and reports the first failure.
- **Ready** (*readiness*, beside *liveness*) means that the work can be done, and it is different from being alive.
- **Stopping** (*graceful shutdown*) takes no new work, lets what is running finish within a stated time, then closes
  in the reverse of the order things were built, since a part may need what it was given until its own last moment.
  Telemetry goes last, after a flush, or the record of the shutdown is lost.
- **Who closes it.** Whoever opened a thing closes it. An adapter given a client by the root does not close that
  client. An extension that holds something says so through a declared, optional `close`, which the host calls even
  after a failure.

- **Stops clean.** Start it, fail the third part on purpose, and ask what is still open. Then stop it under load.

## 5. Tests

"One place", "Source recorded" and "No foreign fields" are our own practice, and the per-run test is a rule from our own
tools.

- **One place.** Which file chooses adapters, and is it one? Does any other name an adapter or a port's
  implementation?
- **Per-run against per-call.** Does each configuration key hold for a whole run, and does each request field change
  by the call? A per-call value in configuration fails, and so does a per-run value in every request.
- **A policy truly varies.** For each option, which policy varies, between which callers, and who sets it? One that
  exists to avoid a decision fails. Could a flag be a declared intent that the component converges on?
- **Small and pruned.** Is configuration changed in reviewed steps, versioned with the code, easy to diff and assert
  on, and checked for unused settings?
- **Source recorded.** Does every resolved value say where it came from?
- **No ambient authority.** For each credential, location or ability the root hands to a part, who passed it to the
  root, and is that holder named?
- **The base named.** Is the host, loader or runtime the root relies on declared, with every claim of confinement
  conditioned on it?
- **The root does little else.** What does it do beyond creating parts and giving each its portion? Everything it
  hosts relies on each extra.
- **Policy above the core.** Does the core hold a strategy that a program above it could set? Can an alternative run
  beside the first without changing the core?
- **Who pays.** Does every client pay for a function placed in the shared root, including those that do not need it?
- **Generality recorded.** Is each point of variation met at run time or at design time, with the reason written down?
- **A test root exists.** Can the same wiring be stood up with in-memory adapters, and no screen or database?
- **Construction checked at load.** Before the first call, does the root resolve every reference between entries,
  check each target's extension point, and refuse loops and unknown fields? This tests the proposal at the end of §2.
- **Telemetry in the root.** Does only the root install a tracer or meter provider, and does the component export
  nothing until configuration says so?
- **No foreign fields in the root.** Does the root's own schema declare a field that belongs to one extension? The
  `closed-config.py` script reports which configuration types are open, and an open root type is where such fields
  hide.

Nobody we read prices an option or an extension point before it is built, or says whether trouble follows from how
often configuration changes. In a given system, that takes an experiment.
