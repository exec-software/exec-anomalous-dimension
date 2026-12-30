# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.network

import nil.std.core
import nil.std.nildata
import nil.std.text
import anomalous.admission
import anomalous.warrant

# Detached observations. The host owns provenance, freshness and disclosure.
# Device identity and a lease server address are not part of these views.
pub struct network_device
    opened: bool
    kept: bool
    receive_buffers: i64
    refusal: text
end struct

pub struct network_address
    discovered: bool
    claimed: bool
    held_after: bool
    address: Option<text>
    lease_seconds: Option<i64>
    refusal: text
end struct

# None means any. Explicit zero is a value in every numeric field.
pub struct firewall_rule
    at: i64
    allows: bool
    protocol: Option<i64>
    to_port: Option<i64>
    source: Option<text>
    source_prefix: Option<i64>
end struct

pub struct firewall_policy
    moment: text
    sequence: Option<text>
    default_refuses: bool
    rules: array<firewall_rule>
end struct

# Only called after checking that the record contains every named field.
fn member(data: Value, key: text) -> Value
    return object_get(data, key).unwrap().unwrap()
end fn

fn is_label(data: Value, key: text, expected: text) -> bool
    return text_value(member(data, key)).unwrap_or("") == expected
end fn

fn unsigned(data: Value, limit: i64) -> i64
    if kind(data).unwrap_or("") != "integer" then return -1 end if
    if starts_with(numeric_text(data).unwrap_or(""), "-") then return -1 end if
    let n = as_i64(data).unwrap_or(-1)
    if n < 0 or n > limit then return -1 end if
    return n
end fn

# Kernel records are flat and bounded. NILData rejects duplicate keys.
# Explicitly test presence before reading any nullable value.
fn report(line: text, event: text, keys: array<text>) -> Result<Value, text>
    if line.len() == 0 or line.len() > 1024 or contains(line, "\r") or contains(line, "\n") then
        return Result.Error("Expected one bounded network record.")
    end if
    let parsed = from_json(line)
    if parsed.is_error() then return Result.Error("Invalid network JSON.") end if
    let data = parsed.unwrap()
    if kind(data).unwrap_or("") != "object" or size(data).unwrap_or(-1) != keys.len() + 3 then
        return Result.Error("Unexpected network record shape.")
    end if
    for key in ["schema", "event", "level"]
        if not object_has(data, key).unwrap_or(false) then return Result.Error("Missing network header.") end if
    end for
    if unsigned(member(data, "schema"), 1) != 1 or not is_label(data, "event", event) or
       not is_label(data, "level", "info") then return Result.Error("Wrong network event or schema.") end if
    for key in keys
        if not object_has(data, key).unwrap_or(false) then return Result.Error("Missing network field: " + key) end if
    end for
    return Result.Ok(data)
end fn

# The kernel emits decimal octets without leading zeros.
fn ipv4(address: text) -> bool
    if address.len() < 7 or address.len() > 15 then return false end if
    let mut dots: i64 = 0
    let mut digits: i64 = 0
    let mut part: i64 = 0
    let mut i: i64 = 0
    while i < address.len()
        let ch = byte_at(address, i)
        if ch == 46 then
            if digits == 0 or dots == 3 then return false end if
            digits = 0
            part = 0
            dots = dots + 1
        else
            if ch < 48 or ch > 57 or (digits > 0 and part == 0) then return false end if
            part = part * 10 + ch - 48
            if part > 255 then return false end if
            digits = digits + 1
        end if
        i = i + 1
    end while
    return dots == 3 and digits > 0
end fn

fn valid_reason(reason: text) -> bool
    if reason.len() > 96 then return false end if
    let mut i: i64 = 0
    while i < reason.len()
        let ch = byte_at(reason, i)
        if ch != 95 and (ch < 97 or ch > 122) and (ch < 48 or ch > 57) then return false end if
        i = i + 1
    end while
    return true
end fn

fn valid_mac(mac: text, opened: bool) -> bool
    if not opened then return mac == "00:00:00:00:00:00" end if
    if mac.len() != 17 or mac == "00:00:00:00:00:00" then return false end if
    let mut i: i64 = 0
    while i < 17
        let ch = byte_at(mac, i)
        if i % 3 == 2 then
            if ch != 58 then return false end if
        else
            if (ch < 48 or ch > 57) and (ch < 97 or ch > 102) then return false end if
        end if
        i = i + 1
    end while
    let low = byte_at(mac, 1)
    if low >= 97 then return (low - 97) % 2 == 0 end if
    return low % 2 == 0
end fn

pub fn network_device_read(line: text) -> Result<network_device, text>
    let record = report(line, "kernel.network_device", ["opened", "refusal", "mac", "buffers", "kept"])
    if record.is_error() then return Result.Error(record.unwrap_error()) end if
    let data = record.unwrap()
    let opened = bool_value(member(data, "opened"))
    let kept = bool_value(member(data, "kept"))
    let buffers = unsigned(member(data, "buffers"), 65535)
    let refusal = text_value(member(data, "refusal")).unwrap_or("?")
    if opened.is_error() or kept.is_error() or buffers < 0 or not valid_reason(refusal) then
        return Result.Error("Invalid device fields.")
    end if
    if opened.unwrap() != (refusal == "") or (kept.unwrap() and not opened.unwrap()) or
       (opened.unwrap() and buffers == 0) or not valid_mac(text_value(member(data, "mac")).unwrap_or(""), opened.unwrap()) then
        return Result.Error("Inconsistent device report.")
    end if
    return Result.Ok(network_device {
        opened: opened.unwrap(), kept: kept.unwrap(), receive_buffers: buffers, refusal: refusal
    })
end fn

pub fn network_address_read(line: text) -> Result<network_address, text>
    let record = report(line, "kernel.network_device.address", [
        "held_before", "discovered", "discover_refusal", "offered", "offer_refusal", "claimed",
        "claim_refusal", "granted", "granted_by", "lease_seconds", "lease_named", "held_after", "polls"
    ])
    if record.is_error() then return Result.Error(record.unwrap_error()) end if
    let data = record.unwrap()
    let discovered = bool_value(member(data, "discovered"))
    let claimed = bool_value(member(data, "claimed"))
    let held = bool_value(member(data, "held_after"))
    let named = bool_value(member(data, "lease_named"))
    let seconds = unsigned(member(data, "lease_seconds"), 4294967295)
    if bool_value(member(data, "held_before")).unwrap_or(true) or discovered.is_error() or
       claimed.is_error() or held.is_error() or named.is_error() or seconds < 0 or
       unsigned(member(data, "polls"), 4294967295) < 0 then return Result.Error("Invalid lease fields.") end if
    let offered = text_value(member(data, "offered")).unwrap_or("")
    let granted = text_value(member(data, "granted")).unwrap_or("")
    let server = text_value(member(data, "granted_by")).unwrap_or("")
    if not ipv4(offered) or not ipv4(granted) or not ipv4(server) then return Result.Error("Invalid IPv4 address.") end if
    let discover_error = text_value(member(data, "discover_refusal")).unwrap_or("?")
    let offer_error = text_value(member(data, "offer_refusal")).unwrap_or("?")
    let claim_error = text_value(member(data, "claim_refusal")).unwrap_or("?")
    if not valid_reason(discover_error) or not valid_reason(offer_error) or not valid_reason(claim_error) then
        return Result.Error("Invalid address refusal.")
    end if
    let has_offer = offered != "0.0.0.0"
    if discovered.unwrap() != (discover_error == "") or has_offer != (discovered.unwrap() and offer_error == "") or
       (offer_error != "" and not discovered.unwrap()) or (claimed.unwrap() and not has_offer) or
       (claim_error != "" and not has_offer) or held.unwrap() != (has_offer and claim_error == "") then
        return Result.Error("Inconsistent address exchange.")
    end if
    let mut address: Option<text> = Option.None
    let mut lease: Option<i64> = Option.None
    if held.unwrap() then
        if not claimed.unwrap() or granted != offered or server == "0.0.0.0" or
           (not named.unwrap() and seconds != 0) then return Result.Error("Inconsistent address grant.") end if
        address = Option.Some(granted)
        if named.unwrap() then lease = Option.Some(seconds) end if
    else
        if granted != "0.0.0.0" or server != "0.0.0.0" or named.unwrap() or seconds != 0 then
            return Result.Error("Unexpected grant without a held address.")
        end if
    end if
    return Result.Ok(network_address {
        discovered: discovered.unwrap(), claimed: claimed.unwrap(), held_after: held.unwrap(),
        address: address, lease_seconds: lease, refusal: discover_error + offer_error + claim_error
    })
end fn

fn rule_number(value: Value, maximum: i64) -> Result<Option<i64>, text>
    let mut answer: Option<i64> = Option.None
    if kind(value).unwrap_or("") != "null" then
        let number = unsigned(value, maximum)
        if number < 0 then return Result.Error("Invalid firewall selector.") end if
        answer = Option.Some(number)
    end if
    return Result.Ok(answer)
end fn

fn read_rule(line: text, moment: text, index: i64) -> Result<firewall_rule, text>
    let record = report(line, "bootstrap_shell.firewall.rule",
                        ["when", "at", "allows", "protocol", "to_port", "from", "from_prefix"])
    if record.is_error() then return Result.Error(record.unwrap_error()) end if
    let data = record.unwrap()
    if not is_label(data, "when", moment) or unsigned(member(data, "at"), 7) != index then
        return Result.Error("Wrong firewall observation or rule order.")
    end if
    let allows = bool_value(member(data, "allows"))
    let protocol = rule_number(member(data, "protocol"), 255)
    let port = rule_number(member(data, "to_port"), 65535)
    let prefix = rule_number(member(data, "from_prefix"), 32)
    if allows.is_error() or protocol.is_error() or port.is_error() or prefix.is_error() then
        return Result.Error("Invalid firewall rule.")
    end if
    let origin = member(data, "from")
    let mut source: Option<text> = Option.None
    if kind(origin).unwrap_or("") != "null" then
        let address = text_value(origin).unwrap_or("")
        if not ipv4(address) then return Result.Error("Invalid firewall source.") end if
        source = Option.Some(address)
    end if
    if source.is_some() != prefix.unwrap().is_some() then return Result.Error("Incomplete source prefix.") end if
    return Result.Ok(firewall_rule {
        at: index, allows: allows.unwrap(), protocol: protocol.unwrap(), to_port: port.unwrap(),
        source: source, source_prefix: prefix.unwrap()
    })
end fn

# Shell sequences are unsigned 64-bit integers. Keep the exact decimal token
# so a consumer never loses high bits through a signed or floating conversion.
fn shell_sequence(value: Value) -> text
    if kind(value).unwrap_or("") != "integer" then return "" end if
    let token = numeric_text(value).unwrap_or("")
    let limit = "18446744073709551615"
    if token == "0" or starts_with(token, "-") or token.len() > limit.len() then return "" end if
    if token.len() == limit.len() then
        let mut i: i64 = 0
        while i < limit.len()
            if byte_at(token, i) > byte_at(limit, i) then return "" end if
            if byte_at(token, i) < byte_at(limit, i) then return token end if
            i = i + 1
        end while
    end if
    return token
end fn

# Pass exactly one contiguous observation from one trusted source. The kernel
# emits its boot header first, but a shell show response ends with its summary.
pub fn firewall_policy_read(moment: text, lines: array<text>) -> Result<firewall_policy, text>
    if lines.len() < 1 or lines.len() > 9 then return Result.Error("Expected one bounded firewall report.") end if
    let count = lines.len() - 1
    let mut start: i64 = 0
    let mut sequence: Option<text> = Option.None
    let mut refuses = false
    if moment == "opening" then
        let header = report(lines[0], "kernel.network_device.policy",
                            ["readable", "rules_asked_for", "rules_held", "default_refuses"])
        if header.is_error() then return Result.Error(header.unwrap_error()) end if
        let data = header.unwrap()
        let fallback = bool_value(member(data, "default_refuses"))
        if not bool_value(member(data, "readable")).unwrap_or(false) or fallback.is_error() or
           unsigned(member(data, "rules_asked_for"), 8) != count or unsigned(member(data, "rules_held"), 8) != count then
            return Result.Error("Unreadable or incomplete opening policy.")
        end if
        start = 1
        refuses = fallback.unwrap()
    else if moment == "asked" then
        let trailer = report(lines[count], "bootstrap_shell.firewall",
                             ["sequence", "did", "rules", "room", "default_refuses"])
        if trailer.is_error() then return Result.Error(trailer.unwrap_error()) end if
        let data = trailer.unwrap()
        let fallback = bool_value(member(data, "default_refuses"))
        let token = shell_sequence(member(data, "sequence"))
        if not is_label(data, "did", "show") or token == "" or fallback.is_error() or
           unsigned(member(data, "rules"), 8) != count or unsigned(member(data, "room"), 8) != 8 then
            return Result.Error("Incomplete firewall show response.")
        end if
        sequence = Option.Some(token)
        refuses = fallback.unwrap()
    else
        return Result.Error("Expected opening or asked.")
    end if
    let mut rules: array<firewall_rule> = []
    let mut i: i64 = 0
    while i < count
        let rule = read_rule(lines[start + i], moment, i)
        if rule.is_error() then return Result.Error(rule.unwrap_error()) end if
        rules.push(rule.unwrap())
        i = i + 1
    end while
    return Result.Ok(firewall_policy {
        moment: moment, sequence: sequence, default_refuses: refuses, rules: rules
    })
end fn

# A trusted host selects a single observation and binds its generation to
# the subject. Local disclosure does not authorize a new network operation.
const network_observation_module: text = "org.anomalous.network.observation"

fn known_reading(reading: text) -> bool
    return reading == "device" or reading == "address" or reading == "firewall"
end fn

fn network_denied(reason: text) -> Verdict
    return Verdict { allowed: false, because: reason, grantable: false, remedy: "" }
end fn

pub fn network_read_issue(source: text, subject: admission_subject, reading: text,
                          approved: bool, now: i64, expires: i64) -> admission_result
    if not approved or not known_reading(reading) then
        let closed = admission {
            source: "", subject: subject, module_id: "", verb_id: "", arguments: "",
            consequence: consequence_arrangement, issued: 0, expires: 0, live: false
        }
        return admission_result {
            verdict: network_denied("The host did not approve a supported network reading."), grant: closed
        }
    end if
    let rule = admission_rule {
        package_id: "org.anomalous.network", package_version: "v1-rc.1",
        module_id: network_observation_module, verb_id: reading,
        capabilities: ["network." + reading + ".read"], gives: "string",
        consequence: consequence_arrangement
    }
    return issue_admission(source, subject, rule, new_object().unwrap(), now, expires)
end fn

# Recheck the selected observation under the host's session and target lock.
# A refused attempt also closes the grant, including an unknown reading.
pub fn network_read_consume(grant: admission, source: text, subject: admission_subject,
                            reading: text, now: i64, attended: bool) -> Verdict
    if not known_reading(reading) or grant.consequence != consequence_arrangement then
        revoke_admission(grant)
        return network_denied("Expected a local network reading.")
    end if
    return consume_admission(grant, source, subject, network_observation_module, reading,
                             new_object().unwrap(), now, attended)
end fn
