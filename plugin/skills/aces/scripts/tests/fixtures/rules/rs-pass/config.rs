use serde::Deserialize;

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct RuntimeConfig {
    pub model: String,
}

#[derive(Debug, Deserialize)]
pub struct Message {
    pub text: String,
}
