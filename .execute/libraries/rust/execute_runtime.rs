// Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
// SPDX-License-Identifier: MIT
//
//! Execute runtime shim for Rust.
//!
//! A client of the runtime, not a second source of truth: it reads `.execute/`
//! and appends to the Enigama log, and never creates a directory or
//! initialises the store. See ../readme.md for the contract these shims share.
//!
//! Built as a plain module so it needs no crate registry:
//!   rustc --edition 2021 --cfg execute_runtime_main execute_runtime.rs

use std::collections::BTreeMap;
use std::fmt;
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};

pub const AREAS: [&str; 8] = [
    "runtime", "toolchain", "library", "files", "void", "temp", "pages", "code",
];

#[derive(Debug)]
pub enum Problem {
    /// No runtime at or above the start directory.
    NotFound,
    /// The config or log could not be read or written.
    Io(String),
    /// The config left the supported nildata subset; carries the line.
    Subset(String),
    /// An area name the contract does not define.
    UnknownArea(String),
}

impl fmt::Display for Problem {
    fn fmt(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Problem::NotFound => write!(formatter, "no .execute/project.nildata found"),
            Problem::Io(detail) => write!(formatter, "{detail}"),
            Problem::Subset(line) => {
                write!(formatter, "outside the supported subset: {line}")
            }
            Problem::UnknownArea(name) => {
                write!(formatter, "unknown area {name}; known: {}", AREAS.join(", "))
            }
        }
    }
}

/// Walk up from `start` for the directory holding `.execute/project.nildata`.
///
/// Answers `NotFound` rather than falling back to the current directory,
/// because guessing a root would write into the wrong project.
pub fn find_root(start: &Path) -> Result<PathBuf, Problem> {
    let mut current = start
        .canonicalize()
        .map_err(|problem| Problem::Io(problem.to_string()))?;
    loop {
        if current.join(".execute").join("project.nildata").is_file() {
            return Ok(current);
        }
        if !current.pop() {
            return Err(Problem::NotFound);
        }
    }
}

/// Read `.execute/project.nildata`, parsing only the documented subset.
///
/// A line outside the subset is an error rather than a skipped line: a partial
/// parse cannot be told apart from a complete one by the caller.
pub fn load(root: &Path) -> Result<BTreeMap<String, String>, Problem> {
    let path = root.join(".execute").join("project.nildata");
    let raw = fs::read_to_string(&path)
        .map_err(|problem| Problem::Io(format!("cannot read {}: {problem}", path.display())))?;

    let mut fields = BTreeMap::new();
    let mut inside_object = false;
    for line in raw.lines() {
        let text = line.trim();
        if text.is_empty() || text.starts_with('#') || text.starts_with("nildata ") {
            continue;
        }
        if text == "object" {
            inside_object = true;
            continue;
        }
        if text == "end object" {
            inside_object = false;
            continue;
        }
        let Some((key, value)) = text.split_once(" is ") else {
            return Err(Problem::Subset(text.to_string()));
        };
        let value = value.trim();
        if !inside_object
            || value.len() < 2
            || !value.starts_with('"')
            || !value.ends_with('"')
        {
            return Err(Problem::Subset(text.to_string()));
        }
        fields.insert(
            key.trim().to_string(),
            value[1..value.len() - 1].to_string(),
        );
    }
    Ok(fields)
}

/// Resolve a runtime area to a path.
pub fn area(root: &Path, name: &str) -> Result<PathBuf, Problem> {
    if !AREAS.contains(&name) {
        return Err(Problem::UnknownArea(name.to_string()));
    }
    if name == "code" {
        // code/ sits beside the runtime, never inside it.
        return Ok(root.join("code"));
    }
    Ok(root.join(".execute").join(name))
}

/// Append one line to the Enigama log.
///
/// Fails when Enigama is not initialised rather than creating the store: that
/// is `execute enigama init`'s job, and a shim inventing it would produce a
/// log the runtime does not know about.
pub fn log(root: &Path, message: &str) -> Result<(), Problem> {
    let path = root
        .join(".execute")
        .join("void")
        .join("enigama")
        .join("enigama.log");
    if !path.is_file() {
        return Err(Problem::Io(format!(
            "Enigama is not initialised ({} is absent); run 'execute enigama init'",
            path.display()
        )));
    }
    let mut handle = fs::OpenOptions::new()
        .append(true)
        .open(&path)
        .map_err(|problem| Problem::Io(problem.to_string()))?;
    writeln!(handle, "{message}").map_err(|problem| Problem::Io(problem.to_string()))
}

/// The shared conformance report. Every shim prints exactly this.
pub fn report(root: &Path) -> Result<String, Problem> {
    let fields = load(root)?;
    let field = |key: &str| fields.get(key).cloned().unwrap_or_else(|| "(unset)".into());

    let mut lines = vec![
        "execute runtime shim: rust".to_string(),
        format!("  name:        {}", field("name")),
        format!("  projectType: {}", field("projectType")),
        format!("  sdk:         {}", field("sdk")),
        format!("  enigama:     {}", field("enigama")),
    ];
    for name in AREAS {
        let present = if area(root, name)?.is_dir() { "present" } else { "absent" };
        lines.push(format!("  area {name:<9} {present}"));
    }
    Ok(lines.join("\n"))
}

#[cfg(execute_runtime_main)]
fn main() {
    let arguments: Vec<String> = std::env::args().collect();
    let start = arguments.get(1).map(String::as_str).unwrap_or(".");
    let root = match find_root(Path::new(start)) {
        Ok(found) => found,
        Err(_) => {
            eprintln!("execute: no .execute/project.nildata at or above {start}");
            std::process::exit(1);
        }
    };
    match report(&root) {
        Ok(text) => println!("{text}"),
        Err(problem) => {
            eprintln!("execute: {problem}");
            std::process::exit(1);
        }
    }
}
