# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module examples.property_host

import nil.std.core
import nil.std.io
import nil.std.security
import nil.std.system
import nil.std.text
import nil.std.collections
import anomalous.admission
import anomalous.properties
import anomalous.settings
import anomalous.warrant

# This private pipe belongs exclusively to the trusted supervisor in
# tests/property_host.py. It identifies the sending process and supplies
# the role and tick. Never connect client input directly to this process.
fn identity(name: text, actor: i64) -> admission_subject
    return admission_subject {
        principal_id: name, actor: actor, session_id: random_hex(16).unwrap(),
        context_id: "draft", instance_id: "editor-1", target_id: "profile", target_generation: 1
    }
end fn

fn theme_rule(access: text) -> property_rule
    return property_rule {
        package_id: "example.studio", package_version: "1.0.0", module_id: "example.studio.editor",
        property_name: "theme", value_type: "string", label: "personal", access: access
    }
end fn

fn decimal(data: text) -> i64
    let value = Convert.try_to_i64(data).unwrap_or(-1)
    if Convert.i64_to_text(value) != data then return -1 end if
    return value
end fn

fn answer(result: setting_result) -> text
    if result.status != "ok" then return result.status end if
    # Only these two values belong in the example's line protocol.
    let name = result.setting.content
    if name != "dark" and name != "light" then return "denied" end if
    return "ok " + Convert.i64_to_text(result.version) + " " + name
end fn

fn dispatch(binding: property_binding, who: admission_subject, generation: text,
            source: text, tokens: vec<text>) -> text
    let tick = decimal(vec_get(tokens, 1).unwrap())
    let operation = vec_get(tokens, 2).unwrap()
    if operation == "close" and vec_length(tokens) == 3 then
        revoke_admission_session(binding.session)
        close_property(binding)
        return "closed"
    end if
    if operation == "read" and vec_length(tokens) == 3 then
        return answer(read_property(binding, generation, source, who, tick))
    end if
    if operation != "set" or vec_length(tokens) != 5 then return "denied" end if
    let value = vec_get(tokens, 3).unwrap()
    let version = decimal(vec_get(tokens, 4).unwrap())
    if (value != "dark" and value != "light") or version < 0 then return "denied" end if
    return answer(write_property(binding, generation, source, who, tick, text_setting(value), version))
end fn

fn serve(store: settings_store, generation: text, source: text) -> i32
    let person = identity("editor", actor_person)
    let agent = identity("assistant", actor_agent)
    let editor = start_admission_session(person, generation, random_hex(16).unwrap())
    let assistant = start_admission_session(agent, generation, random_hex(16).unwrap())
    let writer = open_property(store, editor, source, theme_rule("read_write"), 0, 1000)
    let reader = open_property(store, assistant, source, theme_rule("read"), 0, 1000)
    if not writer.active or not reader.active then return 3 end if
    writeln("ready")
    flush()
    while true
        let input = read_line_option()
        if not input.is_some() then break end if
        let line = input.unwrap()
        if line.len() > 96 then return 4 end if
        let tokens = split(line, " ")
        if vec_length(tokens) < 3 then return 4 end if
        let sender = vec_get(tokens, 0).unwrap()
        if sender == "editor" then
            writeln(dispatch(writer, person, generation, source, tokens))
        else if sender == "assistant" then
            writeln(dispatch(reader, agent, generation, source, tokens))
        else
            return 4
        end if
        flush()
    end while
    revoke_admission_session(editor)
    revoke_admission_session(assistant)
    close_property(writer)
    close_property(reader)
    return 0
end fn

fn main() -> i32
    if arg_count() != 2 or (arg(0) != "create" and arg(0) != "open") then return 2 end if
    # This demo pins one trusted, immutable declaration for the host lifetime.
    let source = read_text("code/examples/studio.nildata").unwrap()
    let generation = read_line_option().unwrap_or("")
    if generation.len() != 32 then return 2 end if
    let opened = open_persistent_settings(arg(1), arg(0) == "create")
    if opened.status != "ok" then return 3 end if
    let code = serve(opened.store, generation, source)
    if close_settings_store(opened.store).is_error() then return 5 end if
    return code
end fn
