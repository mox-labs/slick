A flow can be a step of another flow, like any component.

**Try:** Fold it. What does the outer flow get to see?

::figure FoldedFlow

The outer flow is handed what the inner one promised, and nothing else. The inner drafts are kept, so you can look at them afterwards, but no outer step can come to depend on them. You can rewrite the inside without breaking anybody.

## How one flow finds another

By type, the way it finds any part. The inner flow says under which config type it can be used. A step that writes that type gets that flow.

**Try:** Change the type on one side only.

::figure Address

There is no path to a file and no web address in a flow. Whoever runs it gives slick the manifests it may use, parts and flows alike, and the name picks one of them. So the same flow can be checked on your laptop with one set of parts and run elsewhere with another.

Two limits. A flow can't contain itself, however long the way round, and the check refuses it. It names that as the reason only when a flow uses itself directly. And a step can't pass settings to an inner flow: the type picks the flow, and that is all it does today.

What an inner flow is handed keeps its shape. Hand it three rounds of drafts, and a Last inside it takes the newest round, as it would have outside.

::why own-board

So a flow can go wherever a step can, except inside an Integrate. That one takes a component.
