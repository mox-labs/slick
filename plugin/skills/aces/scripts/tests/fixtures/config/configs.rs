use serde::Deserialize;

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ClosedConfig {
    pub x: u32,
}

#[derive(Deserialize)]
pub struct OpenConfig {
    pub x: u32,
}

#[derive(Deserialize)]
pub struct FlatConfig {
    #[serde(flatten)]
    pub rest: std::collections::HashMap<String, String>,
}

pub struct NotDeserializedConfig {
    pub x: u32,
}
