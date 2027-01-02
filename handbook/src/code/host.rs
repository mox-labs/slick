use std::fs::read_to_string;

use serde_json::{json, Value};
use slick::{check, drive, Any, Catalog, Component, Failure, Frame, TypedExtensionRegistryBuilder};

const TEXT: &str = "mock.v1.Text";

fn text(says: &str) -> Frame {
    let fields = json!({ "says": says }).as_object().unwrap().clone();
    Frame { name: TEXT.into(), value: Some(Any::typed_struct(TEXT, fields)), ..Default::default() }
}

fn says(frame: &Frame) -> String {
    frame.value.as_ref().unwrap().typed().1["says"].as_str().unwrap().to_owned()
}

// One function for each config type. It takes the config and gives back the component.
fn writer(config: &Value) -> Result<Component, Failure> {
    let style = config["style"].as_str().ok_or("a writer needs a style")?.to_owned();
    Ok(Box::new(move |_, _| Ok(vec![text(&format!("Tea, described {style}."))])))
}

fn shortest(_: &Value) -> Result<Component, Failure> {
    Ok(Box::new(|drafts, _| Ok(drafts.iter().map(says).min_by_key(String::len).map(|s| text(&s)).into_iter().collect())))
}

fn main() -> Result<(), Failure> {
    let typed = TypedExtensionRegistryBuilder::new()
        .register("mock.v1.WriterConfig", writer)
        .register("mock.v1.ShortestConfig", shortest)
        .build();

    let mut catalog = Catalog::default();
    for file in ["writer.json", "judge.json"] {
        let manifest = slick::read(&read_to_string(file)?).map_err(|p| p.message)?;
        catalog.add(manifest).map_err(|p| p.message)?;
    }
    let flow = check(&catalog, &slick::read(&read_to_string("flow.json")?).map_err(|p| p.message)?).map_err(|p| format!("{p:?}"))?;
    let result = drive(&flow, &typed, vec![], 0, |due, why| eprintln!("{} {why}", due.id))?;

    for frame in result.construct.iter().flat_map(|c| c.frames()).filter(|f| !f.name.contains('.')) {
        println!("{} {} {}", frame.name, frame.author, says(frame));
    }
    println!("achieved {}", result.established.join(","));
    Ok(())
}
