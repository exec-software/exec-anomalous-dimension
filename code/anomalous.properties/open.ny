# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.properties

import nil.std.core
import anomalous.admission
import anomalous.application
import anomalous.settings

# Independent policy, chosen by a trusted host after it authorizes this
# caller and placement. A package declares shape, never label or access.
pub struct property_rule
    package_id: text
    package_version: text
    module_id: text
    property_name: text
    value_type: text
    label: text
    access: text
end struct

# Host only. Keep this object, its store and its parent out of client code.
# Acquire a single-key settings slot only during each serialized operation.
pub class property_binding
    store: settings_store
    session: admission_session
    source: text
    scope: settings_scope
    property_name: text
    setting_kind: text
    label: text
    access: text
    last_tick: i64
    expires: i64
    active: bool
end class

fn storage_kind(value_type: text) -> text
    if value_type == "string" then return "text" end if
    if value_type == "number" then return "integer" end if
    if value_type == "boolean" then return "boolean" end if
    return ""
end fn

fn acquire(binding: property_binding) -> settings_session
    return bind_setting(binding.store, binding.scope, binding.label, binding.property_name, binding.access)
end fn

# Raw source is revalidated here. A caller-supplied plan cannot authorize
# an undeclared property, a different edition, or a different placement.
pub fn open_property(store: settings_store, session: admission_session, source: text,
                     rule: property_rule, now: i64, expires: i64) -> property_binding
    let who = session.subject
    let scope = settings_scope {
        package_id: rule.package_id, module_id: rule.module_id, context_id: who.context_id
    }
    let mut binding = property_binding {
        store: store, session: session, source: "", scope: scope, property_name: rule.property_name,
        setting_kind: storage_kind(rule.value_type), label: rule.label, access: rule.access,
        last_tick: now, expires: expires, active: false
    }
    if not session.active or now < 0 or expires <= now or binding.setting_kind == "" then return binding end if
    let app = open_application(source)
    if app.is_error() then return binding end if
    let planned = plan_property(app.unwrap(), rule.module_id, rule.property_name, who.context_id, who.instance_id)
    if planned.is_error() then return binding end if
    let plan = planned.unwrap()
    if plan.owner.package_id != rule.package_id or plan.owner.package_version != rule.package_version or
       plan.value_type != rule.value_type then return binding end if
    let slot = acquire(binding)
    let current = settings_current(slot)
    close_settings(slot)
    if not current then return binding end if
    binding.source = source
    binding.active = true
    return binding
end fn

pub fn close_property(binding: property_binding) -> bool
    let mut held = binding
    let active = held.active
    held.active = false
    held.source = ""
    return active
end fn

fn current(binding: property_binding, generation: text, source: text,
           subject: admission_subject, now: i64) -> bool
    if not binding.active then return false end if
    if not admission_session_current(binding.session, generation, subject) or
       source != binding.source or now < binding.last_tick or now >= binding.expires then
        close_property(binding)
        return false
    end if
    let mut held = binding
    held.last_tick = now
    return true
end fn

# Recheck the existing session and scoped property. No new property access,
# data, settings handle, or live verb approval is returned by this operation.
pub fn resolve_card_settings(binding: property_binding, generation: text, source: text,
                             subject: admission_subject, now: i64) -> Result<card_settings_plan, text>
    if not current(binding, generation, source, subject, now) then return Result.Error("denied") end if
    let slot = acquire(binding)
    let available = settings_current(slot)
    close_settings(slot)
    if not available then return Result.Error("denied") end if
    let app = open_application(binding.source)
    if app.is_error() then return Result.Error("denied") end if
    return plan_card_settings(app.unwrap(), binding.scope.module_id, binding.scope.context_id, subject.instance_id)
end fn

fn withheld(status: text) -> setting_result
    let empty = setting_value { kind: "", content: "", quantity: 0, enabled: false }
    return setting_result { status: status, version: 0, label: "", setting: empty }
end fn

pub fn read_property(binding: property_binding, generation: text, source: text,
                     subject: admission_subject, now: i64) -> setting_result
    if not current(binding, generation, source, subject, now) then return withheld("denied") end if
    let slot = acquire(binding)
    let result = read_setting(slot, binding.property_name)
    close_settings(slot)
    if result.status == "ok" and result.setting.kind != binding.setting_kind then
        return withheld("type_mismatch")
    end if
    return result
end fn

pub fn write_property(binding: property_binding, generation: text, source: text,
                      subject: admission_subject, now: i64, value: setting_value,
                      expected_version: i64) -> setting_result
    if not current(binding, generation, source, subject, now) or binding.access != "read_write" then
        return withheld("denied")
    end if
    if value.kind != binding.setting_kind then return withheld("type_mismatch") end if
    let slot = acquire(binding)
    let result = write_setting(slot, binding.property_name, value, expected_version)
    close_settings(slot)
    return result
end fn
