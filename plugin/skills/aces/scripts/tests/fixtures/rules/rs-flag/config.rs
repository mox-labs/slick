use serde::Deserialize;

/// Runtime options.
#[derive(Debug, Deserialize)]
pub struct RuntimeConfig {
    pub model: String,
}
