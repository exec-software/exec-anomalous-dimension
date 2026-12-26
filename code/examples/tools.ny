# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module examples.tools
import nil.std.core
import nil.std.collections
import nil.std.io
import nil.std.nildata
import nil.std.system
import nil.std.text
import anomalous.application

# A trusted host binds one local, side-effect-free function. No symbol or
# source path is loaded from the declaration. This verb needs no grants.
fn main() -> i32
    if arg_count() != 1 then return 2 end if
    let source = read_text("code/examples/tools.nildata")
    if source.is_error() then return 1 end if
    let opened = open_application(source.unwrap())
    if opened.is_error() then return 1 end if
    let app = opened.unwrap()
    let request = plan_invocation(app, "example.tools.count", "count", "writing", "counter-1")
    if request.is_error() then return 1 end if
    let plan = request.unwrap()
    if plan.package_id != "example.tools" or plan.requires.len() != 0 or plan.needs_port or plan.gives != "number" then
        return 1
    end if
    let args = object_set(new_object().unwrap(), "body", string_value(arg(0)).unwrap()).unwrap()
    if not matches_arguments(app, plan.module_id, plan.verb_id, args) then return 1 end if
    let body = text_value(object_get(args, "body").unwrap().unwrap()).unwrap()
    writeln(Convert.i32_to_text(vec_length(split_whitespace(body))))
    return 0
end fn
