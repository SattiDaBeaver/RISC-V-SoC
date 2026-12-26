#!/usr/bin/env bash
set -e

# System packages (Verilator + RISC-V assembler/binutils + Python venv)
sudo apt-get update
sudo apt-get install -y \
    verilator make g++ zlib1g-dev \
    python3 python3-venv python3-pip \
    gcc-riscv64-unknown-elf binutils-riscv64-unknown-elf

# Python venv + cocotb (pinned to 1.9.2 for Ubuntu's Verilator 5.020)
if [ ! -d ".venv" ]; then
    python3 -m venv .venv
fi
source .venv/bin/activate
pip install --upgrade pip
pip install "cocotb==1.9.2" pytest