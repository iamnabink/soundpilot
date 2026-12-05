// SoundPilotTests/TapDriftCompensationTests.swift
//
// Tests ProcessTapController.tapNeedsDriftCompensation() — whether the HAL must drift-compensate
// the process tap against the wrapping aggregate's clock device.
//
// Background (the bug these tests guard against): an app explicitly routed to a Bluetooth device
// uses a stereo-mixdown tap, which runs on the system default output's clock (e.g. the built-in
// speakers). Drift compensation used to be forced OFF for any Bluetooth output, so the two clocks
// drifted apart uncorrected — audio was clean at first, then distorted after minutes of playback.

import Testing
@testable import SoundPilot

@Suite("ProcessTapController — Tap Drift Compensation")
struct TapDriftCompensationTests {

    private func decide(
        virtual: Bool = false,
        tapClock: String?,
        outputs: [String],
        clock: String? = nil,
        domains: [String: UInt32] = [:],
        bluetooth: Set<String> = []
    ) -> Bool {
        ProcessTapController.tapNeedsDriftCompensation(
            tapSourceIsVirtual: virtual,
            tapClockDeviceUID: tapClock,
            outputUIDs: outputs,
            clockDeviceUID: clock ?? outputs[0],
            clockDomain: { domains[$0] ?? 0 },
            isBluetooth: { bluetooth.contains($0) }
        )
    }

    @Test("Explicit route to BT while default is built-in: different clocks → ON (the bug)")
    func btOutputFedFromBuiltInClock() {
        #expect(decide(tapClock: "builtin", outputs: ["airpods"], bluetooth: ["airpods"]) == true)
    }

    @Test("Explicit route to wired while default is BT: different clocks → ON")
    func wiredOutputFedFromBTClock() {
        #expect(decide(tapClock: "airpods", outputs: ["usb-dac"], bluetooth: ["airpods"]) == true)
    }

    @Test("Tap and output on the same BT device → OFF (no phantom-offset crackle)")
    func sameBTDevice() {
        #expect(decide(tapClock: "airpods", outputs: ["airpods"], bluetooth: ["airpods"]) == false)
    }

    @Test("Tap and output on the same wired device → ON, unchanged behaviour")
    func sameWiredDevice() {
        #expect(decide(tapClock: "usb-dac", outputs: ["usb-dac"]) == true)
    }

    @Test("Virtual tap source → always OFF")
    func virtualSource() {
        #expect(decide(virtual: true, tapClock: "blackhole", outputs: ["airpods"], bluetooth: ["airpods"]) == false)
        #expect(decide(virtual: true, tapClock: "blackhole", outputs: ["usb-dac"]) == false)
    }

    @Test("Different devices sharing a non-zero clock domain count as the same clock")
    func sharedClockDomain() {
        let domains: [String: UInt32] = ["agg-sub-a": 7, "speaker": 7]
        #expect(decide(tapClock: "agg-sub-a", outputs: ["speaker"], domains: domains, bluetooth: ["speaker"]) == false)
    }

    @Test("Clock domain 0 (unknown) never counts as shared")
    func unknownClockDomainNotShared() {
        #expect(decide(tapClock: "builtin", outputs: ["airpods"], domains: [:], bluetooth: ["airpods"]) == true)
    }

    @Test("Tap source is the user aggregate that was flattened to its clock sub-device → same clock")
    func flattenedUserAggregate() {
        #expect(decide(tapClock: "user-agg", outputs: ["user-agg"], clock: "bt-sub", bluetooth: ["bt-sub"]) == false)
    }

    @Test("Unknown tap clock falls back to the old rule: BT → OFF, wired → ON")
    func unknownTapClock() {
        #expect(decide(tapClock: nil, outputs: ["airpods"], bluetooth: ["airpods"]) == false)
        #expect(decide(tapClock: nil, outputs: ["usb-dac"]) == true)
    }
}
