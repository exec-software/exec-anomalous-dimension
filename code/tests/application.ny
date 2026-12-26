# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.application
import nil.std.core
import nil.std.io
import nil.std.nildata
import nil.std.text
import anomalous.application
import anomalous.settings

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn altered(source: text, old: text, replacement: text) -> text
    let changed = replace_first(source, old, replacement)
    require(changed != source, "test missed: " + old)
    return changed
end fn

fn invalid(source: text, old: text, replacement: text, reason: text)
    let result = open_application(altered(source, old, replacement))
    require(result.is_error(), "accepted invalid declaration: " + replacement)
    require(contains(result.unwrap_error(), reason), result.unwrap_error())
end fn

fn view_name(root: Value, id: text) -> text
    let view = select_view(root, id).unwrap()
    return text_value(object_get(view, "id").unwrap().unwrap()).unwrap()
end fn

fn main() -> i32
    let source = read_text("code/examples/studio.nildata").unwrap()
    let studio = open_application(source).unwrap()
    let editor = "example.studio.editor"
    let preview = "example.studio.preview"
    let export = "example.studio.export"
    require(discover_modules(studio, "").len() == 3, "all blocks")
    require(discover_modules(studio, "  PROOFREAD ")[0] == preview, "keyword")
    require(discover_modules(studio, "export-text")[0] == export, "headless verb")
    require(discover_modules(studio, "text/plain").len() == 3, "type search")
    require(discover_modules(studio, "missing").len() == 0, "unknown query")
    require(view_name(studio, "") == "edit", "default layout")
    require(view_name(studio, "focus") == "focus", "named layout")
    require(select_view(studio, "no-such-view").is_error(), "unknown layout")
    let fallback = open_application(altered(source, "default is true", "default is false")).unwrap()
    require(view_name(fallback, "") == "edit", "first view fallback")

    require(compatible_ports(studio, editor, "draft", studio, preview, "content"), "compatible ports")
    require(not compatible_ports(studio, preview, "content", studio, editor, "draft"), "reverse direction")
    require(not compatible_ports(studio, editor, "missing", studio, preview, "content"), "unknown port")
    let other = open_application(replace(source, "example.studio", "example.another")).unwrap()
    require(compatible_ports(studio, editor, "draft", other, "example.another.preview", "content"), "cross-package ports")
    let image = open_application(altered(source, "text/plain", "image/png")).unwrap()
    require(not compatible_ports(image, editor, "draft", studio, preview, "content"), "different types")

    let theme = plan_property(studio, editor, "theme", "notes", "editor-1").unwrap()
    require(theme.owner.instance_id == "editor-1" and theme.owner.context_id == "notes", "property context")
    require(theme.property_name == "theme" and theme.value_type == "string", "property contract")
    require(theme.description == "Preferred writing theme.", "property description")
    require(discover_modules(studio, "WRITING THEME")[0] == editor, "property search")
    require(plan_property(studio, editor, "other", "notes", "editor-1").is_error(), "unknown property")
    require(plan_property(studio, preview, "theme", "notes", "editor-1").is_error(), "wrong module")
    require(plan_property(studio, editor, "theme", "", "editor-1").is_error(), "unscoped property")
    let reading = plan_module(studio, preview, "notes", "viewer-1").unwrap()
    require(reading.needs_port and reading.surface == "card", "missing placement requirements")
    let output = plan_port(studio, editor, "draft", "notes", "editor-1").unwrap()
    let input = plan_port(studio, preview, "content", "notes", "viewer-1").unwrap()
    require(output.direction == "out" and input.direction == "in" and input.content_type == "text/plain", "port details")
    require(output.owner.module_id == editor and input.owner.instance_id == "viewer-1", "lost owner")
    require(input.owner.context_id == "notes" and input.owner.package_version != "", "lost version or context")
    require(plan_port(studio, preview, "draft", "notes", "viewer-1").is_error(), "port from a different owner")
    require(plan_port(studio, editor, "draft", "", "editor-1").is_error(), "unscoped port")
    require(plan_module(studio, "missing", "notes", "editor-1").is_error(), "undeclared module")
    let headless_plan = plan_module(studio, export, "writing", "copy-1").unwrap()
    require(headless_plan.surface == "" and headless_plan.requires.len() == 1, "headless requirements")
    let plan = plan_invocation(studio, export, "export-text", "writing", "copy-1").unwrap()
    require(plan.package_id == "example.studio" and plan.module_id == export, "provenance")
    require(plan.context_id == "writing" and plan.instance_id == "copy-1", "identity")
    require(plan.requires.len() == 2 and plan.requires[0] == "note.read" and plan.requires[1] == "text.export", "requirements")
    require(headless_plan.requires.len() == 1, "verb widened an existing module plan")
    require(plan.gives == "text/plain" and not plan.needs_port, "result")
    require(plan_invocation(studio, editor, "export-text", "writing", "copy-1").is_error(), "wrong owner")
    require(plan_invocation(studio, export, "export-text", "", "copy-1").is_error(), "no context")
    require(plan_invocation(studio, export, "export-text", "writing", "../copy").is_error(), "invalid instance")
    let store = new_settings_store()
    let scope = settings_scope { package_id: plan.package_id, module_id: plan.module_id, context_id: plan.context_id }
    let host = bind_settings(store, scope, "preference", "read_write")
    require(write_setting(host, "format", text_setting(plan.gives), 0).status == "ok", "write in context")
    let second = settings_scope { package_id: plan.package_id, module_id: plan.module_id, context_id: "other" }
    let reader = bind_settings(store, second, "preference", "read")
    require(read_setting(reader, "format").status == "missing", "leaked to another context")
    close_settings(host)
    require(read_setting(host, "format").status == "denied", "stale binding")
    close_settings(reader)

    # A valid package may offer just a headless action without a page.
    let headless = read_text("code/examples/tools.nildata").unwrap()
    let tools = open_application(headless).unwrap()
    require(select_view(tools, "").is_error(), "headless package gained a layout")
    require(plan_invocation(tools, "example.tools.count", "count", "draft", "count-1").unwrap().requires.len() == 0, "implicit authority")
    let count = "example.tools.count"
    let args = from_json("{\"body\":\"test\"}").unwrap()
    require(matches_arguments(tools, count, "count", args), "string argument rejected")
    require(not matches_arguments(tools, count, "count", new_object().unwrap()), "missing argument")
    require(not matches_arguments(tools, count, "count", from_json("{\"body\":3}").unwrap()), "wrong type")
    require(not matches_arguments(tools, count, "count", from_json("{\"body\":\"ok\",\"extra\":1}").unwrap()), "extra argument")
    require(not matches_arguments(tools, count, "unknown", new_object().unwrap()), "unknown verb")
    require(matches_arguments(studio, editor, "clear", new_object().unwrap()), "empty arguments")
    invalid(headless, "type is \"string\"", "type is \"pointer\"", "verb arguments")
    invalid(headless, "      verbs is", "      requires is an object\n        requiresPort is true\n      end object\n      verbs is", "required port")
    invalid(source, "preview1", "final", "unsupported")
    invalid(source, "example.studio.preview", editor, "duplicate module")
    invalid(source, "example.studio.preview", "example.other.preview", "namespace")
    invalid(source, "kind is \"card\"", "kind is \"window\"", "module kind")
    invalid(source, "item is \"example.studio.editor\"", "item is \"example.studio.export\"", "declared card")
    invalid(source, "item is \"example.studio.preview\"", "item is \"example.studio.deleted\"", "declared card")
    invalid(source, "default is true", "mine is true", "shipped view")
    invalid(source, "id is \"focus\"", "id is \"focus\"\n      default is true", "multiple default")
    invalid(source, "direction is \"in\"", "direction is \"both\"", "typed input")
    invalid(source, "item is \"note.read\"", "item is \"note.read\"\n          item is \"note.read\"", "requirements")
    invalid(source, "item is \"text.export\"", "item is true", "verb")
    invalid(source, "requiresPort is true", "requiresPort is 1", "requiresPort")
    invalid(source, "by is \"Example\"", "by is \"Example\"\n  grant is true", "unsupported")
    writeln("application checks passed")
    return 0
end fn
