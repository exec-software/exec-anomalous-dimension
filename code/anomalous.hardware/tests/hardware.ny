# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.hardware

import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.text
import anomalous.admission
import anomalous.hardware
import anomalous.warrant

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn caller() -> admission_subject
    return admission_subject {
        principal_id: "operator", session_id: "login-7", actor: actor_agent,
        context_id: "settings", instance_id: "atoma", target_id: "report", target_generation: 21
    }
end fn

fn issue(source: text, reading: text) -> admission
    let issued = hardware_read_issue(source, caller(), reading, true, 10, 20)
    require(issued.verdict.allowed, "Missing approval for " + reading)
    return issued.grant
end fn

fn read_one(source: text, reading: text, line: text) -> Result<hardware_observation, text>
    let grant = issue(source, reading)
    return hardware_read_consume(grant, source, caller(), reading, [line], true, 10, false)
end fn

fn refuse(source: text, reading: text, line: text)
    let result = read_one(source, reading, line)
    require(result.is_error(), "Accepted " + reading + " mutation: " + line)
end fn

fn change(line: text, before: text, after: text) -> text
    let altered = replace_first(line, before, after)
    require(line != altered, "Missed mutation " + before)
    return altered
end fn

fn function_report(source: text, records: array<text>) -> Result<hardware_observation, text>
    let grant = issue(source, "pcie")
    return hardware_read_consume(grant, source, caller(), "pcie", records, true, 11, true)
end fn

fn check_pcie(source: text, head: text, detail: text, display: text, unavailable: text, error: text)
    let report = function_report(source, [head, detail]).unwrap()
    let summary = report.pcie.unwrap()
    require(report.state == "observed" and summary.msix == "observed" and summary.vectors.unwrap() == 5 and
            not summary.enabled.unwrap() and not summary.masked.unwrap() and summary.resizable_bars == 0 and
            report.aperture.is_none(), "generic MSI-X")
    let inactive = function_report(source, [display, unavailable]).unwrap().pcie.unwrap()
    require(inactive.msix == "unmeasured" and inactive.vectors.is_none(), "unmeasured display")
    let refused = function_report(source, [error]).unwrap()
    require(refused.state == "unavailable" and refused.detail == "mapping_failed" and refused.pcie.is_none(), "ECAM refusal")
    let overlap = function_report(source, [change(error, "mapping_failed", "rebar_overlap")]).unwrap()
    require(overlap.state == "unavailable" and overlap.detail == "rebar_overlap" and overlap.pcie.is_none(), "BAR overlap")
    # Synthetic resource descriptions. A programmed size with no independent
    # length never becomes measured and cannot identify a Radeon.
    let config = change(head, "resizable\":0", "resizable\":1")
    let bar = "{\"schema\":1,\"event\":\"platform.pcie.rebar\",\"level\":\"info\",\"address\":2147487744,\"index\":0," +
              "\"supported_sizes\":130816,\"programmed_encoding\":16,\"wide\":true,\"prefetchable\":true,\"measured_bytes\":68719476736}"
    let bars = function_report(source, [config, bar, detail]).unwrap().pcie.unwrap()
    require(bars.resizable_bars == 1 and bars.measured_bars == 1, "measured resource")
    let declined = change(bar, "68719476736", "0")
    let no_interrupts = change(config, "msix\":true", "msix\":false")
    let unknown = function_report(source, [no_interrupts, declined]).unwrap()
    require(unknown.pcie.unwrap().measured_bars == 0 and unknown.pcie.unwrap().msix == "absent" and
            unknown.aperture.is_none(), "unmeasured generic resource")
    require(function_report(source, []).is_error(), "no header")
    require(function_report(source, [head]).is_error(), "missing MSI-X")
    require(function_report(source, [display]).is_error(), "missing MSI-X refusal")
    require(function_report(source, [head, detail, detail]).is_error(), "extra detail")
    require(function_report(source, [display, detail]).is_error(), "mixed function")
    require(function_report(source, [head, change(detail, "vectors\":5", "vectors\":2049")]).is_error(), "vector count")
    require(function_report(source, [head, change(detail, "programmed\":false", "programmed\":true")]).is_error(), "programmed vectors")
    require(function_report(source, [change(head, "headers\":2", "headers\":65"), detail]).is_error(), "excessive headers")
    require(function_report(source, [config, declined, detail]).is_error(), "MSI-X on unmeasured function")
    require(function_report(source, [config, bar, change(detail, "table_bar\":3", "table_bar\":1")]).is_error(), "high half")
    require(function_report(source, [change(config, "resizable\":1", "resizable\":2"), bar, bar, detail]).is_error(), "duplicate BAR")
    for bad in [change(bar, "130816", "256"), change(bar, "68719476736", "1"), change(bar, "wide\":true", "wide\":false"),
                change(bar, "index\":0", "index\":5"), change(bar, "2147487744", "2147488000")]
        require(function_report(source, [config, bad, detail]).is_error(), "bad PCIe BAR")
    end for
end fn

fn calibration(source: text, line: text, warning: text)
    let value = read_one(source, "clock", line).unwrap()
    let hz = value.tsc_hz.unwrap()
    require(value.state == "observed" and value.detail == "tsc_calibration_pit_delivery" and
        hz >= 100000000 and hz <= 5000000000, "TSC measurement")
    for reason in ["not_authorized", "hpet_absent", "mapping_failed", "tsc_unavailable"]
        let refused = read_one(source, "clock", replace(warning, "not_authorized", reason)).unwrap()
        require(refused.state == "unavailable" and refused.tsc_hz.is_none(), "calibration refusal")
    end for
    let uncertain = read_one(source, "clock", replace(warning, "not_authorized", "restore_failed")).unwrap()
    require(uncertain.state == "outcome_unknown" and uncertain.tsc_hz.is_none(), "unconfirmed HPET restoration")
    let measured = "\"frequency_hz\":" + Convert.i64_to_text(hz)
    for limit in [100000000, 5000000000]
        let endpoint = replace(line, measured, "\"frequency_hz\":" + Convert.i64_to_text(limit))
        require(read_one(source, "clock", endpoint).unwrap().tsc_hz.unwrap() == limit, "TSC frequency boundary")
    end for
    for bad in [change(line, measured, "\"frequency_hz\":99999999"), change(line, measured, "\"frequency_hz\":5000000001"),
                change(line, "\"reference_hz\":100000000", "\"reference_hz\":0"), change(line, "\"samples\":3", "\"samples\":2"),
                change(line, "pit", "apic"), change(line, "true", "false"), change(warning, "pit", "tsc")]
        refuse(source, "clock", bad)
    end for
end fn

fn geometry(source: text, line: text, fallback: text)
    let report = read_one(source, "display", line).unwrap()
    let frame = report.display.unwrap()
    require(report.state == "observed" and report.detail == "boot_framebuffer" and
        frame.width == 1024 and frame.height == 768 and frame.bits_per_pixel == 24, "display")
    require(report.aperture.is_none() and report.ports.is_none() and report.verified_bytes.is_none(), "cross-reading")
    let text_mode = read_one(source, "display", fallback).unwrap()
    require(text_mode.state == "unavailable" and text_mode.detail == "vga_text" and
        text_mode.display.is_none(), "fallback")
    let mut too_big = line
    while too_big.len() < 1024
        too_big = too_big + " "
    end while
    for bad in ["", "{}", line + "\n", line + line, too_big + "}", change(line, "24}", "24,\"address\":0}"),
                change(line, "1024", "0"), change(line, "768", "768.0"), change(line, "3072", "3071"),
                change(line, "3072", "4294967295"), change(line, "24}", "25}"), change(line, "24}", "\"24\"}"),
                change(line, "24}", "null}"), change(line, "24}", "[] }"), change(line, "24}", "24,\"bpp\":24}"),
                change(line, "\"schema\":1", "\"schema\":2"), change(line, "\"width\"", "\"other\""),
                change(line, "\"height\":768,", ""), change(line, "info", "warn"), change(fallback, "vga_text", "raw")]
        refuse(source, "display", bad)
    end for
end fn

fn radeon(source: text, line: text)
    let report = read_one(source, "aperture", line).unwrap()
    let bar = report.aperture.unwrap()
    require(report.state == "observed" and report.detail == "radeon_bar0" and
        bar.assigned_bytes == 68719476736 and bar.fully_visible and bar.visible_bytes == bar.vram_bytes and
        not bar.programming_observed and report.display.is_none(), "BAR0")
    let partial = change(change(line, "-1", "16"), "\"visible_bytes\":68719476736", "\"visible_bytes\":268435456")
    let small = read_one(source, "aperture", partial).unwrap().aperture.unwrap()
    require(small.programming_observed and not small.fully_visible and small.visible_bytes == 268435456, "partial")
    let mut encoded: i64 = 0
    let mut size_bytes: i64 = 1048576
    let mut supported: i64 = 1
    while encoded <= 27
        let sample = replace(line, "68719476736", Convert.i64_to_text(size_bytes))
        let one = change(change(sample, "130816", Convert.i64_to_text(supported)), "-1", Convert.i64_to_text(encoded))
        let view = read_one(source, "aperture", one).unwrap().aperture.unwrap()
        require(view.assigned_bytes == size_bytes and view.fully_visible and view.programming_observed, "size range")
        size_bytes = size_bytes * 2
        supported = supported * 2
        encoded = encoded + 1
    end while
    for bad in [change(line, "\"bar\":0", "\"bar\":2"), change(line, "-1", "15"), change(line, "-1", "-2"),
                change(line, "-1", "28"), change(line, "130816", "0"), change(line, "130816", "268435456"),
                change(line, "130816", "65280"), change(line, "68719476736", "68719476737"),
                change(line, "\"vram_bytes\":68719476736", "\"vram_bytes\":1"),
                change(line, "\"visible_bytes\":68719476736", "\"visible_bytes\":0"),
                change(line, "\"visible_bytes\":68719476736", "\"visible_bytes\":9223372036854775808"),
                change(line, "true", "false"), change(line, "false", "true"), change(line, "false", "null"),
                change(line, "vesper.radeon.aperture", "platform.pcie.rebar")]
        refuse(source, "aperture", bad)
    end for
end fn

fn links(source: text, line: text, warning: text)
    let report = read_one(source, "ports", line).unwrap()
    let ports = report.ports.unwrap()
    require(report.state == "observed" and ports.implemented == 6 and ports.linked == 2 and
            ports.empty == 4 and ports.unresolved == 0, "ports")
    let sparse = change(change(line, ":63,", ":2147483709,"), ":58,", ":56,")
    let high = read_one(source, "ports", sparse).unwrap().ports.unwrap()
    require(high.implemented == 6 and high.empty == 3 and high.unresolved == 1, "sparse PI")
    let refused = read_one(source, "ports", warning).unwrap()
    require(refused.state == "unavailable" and refused.detail == "controller_profile" and refused.ports.is_none(), "refusal")
    for bad in [change(line, ":58,", ":59,"), change(line, ":5,", ":64,"), change(line, ":63,", ":0,"),
                change(line, ":63,", ":4294967296,"), change(line, "2147547648", "2147493888"),
                change(line, "65536", "65535"), change(line, "true", "false"), change(warning, "controller_profile", "invented")]
        refuse(source, "ports", bad)
    end for
end fn

fn command(source: text, receive: text, warning: text, transfer: text, lost: text)
    let recovered = read_one(source, "dma", receive).unwrap()
    require(recovered.state == "qualified" and recovered.detail == "q35_receive_recovery" and
            recovered.verified_bytes.is_none(), "no inferred payload")
    let checked = read_one(source, "dma", transfer).unwrap()
    require(checked.state == "qualified" and checked.detail == "q35_disposable_read" and
            checked.verified_bytes.unwrap() == 512, "bounded read")
    let refused = read_one(source, "dma", warning).unwrap()
    require(refused.state == "unavailable" and refused.detail == "occupied", "occupied")
    for reason in ["disk_profile", "disk_identity", "sector_mismatch"]
        let failed = read_one(source, "dma", replace(lost, "outcome_unknown", reason)).unwrap()
        require(failed.state == "unavailable" and failed.detail == reason and failed.verified_bytes.is_none(), "failed read")
    end for
    for reason in ["outcome_unknown", "identify_outcome_unknown", "outcome_unknown_unmap_failed",
                   "identify_outcome_unknown_unmap_failed", "quarantined", "quarantined_unmap_failed"]
        let uncertain = read_one(source, "dma", replace(lost, "outcome_unknown", reason)).unwrap()
        require(uncertain.state == "outcome_unknown" and uncertain.verified_bytes.is_none(), "uncertain stop")
    end for
    for field in ["running", "release_blocked", "quarantined", "stopped", "restored", "scrubbed", "accounting_restored", "unmapped"]
        refuse(source, "dma", change(receive, field + "\":true", field + "\":false"))
    end for
    for bad in [change(transfer, "4096", "4097"), change(transfer, ":7,", ":8,"), change(transfer, "512", "1024"),
                change(transfer, "verified\":true", "verified\":false"), change(transfer, "identified\":true", "identified\":false"),
                change(transfer, "2147493888", "2147547648"), change(transfer, "frames\":1", "frames\":2"),
                change(transfer, "port\":0", "port\":1"), change(warning, "occupied", "unknown_report")]
        refuse(source, "dma", bad)
    end for
end fn

fn spend(source: text, who: admission_subject, reading: text, line: text, current: bool, now: i64)
    let grant = issue(source, "display")
    let failed = hardware_read_consume(grant, source, who, reading, [line], current, now, true)
    require(failed.is_error(), "unexpected disclosure")
    require(hardware_read_consume(grant, source, caller(), "display", [arg(1)], true, 12, true).is_error(), "denial left grant live")
end fn

fn permissions(source: text, line: text)
    for reading in ["display", "aperture", "pcie", "ports", "dma", "clock"]
        let denied = hardware_read_issue(source, caller(), reading, false, 10, 20)
        require(not denied.verdict.allowed and not denied.grant.live, "unapproved")
        let changed = change(source, "hardware." + reading + ".read", "hardware.other.read")
        require(not hardware_read_issue(changed, caller(), reading, true, 10, 20).verdict.allowed, "wrong right")
    end for
    for invalid in ["", "DISPLAY", "resize_bar", "dma.write"]
        require(not hardware_read_issue(source, caller(), invalid, true, 10, 20).verdict.allowed, "unknown verb")
        spend(source, caller(), invalid, line, true, 11)
    end for
    let duplicate = issue(source, "display")
    require(hardware_read_consume(duplicate, source, caller(), "display", [line, line], true, 10, false).is_error(), "duplicate report")
    let grant = issue(source, "display")
    let alias = grant
    require(hardware_read_consume(grant, source, caller(), "display", [line], true, 10, false).is_ok(), "one read")
    require(hardware_read_consume(alias, source, caller(), "display", [line], true, 11, true).is_error(), "alias replay")
    let revoked = issue(source, "display")
    require(revoke_admission(revoked), "revoke")
    require(hardware_read_consume(revoked, source, caller(), "display", [line], true, 10, true).is_error(), "revoked")
    let expired = issue(source, "display")
    require(hardware_read_consume(expired, source + "\n", caller(), "display", [line], true, 10, true).is_error(), "edition")
    spend(source, caller(), "display", line, false, 11)
    spend(source, caller(), "display", line, true, 9)
    spend(source, caller(), "display", line, true, 20)
    spend(source, caller(), "display", arg(7), true, 11)
    spend(source, caller(), "aperture", arg(7), true, 11)
    let mut other = caller()
    other.session_id = "second-login"
    spend(source, other, "display", line, true, 11)
    other = caller()
    other.target_generation = 22
    spend(source, other, "display", line, true, 11)
    other = caller()
    other.actor = actor_person
    spend(source, other, "display", line, true, 11)
end fn

fn main() -> i32
    if arg_count() != 17 then return 1 end if
    let source = read_text(arg(0)).unwrap()
    permissions(source, arg(1))
    check_pcie(source, arg(10), arg(11), arg(12), arg(13), arg(14))
    calibration(source, arg(15), arg(16))
    geometry(source, arg(1), arg(6))
    radeon(source, arg(7))
    links(source, arg(2), arg(3))
    command(source, arg(4), arg(5), arg(8), arg(9))
    println("Ny checked boot geometry, Radeon aperture, PCIe, clock, AHCI links, DMA outcomes and one-use disclosure")
    return 0
end fn
