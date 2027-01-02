use std::collections::HashMap;

pub struct Registry {
    factories: HashMap<String, Box<dyn Fn() -> u32>>,
}

impl Registry {
    pub fn register(&mut self, type_url: &str, factory: Box<dyn Fn() -> u32>) -> &mut Self {
        self.factories.insert(type_url.to_string(), factory);
        self
    }
}
