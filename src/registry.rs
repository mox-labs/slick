//! The [`TypedExtensionRegistry`]: a config's type URL to what builds an extension from the config. It is
//! filled by a builder and does not change after. Registration is a call: what a static initialiser
//! registers is missing on wasm32, where those do not run.

use std::collections::BTreeMap;
use std::fmt;

use serde_json::Value;

use crate::model::bare;

/// Why [`TypedExtensionRegistry::create`] built nothing.
#[derive(Debug)]
pub enum RegistryError<E> {
    UnknownTypeUrl {
        type_url: String,
        available: Vec<String>,
    },
    /// The factory refused the config.
    Factory {
        type_url: String,
        source: E,
    },
}

impl<E: fmt::Display> fmt::Display for RegistryError<E> {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::UnknownTypeUrl { type_url, available } => {
                write!(f, "nothing is registered for the config type {type_url}. Registered: {}", available.join(", "))
            }
            Self::Factory { type_url, source } => write!(f, "the config {type_url} was refused: {source}"),
        }
    }
}

impl<E: fmt::Debug + fmt::Display> std::error::Error for RegistryError<E> {}

type Factory<T, E> = Box<dyn Fn(&Value) -> Result<T, E> + Send + Sync>;

pub struct TypedExtensionRegistryBuilder<T, E>(BTreeMap<String, Factory<T, E>>);

impl<T, E> TypedExtensionRegistryBuilder<T, E> {
    #[allow(clippy::new_without_default)]
    pub fn new() -> Self {
        Self(BTreeMap::new())
    }

    /// Registers a factory for a type URL, with or without its prefix. The last one for a type wins.
    #[must_use]
    pub fn register(mut self, type_url: &str, factory: impl Fn(&Value) -> Result<T, E> + Send + Sync + 'static) -> Self {
        self.0.insert(bare(type_url).to_owned(), Box::new(factory));
        self
    }

    pub fn build(self) -> TypedExtensionRegistry<T, E> {
        TypedExtensionRegistry(self.0)
    }
}

pub struct TypedExtensionRegistry<T, E>(BTreeMap<String, Factory<T, E>>);

impl<T, E> TypedExtensionRegistry<T, E> {
    /// Builds from a config's type URL and its fields.
    pub fn create(&self, type_url: &str, value: &Value) -> Result<T, RegistryError<E>> {
        let type_url = bare(type_url).to_owned();
        match self.0.get(&type_url) {
            Some(factory) => factory(value).map_err(|source| RegistryError::Factory { type_url, source }),
            None => Err(RegistryError::UnknownTypeUrl { type_url, available: self.0.keys().cloned().collect() }),
        }
    }
}
