//! slickit for TypeScript: the kernel behind a few classes and one function (wasm-bindgen).
//!
//! Documents and messages cross as text, in protobuf's JSON form. A catalog, a checked flow, a
//! run and a channel stay on this side, as classes. Where the kernel answers with problems or a refusal, this
//! throws them as JSON text, `{"problems": [...]}` or `{"refusal": {...}}`, and `slickit` turns
//! that into the error a host catches. Nothing here checks or decides.

use wasm_bindgen::prelude::*;

fn json<T: serde::Serialize>(value: &T) -> String {
    serde_json::to_string(value).expect("the kernel's messages serialize")
}

fn problems(ps: &[slick::Problem]) -> JsValue {
    JsValue::from_str(&format!(r#"{{"problems":{}}}"#, json(&ps)))
}

fn refused(r: slick::Refusal) -> JsValue {
    JsValue::from_str(&format!(r#"{{"refusal":{}}}"#, json(&r)))
}

fn frames(text: &str) -> Result<Vec<slick::Frame>, JsValue> {
    serde_json::from_str(text).map_err(|e| JsValue::from_str(&format!("not a list of frames: {e}")))
}

/// The manifests a flow is checked against.
#[wasm_bindgen]
pub struct Catalog(slick::Catalog);

#[wasm_bindgen]
impl Catalog {
    #[wasm_bindgen(constructor)]
    #[allow(clippy::new_without_default)]
    pub fn new() -> Catalog {
        Catalog(slick::Catalog::new())
    }

    /// Adds one manifest, as JSON text.
    pub fn add(&mut self, text: &str) -> Result<(), JsValue> {
        slick::read(text).and_then(|m| self.0.add(m)).map_err(|p| problems(&[p]))
    }

    /// The manifests whose descriptions hold every word of `description`: a JSON list.
    pub fn find(&self, description: &str) -> String {
        json(&self.0.find(description))
    }
}

/// A flow that passed the check.
#[wasm_bindgen]
pub struct Checked(slick::Checked);

#[wasm_bindgen]
impl Checked {
    /// Every step a host will be handed, at any depth: a JSON list.
    pub fn steps(&self) -> String {
        json(&self.0.steps())
    }
}

/// Checks a flow, as JSON text, against a catalog.
#[wasm_bindgen]
pub fn check(catalog: &Catalog, flow: &str) -> Result<Checked, JsValue> {
    let flow = slick::read(flow).map_err(|p| problems(&[p]))?;
    slick::check(&catalog.0, &flow).map(Checked).map_err(|ps| problems(&ps))
}

/// One run of a flow: the component protocol.
#[wasm_bindgen]
pub struct Run(slick::Run);

#[wasm_bindgen]
impl Run {
    pub fn start(flow: &Checked, given: &str) -> Result<Run, JsValue> {
        slick::Run::start(&flow.0, frames(given)?).map(Run).map_err(refused)
    }

    /// A step that is due, as JSON, or nothing when no step is due.
    #[allow(clippy::should_implement_trait)] // a call of the protocol, with the same name in every language
    pub fn next(&mut self) -> Option<String> {
        self.0.next().map(|due| json(&due))
    }

    pub fn complete(&mut self, id: &str, attempt: u32, wrote: &str) -> Result<(), JsValue> {
        self.0.complete(id, attempt, frames(wrote)?).map_err(refused)
    }

    pub fn choose(&mut self, id: &str, attempt: u32, at: &str) -> Result<(), JsValue> {
        self.0.choose(id, attempt, &places(at)?).map_err(refused)
    }

    pub fn retry(&mut self, id: &str, attempt: u32) -> Result<(), JsValue> {
        self.0.retry(id, attempt).map_err(refused)
    }

    pub fn skip(&mut self, id: &str, attempt: u32, reason: &str, message: &str) -> Result<(), JsValue> {
        self.0.skip(id, attempt, reason, message).map_err(refused)
    }

    pub fn is_done(&self) -> bool {
        self.0.is_done()
    }

    pub fn result(&self) -> String {
        json(&self.0.result())
    }
}

fn places(text: &str) -> Result<Vec<usize>, JsValue> {
    serde_json::from_str(text).map_err(|e| JsValue::from_str(&format!("not places: {e}")))
}

fn work(text: &str) -> Result<slick::Work, JsValue> {
    serde_json::from_str(text).map_err(|e| JsValue::from_str(&format!("not a piece of work: {e}")))
}

/// The flows to open on a channel, each under its name there.
#[wasm_bindgen]
#[derive(Default)]
pub struct Flows(Vec<(String, slick::Checked)>);

#[wasm_bindgen]
impl Flows {
    #[wasm_bindgen(constructor)]
    pub fn new() -> Flows {
        Flows::default()
    }

    pub fn add(&mut self, name: String, flow: &Checked) {
        self.0.push((name, flow.0.clone()));
    }

    pub fn open(self) -> Result<Channel, JsValue> {
        slick::Channel::open(self.0).map(Channel).map_err(|ps| problems(&ps))
    }
}

/// Flows live on a channel.
#[wasm_bindgen]
pub struct Channel(slick::Channel);

#[wasm_bindgen]
impl Channel {
    /// `about` is a JSON list of places. Gives the place of the entry.
    pub fn post(&mut self, author: &str, name: &str, value: Option<String>, about: &str) -> Result<f64, JsValue> {
        let bad = |e: serde_json::Error| JsValue::from_str(&format!("not an entry: {e}"));
        let value = value.map(|v| serde_json::from_str(&v)).transpose().map_err(bad)?;
        let about = serde_json::from_str(about).map_err(bad)?;
        self.0.post(author, name, value, about).map(|n| n as f64).map_err(refused)
    }

    pub fn entries(&self) -> String {
        json(&self.0.entries())
    }

    pub fn endings(&self) -> String {
        json(&self.0.endings())
    }

    pub fn waiting(&self) -> String {
        json(&self.0.waiting())
    }

    pub fn circular(&self) -> String {
        json(&self.0.circular())
    }

    pub fn hints(&self) -> String {
        json(&self.0.hints())
    }

    pub fn steps(&self) -> String {
        json(&self.0.steps())
    }

    pub fn start(&mut self, of: &str) -> Result<(), JsValue> {
        self.0.start(&work(of)?).map_err(refused)
    }

    pub fn next(&mut self, of: &str) -> Result<Option<String>, JsValue> {
        Ok(self.0.next(&work(of)?).map_err(refused)?.map(|due| json(&due)))
    }

    pub fn complete(&mut self, of: &str, id: &str, attempt: u32, wrote: &str) -> Result<(), JsValue> {
        self.0.complete(&work(of)?, id, attempt, frames(wrote)?).map_err(refused)
    }

    pub fn choose(&mut self, of: &str, id: &str, attempt: u32, at: &str) -> Result<(), JsValue> {
        self.0.choose(&work(of)?, id, attempt, &places(at)?).map_err(refused)
    }

    pub fn retry(&mut self, of: &str, id: &str, attempt: u32) -> Result<(), JsValue> {
        self.0.retry(&work(of)?, id, attempt).map_err(refused)
    }

    pub fn skip(&mut self, of: &str, id: &str, attempt: u32, reason: &str, message: &str) -> Result<(), JsValue> {
        self.0.skip(&work(of)?, id, attempt, reason, message).map_err(refused)
    }
}
