#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc -whole-module-optimization -D SIMULATION_TESTS -o build/SimulationTests Sources/*.swift Tests/*.swift
build/SimulationTests --self-test
