# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.card_settings
import nil.std.core
import nil.std.io
import nil.std.nildata
import nil.std.text
import anomalous.application
import anomalous.admission
import anomalous.warrant
import anomalous.properties
import anomalous.settings

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn reject(source: text, old: text, replacement: text)
    let changed = replace_first(source, old, replacement)
    require(changed != source and open_application(changed).is_error(), "invalid settings: " + replacement)
end fn

fn check_plans(source: text)
    let card = "example.keyboard.shortcuts"
    let app = open_application(source).unwrap()
    require(discover_modules(app, "keyboard preferences")[0] == card, "settings title search")
    for route in ["inline", "overlay", "uniscreen"]
        let data = open_application(replace_first(source, "inline", route)).unwrap()
        let plan = plan_card_settings(data, card, "desk", "keyboard-1").unwrap()
        require(plan.title == "Keyboard preferences" and plan.route == route, "settings route")
        require(plan.package_version == "1.0.0" and plan.action.package_id == "example.keyboard", "edition")
        require(plan.action.verb_id == "preferences" and plan.action.module_id == card, "local action")
        require(plan.action.requires.len() == 2 and plan.action.requires[0] == "keyboard.read" and
                plan.action.requires[1] == "layout.read", "lost requirements")
    end for
    let studio = open_application(read_text("code/examples/studio.nildata").unwrap()).unwrap()
    require(plan_card_settings(studio, "example.studio.editor", "desk", "e").is_error(), "invented settings")
    require(plan_card_settings(app, card, "", "i").is_error(), "missing context")
    require(plan_card_settings(app, card, "desk", "").is_error(), "missing instance")
    require(plan_card_settings(app, "other", "desk", "i").is_error(), "unknown module")
    reject(source, "inline", "system")
    reject(source, "Keyboard preferences", " ")
    reject(source, "kind is \"card\"", "kind is \"bar\"")
    reject(source, "action is \"preferences\"", "action is \"other\"")
    reject(source, "action is", "launch is \"alternate\"\n        action is")
    reject(source, "action is", "scope is \"other\"\n        action is")
    reject(source, "action is", "unknown is")
    reject(source, "Show layout options.\"", "Show layout options.\"\n          takes is an object\n            id is an object\n              description is \"Key\"\n              type is \"string\"\n            end object\n          end object")
    let initial = plan_card_launch(app, card, "desk", "", "first", false).unwrap()
    require(initial.disposition == "start" and initial.owner.instance_id == "first", "initial action")
    let focus = plan_card_launch(app, card, "desk", "first", "next", false).unwrap()
    require(focus.disposition == "focus" and focus.owner.instance_id == "first", "single-instance focus")
    let second = plan_card_launch(app, card, "desk", "first", "next", true).unwrap()
    require(second.disposition == "alternate" and second.owner.instance_id == "next", "alternate")
    let repeatable = open_application(replace_first(source, "false", "true")).unwrap()
    require(plan_card_launch(repeatable, card, "desk", "first", "next", false).unwrap().disposition == "start",
            "repeatable intent")
    require(plan_card_launch(app, card, "desk", "first", "first", true).is_error(), "alternate aliases live")
    require(plan_card_launch(app, card, "desk", "first", "", true).is_error(), "missing fresh ID")
    require(plan_card_launch(app, card, "desk", "!", "new", false).is_error(), "malformed live ID")
    require(plan_card_launch(studio, "example.studio.export", "desk", "", "new", false).is_error(), "headless")
end fn

fn caller(instance: text) -> admission_subject
    return admission_subject {
        principal_id: "owner", session_id: "session-1", actor: actor_person, context_id: "desk",
        instance_id: instance, target_id: "shortcuts", target_generation: 3
    }
end fn

fn settings_rule() -> admission_rule
    return admission_rule {
        package_id: "example.keyboard", package_version: "1.0.0",
        module_id: "example.keyboard.shortcuts", verb_id: "preferences",
        capabilities: ["keyboard.read", "layout.read"], gives: "", consequence: consequence_preference
    }
end fn

fn check_admission(source: text)
    let who = caller("keyboard-1")
    let rule = settings_rule()
    let args = new_object().unwrap()
    let approved = issue_admission(source, who, rule, args, 10, 20)
    require(is_allowed(approved.verdict) and revoke_admission(approved.grant), "settings approval control")
    let mut incomplete = settings_rule()
    incomplete.capabilities = ["keyboard.read"]
    let denied = issue_admission(source, who, incomplete, args, 10, 20)
    require(not is_allowed(denied.verdict), "settings bypassed verb requirement")
    require(not is_allowed(consume_admission(denied.grant, source, who, rule.module_id, rule.verb_id,
                                            args, 11, true)), "denied settings executed")

    let ports = "ports is an array\n        item is an object\n          id is \"layout\"\n" +
        "          title is \"Layout\"\n          direction is \"in\"\n          accepts is an array\n" +
        "            item is \"text/plain\"\n          end array\n        end object\n      end array\n" +
        "      requires is an object\n        requiresPort is true"
    let connected = replace_first(source, "requires is an object", ports)
    let app = open_application(connected).unwrap()
    let panel = plan_card_settings(app, rule.module_id, who.context_id, who.instance_id).unwrap()
    let launch = plan_card_launch(app, rule.module_id, who.context_id, "", who.instance_id, false).unwrap()
    require(panel.action.needs_port and launch.owner.needs_port, "live port requirement lost")
    let refused = issue_admission(connected, who, rule, args, 10, 20)
    require(not is_allowed(refused.verdict), "admission invented a live port")
    require(not is_allowed(consume_admission(refused.grant, connected, who, rule.module_id, rule.verb_id,
                                            args, 11, true)), "port-dependent settings executed")
end fn

fn check_read_only(store: settings_store, source: text)
    # The same context can have a second instance with independent read access.
    let who = caller("keyboard-2")
    let session = start_admission_session(who, "epoch-7", "approval-read")
    let extra = "verbs is an array\n        item is an object\n          id is \"inspect\"\n" +
        "          description is \"Inspect shortcuts.\"\n        end object"
    let declared = replace_first(source, "verbs is an array", extra)
    let rule = property_rule {
        package_id: "example.keyboard", package_version: "1.0.0", module_id: "example.keyboard.shortcuts",
        property_name: "layout", value_type: "string", label: "preference", access: "read"
    }
    let reader = open_property(store, session, declared, rule, 10, 20)
    require(reader.active, "read-only binding")
    let mut inspection = settings_rule()
    inspection.verb_id = "inspect"
    inspection.capabilities = ["keyboard.read"]
    let args = new_object().unwrap()
    let pending = issue_session_admission(session, declared, inspection, args, 10, 20)
    require(is_allowed(pending.verdict), "pending inspection")
    let panel = resolve_card_settings(reader, "epoch-7", declared, who, 11).unwrap()
    require(panel.action.instance_id == who.instance_id and panel.action.verb_id == "preferences", "reader route")
    let refused = write_property(reader, "epoch-7", declared, who, 12, text_setting("other"), 1)
    require(refused.status == "denied" and refused.version == 0, "navigation granted a write")
    let after = read_property(reader, "epoch-7", declared, who, 12)
    require(after.status == "ok" and after.version == 1 and after.label == "preference" and
            after.setting.content == "colemak", "read-only scope changed")
    let spent = consume_session_admission(session, pending, "epoch-7", declared, who,
                                          rule.module_id, "inspect", args, 13, true)
    require(spent.allowed and check_admission_receipt(session, spent), "navigation spent a pending approval")
    let replay = consume_session_admission(session, pending, "epoch-7", declared, who,
                                           rule.module_id, "inspect", args, 14, true)
    require(not replay.allowed and replay.sequence == 0 and check_admission_receipt(session, spent),
            "pending inspection was not one-shot")
end fn

fn check_binding(source: text)
    let store = new_settings_store()
    let who = caller("keyboard-1")
    let session = start_admission_session(who, "epoch-7", "approval-1")
    let rule = property_rule {
        package_id: "example.keyboard", package_version: "1.0.0", module_id: "example.keyboard.shortcuts",
        property_name: "layout", value_type: "string", label: "preference", access: "read_write"
    }
    let live = open_property(store, session, source, rule, 10, 20)
    require(write_property(live, "epoch-7", source, who, 10, text_setting("colemak"), 0).version == 1, "save")
    check_read_only(store, source)
    let panel = resolve_card_settings(live, "epoch-7", source, who, 12).unwrap()
    require(panel.action.context_id == "desk" and panel.action.instance_id == "keyboard-1", "changed placement")
    let after = read_property(live, "epoch-7", source, who, 12)
    require(after.version == 1 and after.setting.content == "colemak", "lost property scope")
    require(resolve_card_settings(live, "epoch-7", source, caller("keyboard-2"), 13).is_error(), "rebind")
    require(resolve_card_settings(live, "epoch-7", source, who, 13).is_error(), "revived retired binding")
    let retired = start_admission_session(who, "epoch-7", "approval-2")
    let stale = open_property(store, retired, source, rule, 10, 20)
    require(stale.active, "could not set up stale binding")
    require(resolve_card_settings(stale, "epoch-6", source, who, 11).is_error(), "generation")
    let edited = open_property(store, session, source, rule, 10, 20)
    require(edited.active, "could not set up edited binding")
    require(resolve_card_settings(edited, "epoch-7", source + "\n", who, 10).is_error(), "source changed")
    let expired = open_property(store, session, source, rule, 10, 20)
    require(expired.active, "could not set up expired binding")
    require(resolve_card_settings(expired, "epoch-7", source, who, 20).is_error(), "expiry")
    let rollback = open_property(store, session, source, rule, 10, 20)
    require(rollback.active, "could not set up rollback binding")
    require(resolve_card_settings(rollback, "epoch-7", source, who, 9).is_error(), "clock rollback")
    let gone = open_property(store, session, source, rule, 10, 20)
    require(gone.active, "could not set up gone binding")
    require(close_settings_store(store).unwrap(), "close store")
    require(resolve_card_settings(gone, "epoch-7", source, who, 12).is_error(), "closed store")
    let revoked = open_property(new_settings_store(), session, source, rule, 10, 20)
    require(revoked.active, "could not set up revoked binding")
    require(revoke_admission_session(session), "revoke")
    require(resolve_card_settings(revoked, "epoch-7", source, who, 13).is_error(), "revoked parent")
end fn

fn main() -> i32
    let source = read_text("code/examples/card-settings.nildata").unwrap()
    check_plans(source)
    check_admission(source)
    check_binding(source)
    writeln("Card settings checks passed")
    return 0
end fn
