# slickit: a thin PyO3 class

From `github.com/mox-labs/slick`, this project's crate: the `Manifest` class in
`crusts/python/src/lib.rs`, as it stood shortly before 0.3.0. The code is unedited; three
comments lost a reference to internal records. What it shows: `#[pyclass(frozen)]` over a
`Send + Sync` core type, every method calling the core (parsing enters through the
core's conforming entry point), every failure mapped to one exception carrying the
core's message, and the kind-gated payload travelling as JSON rather than as Python
attributes.

```rust
/// The v1 component manifest — seven fields, closed world.
///
/// Opaque wrapper: construct with `Manifest.from_json`, read scalars via
/// getters, round-trip with `to_json`. The kind-gated `spec` payload travels
/// in the JSON, not as Python attributes.
#[pyclass(frozen)]
pub struct Manifest {
    inner: slick::Manifest,
}

#[pymethods]
impl Manifest {
    /// Deserialize from a JSON string via the conforming entry point
    /// (duplicate-key rejection, ±2^53 number domain).
    #[staticmethod]
    fn from_json(json: &str) -> PyResult<Self> {
        let inner = slick::Manifest::from_json_bytes(json.as_bytes())
            .map_err(|e| PyValueError::new_err(e.to_string()))?;
        Ok(Self { inner })
    }

    /// Serialize to a JSON string.
    fn to_json(&self) -> PyResult<String> {
        serde_json::to_string_pretty(&self.inner)
            .map_err(|e| PyValueError::new_err(format!("serialization failed: {e}")))
    }

    /// The manifest's identity digest (`sha256:<64 hex>`) — semantic
    /// identity over the canonical re-emission: every serialization of the
    /// same meaning digests identically, in every binding.
    fn digest(&self) -> PyResult<String> {
        let d = self
            .inner
            .digest()
            .map_err(|e| PyValueError::new_err(e.to_string()))?;
        Ok(d.to_string())
    }

    /// The spec revision this artifact was written against.
    #[getter]
    fn schema_version(&self) -> u64 {
        self.inner.schema_version
    }

    /// Lexical signal for humans and models. Non-unique, non-referential.
    #[getter]
    fn name(&self) -> String {
        self.inner.name.clone()
    }

    /// One line of discovery prose.
    #[getter]
    fn summary(&self) -> String {
        self.inner.summary.clone()
    }

    /// The kind: `"Capability" | "Skill" | "Flow" | "Agent"`.
    #[getter]
    fn kind(&self) -> String {
        self.inner.kind().to_string()
    }

    fn __repr__(&self) -> String {
        format!(
            "Manifest(kind={}, name={:?})",
            self.inner.kind(),
            self.inner.name
        )
    }
}
```
