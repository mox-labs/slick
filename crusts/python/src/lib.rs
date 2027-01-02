//! slickit for Python: the kernel behind four classes and one function (PyO3).
//!
//! Documents and messages cross as text, in protobuf's JSON form. A catalog, a checked flow, a
//! run and a channel stay on this side, as classes. Where the kernel answers with problems or a refusal, this
//! raises `Problems` or `Refusal` carrying them as JSON text, and `slickit` turns that into the
//! exception a host catches. Nothing here checks or decides.

use pyo3::create_exception;
use pyo3::exceptions::{PyException, PyValueError};
use pyo3::prelude::*;

create_exception!(_native, Problems, PyException, "What the check found, as JSON text.");
create_exception!(_native, Refusal, PyException, "Why a call of a run was refused, as JSON text.");

fn json<T: serde::Serialize>(value: &T) -> String {
    serde_json::to_string(value).expect("the kernel's messages serialize")
}

fn frames(text: &str) -> PyResult<Vec<slick::Frame>> {
    serde_json::from_str(text).map_err(|e| PyValueError::new_err(format!("not a list of frames: {e}")))
}

fn refused(r: slick::Refusal) -> PyErr {
    Refusal::new_err(json(&r))
}

/// The manifests a flow is checked against.
#[pyclass]
struct Catalog(slick::Catalog);

#[pymethods]
impl Catalog {
    #[new]
    fn new() -> Catalog {
        Catalog(slick::Catalog::new())
    }

    /// Adds one manifest, as JSON text.
    fn add(&mut self, text: &str) -> PyResult<()> {
        slick::read(text).and_then(|m| self.0.add(m)).map_err(|p| Problems::new_err(json(&[p])))
    }

    /// The manifests whose descriptions hold every word of `description`: a JSON list.
    fn find(&self, description: &str) -> String {
        json(&self.0.find(description))
    }
}

/// A flow that passed the check.
#[pyclass(frozen)]
struct Checked(slick::Checked);

#[pymethods]
impl Checked {
    /// Every step a host will be handed, at any depth: a JSON list.
    fn steps(&self) -> String {
        json(&self.0.steps())
    }
}

/// Checks a flow, as JSON text, against a catalog.
#[pyfunction]
fn check(catalog: &Catalog, flow: &str) -> PyResult<Checked> {
    let flow = slick::read(flow).map_err(|p| Problems::new_err(json(&[p])))?;
    slick::check(&catalog.0, &flow).map(Checked).map_err(|ps| Problems::new_err(json(&ps)))
}

/// One run of a flow: the component protocol.
#[pyclass]
struct Run(slick::Run);

#[pymethods]
impl Run {
    #[staticmethod]
    fn start(flow: &Checked, given: &str) -> PyResult<Run> {
        slick::Run::start(&flow.0, frames(given)?).map(Run).map_err(refused)
    }

    /// A step that is due, as JSON, or None when no step is due.
    fn next(&mut self) -> Option<String> {
        self.0.next().map(|due| json(&due))
    }

    fn complete(&mut self, id: &str, attempt: u32, wrote: &str) -> PyResult<()> {
        self.0.complete(id, attempt, frames(wrote)?).map_err(refused)
    }

    fn choose(&mut self, id: &str, attempt: u32, places: Vec<usize>) -> PyResult<()> {
        self.0.choose(id, attempt, &places).map_err(refused)
    }

    fn retry(&mut self, id: &str, attempt: u32) -> PyResult<()> {
        self.0.retry(id, attempt).map_err(refused)
    }

    fn skip(&mut self, id: &str, attempt: u32, reason: &str, message: &str) -> PyResult<()> {
        self.0.skip(id, attempt, reason, message).map_err(refused)
    }

    fn is_done(&self) -> bool {
        self.0.is_done()
    }

    fn result(&self) -> String {
        json(&self.0.result())
    }
}

fn work(text: &str) -> PyResult<slick::Work> {
    serde_json::from_str(text).map_err(|e| PyValueError::new_err(format!("not a piece of work: {e}")))
}

/// Flows live on a channel.
#[pyclass]
struct Channel(slick::Channel);

#[pymethods]
impl Channel {
    #[staticmethod]
    fn open(flows: Vec<(String, Py<Checked>)>) -> PyResult<Channel> {
        let flows = flows.into_iter().map(|(name, flow)| (name, flow.get().0.clone())).collect();
        slick::Channel::open(flows).map(Channel).map_err(|ps| Problems::new_err(json(&ps)))
    }

    fn post(&mut self, author: &str, name: &str, value: Option<&str>, about: Vec<u64>) -> PyResult<u64> {
        let value = value.map(serde_json::from_str).transpose().map_err(|e| PyValueError::new_err(format!("not a value: {e}")))?;
        self.0.post(author, name, value, about).map_err(refused)
    }

    fn entries(&self) -> String {
        json(&self.0.entries())
    }

    fn endings(&self) -> String {
        json(&self.0.endings())
    }

    fn waiting(&self) -> String {
        json(&self.0.waiting())
    }

    fn circular(&self) -> Vec<&str> {
        self.0.circular()
    }

    fn hints(&self) -> String {
        json(&self.0.hints())
    }

    fn steps(&self) -> String {
        json(&self.0.steps())
    }

    fn start(&mut self, of: &str) -> PyResult<()> {
        self.0.start(&work(of)?).map_err(refused)
    }

    fn next(&mut self, of: &str) -> PyResult<Option<String>> {
        Ok(self.0.next(&work(of)?).map_err(refused)?.map(|due| json(&due)))
    }

    fn complete(&mut self, of: &str, id: &str, attempt: u32, wrote: &str) -> PyResult<()> {
        self.0.complete(&work(of)?, id, attempt, frames(wrote)?).map_err(refused)
    }

    fn choose(&mut self, of: &str, id: &str, attempt: u32, places: Vec<usize>) -> PyResult<()> {
        self.0.choose(&work(of)?, id, attempt, &places).map_err(refused)
    }

    fn retry(&mut self, of: &str, id: &str, attempt: u32) -> PyResult<()> {
        self.0.retry(&work(of)?, id, attempt).map_err(refused)
    }

    fn skip(&mut self, of: &str, id: &str, attempt: u32, reason: &str, message: &str) -> PyResult<()> {
        self.0.skip(&work(of)?, id, attempt, reason, message).map_err(refused)
    }
}

#[pymodule]
fn _native(m: &Bound<'_, PyModule>) -> PyResult<()> {
    m.add_class::<Catalog>()?;
    m.add_class::<Checked>()?;
    m.add_class::<Run>()?;
    m.add_class::<Channel>()?;
    m.add_function(wrap_pyfunction!(check, m)?)?;
    m.add("Problems", m.py().get_type::<Problems>())?;
    m.add("Refusal", m.py().get_type::<Refusal>())?;
    Ok(())
}
