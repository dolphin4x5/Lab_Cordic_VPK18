"""Generate the SystemVerilog register block and its PeakRDL HTML reference."""

import re
from pathlib import Path
from tempfile import TemporaryDirectory

from peakrdl_html import HTMLExporter
from peakrdl_regblock import RegblockExporter
from peakrdl_regblock.cpuif.avalon import Avalon_Cpuif
from peakrdl_regblock.udps import ALL_UDPS
from systemrdl import RDLCompiler
from systemrdl.node import RegNode


REGSPACE_DIR = Path(__file__).resolve().parent
CODE_DIR = REGSPACE_DIR.parent / "code"

def adapt_port_names(source):
    names = {
        "clk": "i_clk", "arst": "i_rst", "avalon": "avalon_if",
        "hwif_in": "i_hwif", "hwif_out": "o_hwif",
    }
    source = re.sub(r"\b(clk|arst|avalon|hwif_in|hwif_out)\b",
                    lambda match: names[match.group()], source)
    return re.sub(r"\b(?:wire|reg)\b", "logic", source).replace("automatic logic", "logic")


def add_sync_reset(source):
    # The hardware rst stays asynchronous. Reuse its defaults at the next
    # clock edge for the software command, including clearing the command bit.
    rst_port = "        input logic i_rst,\n"
    if source.count(rst_port) != 1:
        raise ValueError("Unexpected PeakRDL rst port")
    source = source.replace(rst_port, rst_port + "        input logic i_srst,\n")
    expected = source.count("        if(i_rst) begin\n")
    source, count = re.subn(
        r"(?m)^(        if\(i_rst\) begin\n)"
        r"(            field_storage\.[^\n]+\n)(        end else begin)$",
        r"\1\2        end else if(i_srst) begin\n\2\3",
        source,
    )
    if count == 0 or count != expected:
        raise ValueError("Unexpected PeakRDL field rst logic")
    return source


def name_field_blocks(source):
    # Quartus II 11.0 RTL Viewer can fail during primitive bus grouping
    # when field logic uses anonymous blocks with repeated local names.
    field_block = re.compile(r"(?m)^(    // Field: (\w+(?:\.\w+)+)\n    always_comb begin)$")

    def add_label(match):
        return f"{match[1]} : calc_{match[2].replace('.', '_')}"

    expected = source.count("    // Field: ")
    source, count = field_block.subn(add_label, source)
    if count == 0 or count != expected:
        raise ValueError("Unexpected PeakRDL field blocks")
    return source


def add_access_errors(source, registers):
    def decode_signal(reg):
        return "decoded_reg_strb." + reg.get_path().split(".", 1)[1]

    writable = " ||\n                               ".join(
        decode_signal(reg) for reg in registers
        if any(field.is_sw_writable for field in reg.fields())
    )
    readable = " ||\n                               ".join(
        decode_signal(reg) for reg in registers
        if any(field.is_sw_readable for field in reg.fields())
    )
    checks = {
        "assign cpuif_wr_err = '0;":
            f"assign cpuif_wr_err = cpuif_wr_ack && !({writable});",
        "readback_err = '0;":
            f"readback_err = readback_done && !({readable});",
    }
    for old, new in checks.items():
        if source.count(old) != 1:
            raise ValueError(f"Unexpected PeakRDL response logic: {old}")
        source = source.replace(old, new)
    return source.replace("// Writes are always granted with no error response",
                          "// Reject unmapped and read-only writes")


def main():
    compiler = RDLCompiler()
    for udp in ALL_UDPS:
        compiler.register_udp(udp)
    for rdl_file in ("cordic_regfile.rdl", "cordic_addrmap.rdl"):
        compiler.compile_file(str(REGSPACE_DIR / rdl_file))
    design = compiler.elaborate()
    with TemporaryDirectory() as output:
        RegblockExporter().export(
            design, output, cpuif_cls=Avalon_Cpuif, package_name="reg_pkg",
            address_width=18, default_reset_async=True,
        )
        source = (Path(output) / "cordic_regs.sv").read_text(encoding="utf-8")
        package = (Path(output) / "reg_pkg.sv").read_text(encoding="utf-8")
    source = adapt_port_names(source)
    source = add_sync_reset(source)
    source = name_field_blocks(source)
    registers = [node for node in design.top.descendants() if isinstance(node, RegNode)]
    source = add_access_errors(source, registers)
    header = "\x60timescale 1ns / 1ps\n"
    HTMLExporter().export(design, str(REGSPACE_DIR / "html"))
    (CODE_DIR / "cordic_regs.sv").write_text(header + source, encoding="utf-8")
    (CODE_DIR / "reg_pkg.sv").write_text(header + package, encoding="utf-8")


if __name__ == "__main__":
    main()
