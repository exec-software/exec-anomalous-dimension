# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.hardware

import nil.std.core
import nil.std.nildata
import nil.std.text
import anomalous.admission
import anomalous.warrant

# These records describe one observation. No raw record, device identity,
# physical address, capability mask or writable handle leaves the decoder.
pub struct boot_display
    width: i64
    height: i64
    bits_per_pixel: i64
end struct

pub struct radeon_aperture
    assigned_bytes: i64
    vram_bytes: i64
    visible_bytes: i64
    programming_observed: bool
    fully_visible: bool
end struct

pub struct ahci_ports
    implemented: i64
    linked: i64
    empty: i64
    unresolved: i64
end struct

pub struct pcie_resources
    resizable_bars: i64
    measured_bars: i64
    msix: text
    vectors: Option<i64>
    enabled: Option<bool>
    masked: Option<bool>
end struct

pub struct hardware_observation
    reading: text
    state: text
    detail: text
    display: Option<boot_display>
    aperture: Option<radeon_aperture>
    ports: Option<ahci_ports>
    pcie: Option<pcie_resources>
    verified_bytes: Option<i64>
    tsc_hz: Option<i64>
end struct

const observation_module: text = "org.anomalous.hardware.observation"

fn supported(reading: text) -> bool
    return reading == "display" or reading == "aperture" or reading == "ports" or
           reading == "dma" or reading == "pcie" or reading == "clock"
end fn

# Host only. The target generation names one immutable observation.
pub fn hardware_read_issue(source: text, subject: admission_subject, reading: text,
                           approved: bool, now: i64, expires: i64) -> admission_result
    if not approved or not supported(reading) then
        let closed = admission {
            source: "", subject: subject, module_id: "", verb_id: "", arguments: "",
            consequence: consequence_arrangement, issued: 0, expires: 0, live: false
        }
        let denied = Verdict {
            allowed: false, because: "Hardware reading was not approved.", grantable: false, remedy: ""
        }
        return admission_result { verdict: denied, grant: closed }
    end if
    let rule = admission_rule {
        package_id: "org.anomalous.hardware", package_version: "v1-rc.1",
        module_id: observation_module, verb_id: reading,
        capabilities: ["hardware." + reading + ".read"], gives: "hardware_observation",
        consequence: consequence_arrangement
    }
    return issue_admission(source, subject, rule, new_object().unwrap(), now, expires)
end fn

fn observation(reading: text, state: text, detail: text) -> hardware_observation
    return hardware_observation {
        reading: reading, state: state, detail: detail,
        display: Option.None, aperture: Option.None, ports: Option.None,
        pcie: Option.None, verified_bytes: Option.None, tsc_hz: Option.None
    }
end fn

# Producers emit flat printable ASCII, without escapes or nested data.
# Bound the entire input before parsing. NILData rejects duplicate keys.
fn bounded(line: text) -> bool
    if line.len() < 2 or line.len() > 1024 or byte_at(line, 0) != 123 or
       byte_at(line, line.len() - 1) != 125 then return false end if
    let mut i: i64 = 1
    while i < line.len() - 1
        let ch = byte_at(line, i)
        if ch < 32 or ch > 126 or ch == 92 or ch == 123 or ch == 125 or ch == 91 or ch == 93 then
            return false
        end if
        i = i + 1
    end while
    return true
end fn

# Read a member only after checking its presence, including nullable values.
fn entry(data: Value, key: text) -> Value
    return object_get(data, key).unwrap().unwrap()
end fn

fn label(data: Value, key: text) -> text
    return text_value(entry(data, key)).unwrap_or("")
end fn

fn number_in(data: Value, key: text, minimum: i64, maximum: i64) -> i64
    let item = entry(data, key)
    if kind(item).unwrap_or("") != "integer" then return -2 end if
    let n = as_i64(item).unwrap_or(-2)
    if n < minimum or n > maximum or numeric_text(item).unwrap_or("") != Convert.i64_to_text(n) then
        return -2
    end if
    return n
end fn

fn shape(data: Value, level: text, keys: array<text>) -> bool
    let mut count = keys.len() + 2
    if level != "" then
        if not object_has(data, "level").unwrap_or(false) or label(data, "level") != level then return false end if
        count = count + 1
    end if
    if size(data).unwrap_or(-1) != count then return false end if
    for key in keys
        if not object_has(data, key).unwrap_or(false) then return false end if
    end for
    return true
end fn

fn confirmed(data: Value, keys: array<text>) -> bool
    for key in keys
        if not bool_value(entry(data, key)).unwrap_or(false) then return false end if
    end for
    return true
end fn

fn display_report(data: Value, event: text) -> Result<hardware_observation, text>
    if event == "boot.display.fallback" and shape(data, "warn", ["mode"]) and label(data, "mode") == "vga_text" then
        return Result.Ok(observation("display", "unavailable", "vga_text"))
    end if
    if event != "boot.display.ready" or not shape(data, "info", ["width", "height", "pitch", "bpp"]) then
        return Result.Error("Expected one boot display record.")
    end if
    let width = number_in(data, "width", 1, 65535)
    let height = number_in(data, "height", 1, 65535)
    let bpp = number_in(data, "bpp", 24, 32)
    let pitch = number_in(data, "pitch", 1, 4294967295)
    if width < 1 or height < 1 or bpp < 24 or pitch < width * ((bpp + 7) / 8) or
       pitch * height >= 4294967296 then return Result.Error("Invalid boot display geometry.") end if
    let mut report = observation("display", "observed", "boot_framebuffer")
    report.display = Option.Some(boot_display { width: width, height: height, bits_per_pixel: bpp })
    return Result.Ok(report)
end fn

fn aperture_report(data: Value, event: text) -> Result<hardware_observation, text>
    if event != "vesper.radeon.aperture" or not shape(data, "", [
        "bar", "supported_sizes", "assigned_bytes", "programmed_encoding", "vram_bytes",
        "visible_bytes", "measured", "qualified"
    ]) then return Result.Error("Expected one Radeon aperture report.") end if
    let assigned = number_in(data, "assigned_bytes", 1048576, 140737488355328)
    let total = number_in(data, "vram_bytes", 1, 9223372036854775807)
    let visible = number_in(data, "visible_bytes", 1, 9223372036854775807)
    let programmed = number_in(data, "programmed_encoding", -1, 27)
    let mask = number_in(data, "supported_sizes", 1, 268435455)
    if number_in(data, "bar", 0, 0) != 0 or not bool_value(entry(data, "measured")).unwrap_or(false) or
       bool_value(entry(data, "qualified")).unwrap_or(true) or visible <= 0 or visible > total or
       visible > assigned or mask <= 0 or programmed < -1 then
        return Result.Error("Invalid Radeon measurement.")
    end if
    # The normalized mask uses bit n for 2^(n + 20) bytes. A Linux
    # resource length alone cannot supply an independent control reading.
    let mut size_bytes: i64 = 1048576
    let mut encoding: i64 = 0
    let mut bits = mask
    while size_bytes < assigned
        size_bytes = size_bytes * 2
        bits = bits / 2
        encoding = encoding + 1
    end while
    if assigned != size_bytes or bits % 2 != 1 or (programmed != -1 and programmed != encoding) then
        return Result.Error("The Radeon size, mask and programming disagree.")
    end if
    let mut report = observation("aperture", "observed", "radeon_bar0")
    report.aperture = Option.Some(radeon_aperture {
        assigned_bytes: assigned, vram_bytes: total, visible_bytes: visible,
        programming_observed: programmed != -1, fully_visible: visible == total
    })
    return Result.Ok(report)
end fn

fn ports_report(data: Value, event: text) -> Result<hardware_observation, text>
    if event == "platform.ahci.refused" and shape(data, "warn", ["address", "reason"]) then
        let selector = number_in(data, "address", 2147483648, 2164260863)
        if selector > 0 and selector % 256 == 0 then
            for reason in ["controller_profile", "invalid_abar", "decode_disabled", "mapping_failed",
                           "register_bounds", "unavailable", "inactive", "firmware_owned", "invalid_ports",
                           "unstable", "unmap_failed"]
                if label(data, "reason") == reason then return Result.Ok(observation("ports", "unavailable", reason)) end if
            end for
        end if
        return Result.Error("Unknown AHCI refusal.")
    end if
    if event != "platform.ahci.ports" or not shape(data, "info", [
        "address", "version", "implemented", "linked", "empty", "unmapped"
    ]) then return Result.Error("Expected one AHCI discovery report.") end if
    let mut present = number_in(data, "implemented", 1, 4294967295)
    let mut links = number_in(data, "linked", 0, 4294967295)
    let mut idle = number_in(data, "empty", 0, 4294967295)
    if number_in(data, "address", 2147547648, 2147547648) < 0 or number_in(data, "version", 65536, 131071) < 0 or
       not confirmed(data, ["unmapped"]) or present <= 0 or links < 0 or idle < 0 then
        return Result.Error("Invalid AHCI discovery report.")
    end if
    let mut count: i64 = 0
    let mut connected: i64 = 0
    let mut vacant: i64 = 0
    while present != 0 or links != 0 or idle != 0
        if links % 2 + idle % 2 > present % 2 then return Result.Error("Inconsistent AHCI port masks.") end if
        count = count + present % 2
        connected = connected + links % 2
        vacant = vacant + idle % 2
        present = present / 2
        links = links / 2
        idle = idle / 2
    end while
    let mut report = observation("ports", "observed", "ahci_links")
    report.ports = Option.Some(ahci_ports {
        implemented: count, linked: connected, empty: vacant, unresolved: count - connected - vacant
    })
    return Result.Ok(report)
end fn

fn dma_refusal(reason: text) -> Result<hardware_observation, text>
    for known in ["outcome_unknown", "outcome_unknown_unmap_failed", "identify_outcome_unknown",
                  "identify_outcome_unknown_unmap_failed", "quarantined", "quarantined_unmap_failed",
                  "quarantine_failed", "stop_unconfirmed", "ownership_lost"]
        if reason == known then return Result.Ok(observation("dma", "outcome_unknown", known)) end if
    end for
    for known in ["not_authorized", "missing", "controller_profile", "mapping_failed", "window_failed",
                  "allocator_busy", "allocation_failed", "occupied", "busy", "firmware_layout", "grant_refused",
                  "controller_changed", "publish_failed", "start_failed", "start_timeout", "not_running",
                  "binding_failed", "restore_failed", "fill_failed", "scrub_failed",
                  "unbind_failed", "accounting_failed", "unmap_failed", "unbind_and_unmap_failed",
                  "scrub_and_unmap_failed", "disk_profile", "disk_identity", "sector_mismatch", "completion_fis", "prepare_failed",
                  "transfer_length_or_layout", "cpu_access", "engine_timeout", "engine_changed"]
        if reason == known then return Result.Ok(observation("dma", "unavailable", known)) end if
    end for
    return Result.Error("Unknown DMA refusal.")
end fn

fn dma_report(data: Value, event: text) -> Result<hardware_observation, text>
    if event == "platform.dma.refused" and shape(data, "warn", ["reason"]) then
        return dma_refusal(label(data, "reason"))
    end if
    if event == "platform.dma.recovered" and shape(data, "info", [
        "address", "port", "frames", "running", "release_blocked", "quarantined",
        "stopped", "restored", "scrubbed", "accounting_restored", "unmapped"
    ]) then
        if not confirmed(data, ["running", "release_blocked", "quarantined"]) then
            return Result.Error("Incomplete ownership check.")
        end if
    else if event == "platform.dma.read" and shape(data, "info", [
        "address", "port", "frames", "identified", "sectors", "lba", "bytes", "verified",
        "stopped", "restored", "scrubbed", "accounting_restored", "unmapped"
    ]) then
        if not confirmed(data, ["identified", "verified"]) or number_in(data, "sectors", 4096, 4096) < 0 or
           number_in(data, "lba", 7, 7) < 0 or number_in(data, "bytes", 512, 512) < 0 then
            return Result.Error("Incomplete disposable disk check.")
        end if
    else
        return Result.Error("Expected one isolated DMA check.")
    end if
    if number_in(data, "address", 2147493888, 2147493888) < 0 or number_in(data, "port", 0, 0) < 0 or
       number_in(data, "frames", 1, 1) < 0 or
       not confirmed(data, ["stopped", "restored", "scrubbed", "accounting_restored", "unmapped"]) then
        return Result.Error("Incomplete controller retirement.")
    end if
    if event == "platform.dma.recovered" then return Result.Ok(observation("dma", "qualified", "q35_receive_recovery")) end if
    let mut report = observation("dma", "qualified", "q35_disposable_read")
    report.verified_bytes = Option.Some(512)
    return Result.Ok(report)
end fn

# A calibration record observes frequency only. The PIT still delivers ticks.
fn clock_report(data: Value, event: text) -> Result<hardware_observation, text>
    if event == "platform.tsc.refused" and shape(data, "warn", ["reason", "delivery"]) and
       label(data, "delivery") == "pit" then
        for reason in ["restore_failed", "restore_and_unmap_failed", "unmap_failed"]
            if label(data, "reason") == reason then return Result.Ok(observation("clock", "outcome_unknown", reason)) end if
        end for
        for reason in ["not_authorized", "anchor", "root", "ambiguous_firmware", "hpet_absent", "hpet_profile",
                       "mapping_failed", "tsc_unavailable", "tsc_unstable", "hpet_stopped", "hpet_changed",
                       "hpet_busy", "enable_failed"]
            if label(data, "reason") == reason then return Result.Ok(observation("clock", "unavailable", reason)) end if
        end for
        return Result.Error("Unknown calibration refusal.")
    end if
    if event != "platform.tsc.calibrated" or not shape(data, "info", [
        "reference_hz", "frequency_hz", "samples", "restored", "unmapped", "delivery"
    ]) then return Result.Error("Expected one calibration record.") end if
    let frequency = number_in(data, "frequency_hz", 100000000, 5000000000)
    if frequency < 0 or number_in(data, "reference_hz", 100000000, 100000000) < 0 or
       number_in(data, "samples", 3, 3) < 0 or not confirmed(data, ["restored", "unmapped"]) or
       label(data, "delivery") != "pit" then return Result.Error("Invalid calibration.") end if
    let mut report = observation("clock", "observed", "tsc_calibration_pit_delivery")
    report.tsc_hz = Option.Some(frequency)
    return Result.Ok(report)
end fn

fn parse_record(line: text) -> Result<Value, text>
    if not bounded(line) then return Result.Error("Expected one bounded hardware record.") end if
    let parsed = from_json(line)
    if parsed.is_error() then return Result.Error("Invalid hardware JSON.") end if
    let data = parsed.unwrap()
    if kind(data).unwrap_or("") != "object" or not object_has(data, "schema").unwrap_or(false) or
       not object_has(data, "event").unwrap_or(false) or number_in(data, "schema", 1, 1) != 1 then
        return Result.Error("Missing hardware header or unsupported schema.")
    end if
    return Result.Ok(data)
end fn

fn pcie_detail(line: text, selector: i64) -> Result<Value, text>
    let parsed = parse_record(line)
    if parsed.is_error() then return Result.Error(parsed.unwrap_error()) end if
    let data = parsed.unwrap()
    if not object_has(data, "address").unwrap_or(false) or number_in(data, "address", selector, selector) < 0 then
        return Result.Error("PCIe reports name different functions.")
    end if
    return Result.Ok(data)
end fn

# One configuration record, its BARs in ascending index order, and its
# MSI-X detail if present. Keep the address private even on a refusal.
fn pcie_report(data: Value, event: text, records: array<text>) -> Result<hardware_observation, text>
    if not object_has(data, "address").unwrap_or(false) then return Result.Error("Missing PCIe selector.") end if
    let selector = number_in(data, "address", 2147483648, 2147548928)
    if selector < 0 or selector % 256 != 0 then return Result.Error("Invalid bus-zero selector.") end if
    if event == "platform.pcie.refused" and records.len() == 1 and shape(data, "warn", ["address", "reason"]) then
        for reason in ["ecam_profile", "mcfg", "mapping_failed", "unmap_failed", "unstable", "unavailable",
                       "bounds", "bar", "bar_changed", "bar_extent", "capability_changed", "identity",
                       "duplicate_express", "duplicate_msix", "extended_chain", "extended_header",
                       "msix_extent", "msix_overlap", "rebar_assignment", "rebar_count", "rebar_encoding",
                       "rebar_header", "rebar_overlap", "short_rebar"]
            if label(data, "reason") == reason then return Result.Ok(observation("pcie", "unavailable", reason)) end if
        end for
        return Result.Error("Unknown PCIe refusal.")
    end if
    if event != "platform.pcie.configuration" or not shape(data, "info", [
        "address", "headers", "resizable", "msix", "unmapped"
    ]) then return Result.Error("Expected a PCIe configuration header.") end if
    let headers = number_in(data, "headers", 0, 64)
    let count = number_in(data, "resizable", 0, 6)
    let msix = bool_value(entry(data, "msix"))
    if headers < 0 or count < 0 or (count > 0 and headers == 0) or msix.is_error() or
       not confirmed(data, ["unmapped"]) then return Result.Error("Invalid PCIe configuration.") end if
    let expected = if msix.unwrap() then count + 2 else count + 1 end if
    if records.len() != expected then return Result.Error("Incomplete or extra PCIe records.") end if
    let mut at: i64 = 1
    let mut next: i64 = 0
    let mut measured: i64 = 0
    let mut upper: array<i64> = []
    while at <= count
        let parsed = pcie_detail(records[at], selector)
        if parsed.is_error() then return Result.Error(parsed.unwrap_error()) end if
        let bar = parsed.unwrap()
        if label(bar, "event") != "platform.pcie.rebar" or not shape(bar, "info", [
            "address", "index", "supported_sizes", "programmed_encoding", "wide", "prefetchable", "measured_bytes"
        ]) then return Result.Error("Expected PCIe BAR detail.") end if
        let index = number_in(bar, "index", next, 5)
        let mask = number_in(bar, "supported_sizes", 1, 268435455)
        let encoding = number_in(bar, "programmed_encoding", 0, 27)
        let bytes = number_in(bar, "measured_bytes", 0, 140737488355328)
        let wide = bool_value(entry(bar, "wide"))
        if index < 0 or mask <= 0 or encoding < 0 or bytes < 0 or wide.is_error() or
           bool_value(entry(bar, "prefetchable")).is_error() then return Result.Error("Invalid PCIe BAR.") end if
        let mib: i64 = 1048576
        if (mask & (1 << encoding)) == 0 or (bytes != 0 and bytes != (mib << encoding)) or
           (wide.unwrap() and index == 5) or (not wide.unwrap() and encoding >= 12) then
            return Result.Error("Inconsistent PCIe BAR.")
        end if
        next = index + 1
        if wide.unwrap() then
            upper.push(next)
            next = next + 1
        end if
        if bytes != 0 then measured = measured + 1 end if
        at = at + 1
    end while
    if measured != 0 and measured != count then return Result.Error("Mixed PCIe sizing evidence.") end if
    let mut resources = pcie_resources {
        resizable_bars: count, measured_bars: measured, msix: "absent", vectors: Option.None,
        enabled: Option.None, masked: Option.None
    }
    if msix.unwrap() then
        let parsed = pcie_detail(records[at], selector)
        if parsed.is_error() then return Result.Error(parsed.unwrap_error()) end if
        let detail = parsed.unwrap()
        if label(detail, "event") == "platform.pcie.msix_refused" and shape(detail, "warn", ["address", "reason"]) and
           label(detail, "reason") == "display_unmeasured" and measured == 0 then
            resources.msix = "unmeasured"
        else if label(detail, "event") == "platform.pcie.msix" and measured == count and shape(detail, "info", [
            "address", "vectors", "enabled", "masked", "table_bar", "pending_bar", "programmed"
        ]) then
            let vectors = number_in(detail, "vectors", 1, 2048)
            let table = number_in(detail, "table_bar", 0, 5)
            let pending = number_in(detail, "pending_bar", 0, 5)
            let enabled = bool_value(entry(detail, "enabled"))
            let masked = bool_value(entry(detail, "masked"))
            if vectors < 1 or table < 0 or pending < 0 or enabled.is_error() or masked.is_error() or
               bool_value(entry(detail, "programmed")).unwrap_or(true) then return Result.Error("Invalid MSI-X state.") end if
            for high in upper
                if table == high or pending == high then return Result.Error("MSI-X refers to a BAR high half.") end if
            end for
            resources.msix = "observed"
            resources.vectors = Option.Some(vectors)
            resources.enabled = Option.Some(enabled.unwrap())
            resources.masked = Option.Some(masked.unwrap())
        else
            return Result.Error("Missing or inconsistent MSI-X detail.")
        end if
    end if
    let mut report = observation("pcie", "observed", "pcie_resources")
    report.pcie = Option.Some(resources)
    return Result.Ok(report)
end fn

# Keep the immutable sample, current generation and live permission under
# the same host lock. Every attempt spends the grant before decoding.
pub fn hardware_read_consume(grant: admission, source: text, subject: admission_subject,
                             reading: text, records: array<text>, approved: bool, now: i64,
                             attended: bool) -> Result<hardware_observation, text>
    if not approved or not supported(reading) or grant.consequence != consequence_arrangement then
        revoke_admission(grant)
        return Result.Error("Hardware reading is not permitted.")
    end if
    let verdict = consume_admission(grant, source, subject, observation_module, reading,
                                    new_object().unwrap(), now, attended)
    if not verdict.allowed then return Result.Error(verdict.because) end if
    if records.len() == 0 or records.len() > 8 or (reading != "pcie" and records.len() != 1) then
        return Result.Error("Wrong hardware report length.")
    end if
    let parsed = parse_record(records[0])
    if parsed.is_error() then return Result.Error(parsed.unwrap_error()) end if
    let data = parsed.unwrap()
    let event = label(data, "event")
    if reading == "clock" then return clock_report(data, event) end if
    if reading == "pcie" then return pcie_report(data, event, records) end if
    if reading == "display" then return display_report(data, event) end if
    if reading == "aperture" then return aperture_report(data, event) end if
    if reading == "ports" then return ports_report(data, event) end if
    return dma_report(data, event)
end fn
