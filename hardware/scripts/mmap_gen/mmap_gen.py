import tomllib
from pathlib import Path


def fmt_hex(val: int) -> str:
    return f"32'h{val:08X}"


def generate(toml_path: str, out_sv: str) -> None:
    cfg = tomllib.loads(Path(toml_path).read_text())
    mod  = cfg["meta"]["module_name"]
    aw   = cfg["meta"]["addr_width"]
    dw   = cfg["meta"]["data_width"]
    sw   = dw // 8

    imem_devs = cfg.get("imem", [])
    dmem_devs = cfg.get("dmem", [])

    validate_regions("imem", imem_devs, aw)
    validate_regions("dmem", dmem_devs, aw)

    # Ports
    ports = [
        f"    // Instruction Memory Port",
        f"    output logic        imem_ready,",
        f"    input  logic        imem_valid,",
        f"    input  logic [{aw-1}:0] imem_addr,",
        f"    output logic [{dw-1}:0] imem_rdata,",
        f"",
        f"    // Data Memory Port",
        f"    output logic        dmem_ready,",
        f"    input  logic        dmem_valid,",
        f"    input  logic [{aw-1}:0] dmem_addr,",
        f"    output logic [{dw-1}:0] dmem_rdata,",
        f"    input  logic [{dw-1}:0] dmem_wdata,",
        f"    input  logic [{sw-1}:0]  dmem_wstrobe,",
    ]

    for d in imem_devs:
        n, ab = d["name"], d["addr_bits"]
        ports.append(f"\n    // {n}")
        if d["has_ready"]:
            ports.append(f"    input  logic        {n}_ready,")
        ports.append(f"    output logic        {n}_valid,")
        if ab > 0:
            ports.append(f"    output logic [{ab-1}:0] {n}_addr,")
        ports.append(f"    input  logic [{dw-1}:0] {n}_rdata,")

    for d in dmem_devs:
        n, ab, ddw, ws = d["name"], d["addr_bits"], d["data_width"], d["wstrb_bits"]
        ports.append(f"\n    // {n}")
        if d["has_ready"]:
            ports.append(f"    input  logic        {n}_ready,")
        ports.append(f"    output logic        {n}_valid,")
        if ab > 0:
            ports.append(f"    output logic [{ab-1}:0] {n}_addr,")
        ports.append(f"    input  logic [{ddw-1}:0] {n}_rdata,")
        ports.append(f"    output logic [{ddw-1}:0] {n}_wdata,")
        if ws > 0:
            ports.append(f"    output logic [{ws-1}:0] {n}_wstrobe,")
        else:
            ports.append(f"    output logic        {n}_wren,")

    # Strip trailing comma on last port
    ports[-1] = ports[-1].rstrip(",")

    # Unused bits
    unused_bits = ["1'b0", "imem_addr[1:0]", "dmem_addr[1:0]", "1'b0"]

    # imem mux
    imem_lines = [
        "    always_comb begin : imem_memory_map",
        "        imem_ready = imem_valid;",
        "        imem_rdata = 32'h0000_0013; // NOP",
    ]
    for d in imem_devs:
        n = d["name"]
        imem_lines.append(f"        {n}_valid = 1'b0;")
        if d["addr_bits"] > 0:
            imem_lines.append(f"        {n}_addr  = '0;")

    for i, d in enumerate(imem_devs):
        n, base, end = d["name"], d["base"], d["base"] + d["size"] - 1
        kw = "if" if i == 0 else "else if"
        cond = (
            f"imem_addr <= {fmt_hex(end)}"
            if base == 0
            else f"(imem_addr >= {fmt_hex(base)}) && (imem_addr <= {fmt_hex(end)})"
        )
        rdy = f"{n}_ready" if d["has_ready"] else "imem_valid"
        imem_lines += [
            f"        {kw} ({cond}) begin",
            f"            imem_ready = {rdy};",
            f"            imem_rdata = {n}_rdata;",
            f"            {n}_valid  = imem_valid;",
        ]
        if d["addr_bits"] > 0:
            imem_lines.append(f"            {n}_addr   = imem_addr[{d['addr_bits']+1}:2];")
        imem_lines.append("        end")
    imem_lines.append("    end")

    # dmem mux
    dmem_lines = [
        "    always_comb begin : dmem_memory_map",
        "        // Defaults",
        "        dmem_ready   = dmem_valid;",
        "        dmem_rdata   = '0;",
    ]
    for d in dmem_devs:
        n = d["name"]
        dmem_lines.append(f"        {n}_valid   = 1'b0;")
        if d["addr_bits"] > 0:
            dmem_lines.append(f"        {n}_addr    = '0;")
        dmem_lines.append(f"        {n}_wdata   = '0;")
        if d["wstrb_bits"] > 0:
            dmem_lines.append(f"        {n}_wstrobe = '0;")
        else:
            dmem_lines.append(f"        {n}_wren    = 1'b0;")

    for i, d in enumerate(dmem_devs):
        n, base, size = d["name"], d["base"], d["size"]
        end = base + size - 1
        ddw, ws = d["data_width"], d["wstrb_bits"]
        kw = "if" if i == 0 else "else if"
        if size == 4:
            cond = f"dmem_addr == {fmt_hex(base)}"
        elif base == 0:
            cond = f"dmem_addr <= {fmt_hex(end)}"
        else:
            cond = f"(dmem_addr >= {fmt_hex(base)}) && (dmem_addr <= {fmt_hex(end)})"

        rdy = f"{n}_ready" if d["has_ready"] else "dmem_valid"
        rdata = f"{n}_rdata" if ddw == dw else f"{{{dw - ddw}'b0, {n}_rdata}}"
        wdata = "dmem_wdata" if ddw == dw else f"dmem_wdata[{ddw-1}:0]"

        dmem_lines += [
            f"        {kw} ({cond}) begin",
            f"            dmem_ready    = {rdy};",
            f"            dmem_rdata    = {rdata};",
            f"            {n}_valid    = dmem_valid;",
        ]
        if d["addr_bits"] > 0:
            dmem_lines.append(f"            {n}_addr     = dmem_addr[{d['addr_bits']+1}:2];")
        dmem_lines.append(f"            {n}_wdata    = {wdata};")
        if ws > 0:
            wstrb = "dmem_wstrobe" if ws == sw else f"dmem_wstrobe[{ws-1}:0]"
            dmem_lines.append(f"            {n}_wstrobe  = {wstrb};")
        else:
            dmem_lines.append(f"            {n}_wren     = dmem_valid && (|dmem_wstrobe);")
        dmem_lines.append("        end")
    dmem_lines.append("    end")

    sv = "\n".join([
        f"// Auto-generated from {toml_path} — do not edit by hand",
        f"module {mod} (",
        *ports,
        ");",
        "",
        "    logic _unused;",
        f"    assign _unused = &{{{', '.join(unused_bits)}}};",
        "",
        *imem_lines,
        "",
        *dmem_lines,
        "",
        "endmodule",
        "",
    ])
    Path(out_sv).write_text(sv)
    print(f"Wrote {out_sv}")

def validate_regions(bus_name: str, devs: list[dict], addr_width: int) -> None:
    max_addr = (1 << addr_width) - 1
    seen_names = set()
    ranges = []

    for d in devs:
        name = d["name"]
        base = d["base"]
        size = d["size"]
        end = base + size - 1

        if name in seen_names:
            raise ValueError(f"[{bus_name}] Duplicate device name: '{name}'")
        seen_names.add(name)

        if size <= 0:
            raise ValueError(f"[{bus_name}] '{name}' has invalid size: {size}")
        if base < 0 or end > max_addr:
            raise ValueError(
                f"[{bus_name}] '{name}' (0x{base:08X}..0x{end:08X}) exceeds {addr_width}-bit address space"
            )

        ranges.append((base, end, name))

    ranges.sort(key=lambda r: r[0])
    for (b1, e1, n1), (b2, e2, n2) in zip(ranges, ranges[1:]):
        if b2 <= e1:
            raise ValueError(
                f"[{bus_name}] Address collision between "
                f"'{n1}' (0x{b1:08X}..0x{e1:08X}) and "
                f"'{n2}' (0x{b2:08X}..0x{e2:08X})"
            )

if __name__ == "__main__":
    generate("mmap.toml", "../../src/memory/bus_decoder.sv")