//! Writes `src/gen` from the protos: buf writes the descriptor, prost writes the types and pbjson
//! their reading and writing in protobuf's JSON form. Python is given the descriptor itself, and
//! protobuf builds its classes from it: the files `protoc` writes for Python refuse to load under
//! any protobuf older than that `protoc`, and slickit runs where a host's components live.
//!
//!   cargo run --offline --manifest-path api/gen/Cargo.toml    # from the root; then `git diff`
//!
//! `google.protobuf.Any` and `Struct` become slick's own `Any` and `Struct` (`src/model.rs`): the
//! kernel holds no component's messages, so it keeps a config or a value as the JSON object it
//! was written as.

use std::path::Path;
use std::process::Command;

fn main() {
    let api = Path::new(env!("CARGO_MANIFEST_DIR")).parent().expect("api/");
    let out = api.parent().expect("the root").join("src/gen");
    let descriptor = Path::new(env!("CARGO_MANIFEST_DIR")).join("target/descriptor.binpb");
    let built = Command::new("buf").arg("build").arg("-o").arg(&descriptor).current_dir(api).status().expect("buf is on the PATH");
    assert!(built.success(), "buf build failed");
    let slicks = [(".google.protobuf.Any", "crate::Any"), (".google.protobuf.Struct", "crate::Struct")];

    let mut types = prost_build::Config::new();
    let mut json = pbjson_build::Builder::new();
    for (proto, rust) in slicks {
        types.extern_path(proto, rust);
        json.extern_path(proto, rust);
    }
    let scratch = descriptor.with_file_name("gen");
    std::fs::create_dir_all(&scratch).expect("a folder to generate into");
    types
        .out_dir(&scratch)
        .skip_protoc_run()
        .file_descriptor_set_path(&descriptor)
        .compile_protos(&[] as &[&str], &[] as &[&str])
        .expect("the types");
    json.out_dir(&scratch).register_descriptors(&std::fs::read(&descriptor).expect("the descriptor")).expect("a descriptor set");
    json.build(&[".slick.v1alpha1", ".xds.core.v3", ".xds.type.v3"]).expect("the JSON form");

    // Only what slick's protos are made of is kept: the rest of the descriptor (protoc-gen-validate,
    // google.protobuf) is what xDS imports.
    // prost names a file after its package as Rust spells it (`xds.r#type.v3`); the `r#` is left out.
    for package in ["slick.v1alpha1", "xds.core.v3", "xds.r#type.v3"] {
        for file in [format!("{package}.rs"), format!("{package}.serde.rs")] {
            let kept = file.replace("r#", "");
            std::fs::copy(scratch.join(&file), out.join(&kept)).unwrap_or_else(|e| panic!("{file}: {e}"));
            println!("wrote src/gen/{kept}");
        }
    }

    let python = "../crusts/python/python/slickit/protos.binpb";
    let built = Command::new("buf")
        .args(["build", "--as-file-descriptor-set", "--exclude-source-info", "-o", python])
        .current_dir(api)
        .status()
        .expect("buf is on the PATH");
    assert!(built.success(), "buf build failed");
    println!("wrote crusts/python/python/slickit/protos.binpb");
}
