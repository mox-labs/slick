use std::collections::HashMap;

pub struct Registry {
    factories: HashMap<String, Box<dyn Fn() -> u32>>,
}

impl Registry {
    pub fn register(&mut self, type_url: &str, factory: Box<dyn Fn() -> u32>) -> Result<(), String> {
        if self.factories.insert(type_url.to_string(), factory).is_some() {
            return Err(format!("duplicate registration: {type_url}"));
        }
        Ok(())
    }

    pub fn cache(&mut self, key: &str) {
        let mut seen = HashMap::new();
        seen.insert(key.to_string(), 1);
    }
}
