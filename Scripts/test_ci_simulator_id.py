#!/usr/bin/env python3
"""Self check for ci-simulator-id.py: python3 Scripts/test_ci_simulator_id.py"""
import importlib.util
import pathlib
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "ci-simulator-id.py"
spec = importlib.util.spec_from_file_location("ci_simulator_id", SCRIPT)
simulator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(simulator)

RUNTIME = "com.apple.CoreSimulator.SimRuntime."


def device(name, udid):
    return {"name": name, "udid": udid}


class SimulatorIdTests(unittest.TestCase):
    def test_the_newest_runtime_wins(self):
        devices = {RUNTIME + "iOS-27-3": [device("iPhone 17", "old")], RUNTIME + "iOS-27-10": [device("iPhone 17", "new")]}
        self.assertEqual(simulator.simulator_id(devices, "iPhone 17"), "new")

    def test_a_longer_name_is_another_device(self):
        devices = {RUNTIME + "iOS-27-3": [device("iPhone 17e", "e"), device("iPhone 17", "plain")]}
        self.assertEqual(simulator.simulator_id(devices, "iPhone 17"), "plain")

    def test_an_older_runtime_is_used_when_the_newest_lacks_the_device(self):
        devices = {RUNTIME + "iOS-27-3": [], RUNTIME + "iOS-26-4": [device("iPhone 17", "older")]}
        self.assertEqual(simulator.simulator_id(devices, "iPhone 17"), "older")

    def test_other_platforms_and_missing_devices_give_nothing(self):
        self.assertIsNone(simulator.simulator_id({RUNTIME + "tvOS-27-3": [device("iPhone 17", "tv")]}, "iPhone 17"))


if __name__ == "__main__":
    unittest.main()
