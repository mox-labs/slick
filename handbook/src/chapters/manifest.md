A component says what it is in a [[manifest]]. You say what you want from it in a [[config]]. Most of slick is the matching of those two.

**Try:** Tap a line on either side and see who reads it.

::figure Anatomy

There is one manifest for each component, however often it is used. The part that took the snapshot for the digest is called recon. It can take a snapshot and it can answer questions about one, and both commands are in its one file. A flow doesn't bring manifests of its own for the parts it uses. It brings steps, and each step has a config.

Data has a [[type]], and so has a config. The config's type, such as `recon.v1.QueryConfig`, says both which command you mean and which settings it takes. The version is part of the name, so a part can change without surprising the flows that use the old one.

The outer shape, with `apiVersion`, `kind`, `metadata` and `spec`, is the one Kubernetes uses for its files. Flows have the same shape. That is not an accident: a flow can be a part too, and then its own file is its manifest.

What is not in a manifest matters as much. It doesn't say how the component is reached, by command line or over the web. And it doesn't say what the data means in your flow, because it can't know. The flow has to say that, and the run has to write it down.

::why reached adds
