"""Generate the Lab3 register module with PeakRDL-regblock 1.1.1."""

import re
from pathlib import Path
from tempfile import TemporaryDirectory

from peakrdl_regblock import RegblockExporter
from peakrdl_regblock.cpuif.passthrough import PassthroughCpuif
from peakrdl_regblock.udps import ALL_UDPS
from systemrdl import RDLCompiler


REGSPACE_DIR = Path(__file__).resolve().parent
CODE_DIR = REGSPACE_DIR.parent / "code"
STRUCT_TOKEN = re.compile(r"\[\d+:\d+\]|\w+|[{};]")
STRUCT_START = re.compile(r"^    typedef struct \{", re.MULTILINE)


def flatten_members(tokens, types):
    """Return each struct leaf as a path and packed logic width."""
    members = []
    for kind in tokens:
        if kind == "}":
            return members
        width = next(tokens)
        if kind == "struct":
            assert width == "{"
            nested = flatten_members(tokens, types)
            name = next(tokens)
        elif kind == "logic":
            name = next(tokens) if width.startswith("[") else width
            nested = [("", width if width.startswith("[") else "")]
        else:
            name = width
            nested = types[kind]
        assert next(tokens) == ";"
        members.extend(
            (f"{name}__{path}" if path else name, bits)
            for path, bits in nested
        )
    raise ValueError("Unterminated generated struct")


def extract_structs(source):
    types = {}
    while match := STRUCT_START.search(source):
        body = source[match.end():]
        tokens = (token.group() for token in STRUCT_TOKEN.finditer(body))
        members = flatten_members(tokens, types)
        name = next(tokens)
        terminator = re.search(rf"\}} {name};\n", body)
        if terminator is None:
            raise ValueError(f"Missing terminator for {name}")
        source = source[:match.start()] + body[terminator.end():]
        types[name] = members
    return source, types


def flatten_for_quartus(source, package):
    # Quartus II 9.1 cannot elaborate the generated unpacked structures.
    # Flatten the ports and internal structure leaves without changing the RTL.
    source, types = extract_structs(source)
    _, port_types = extract_structs(package)

    def replace_port(match):
        direction, type_name, base = match.groups()
        prefix = "i" if direction == "input" else "o"
        return ",\n".join(
            f"        {direction} logic {width + ' ' if width else ''}"
            f"{prefix}_{path}"
            for path, width in port_types[type_name]
        )

    source = re.sub(
        r"^        (input|output) \w+::(\w+) (hwif_in|hwif_out)",
        replace_port, source, flags=re.MULTILINE,
    )

    def replace_variable(match):
        type_name, base = match.groups()
        return "\n".join(
            f"    logic {width + ' ' if width else ''}{base}__{path};"
            for path, width in types[type_name]
        )

    source = re.sub(
        rf"^    ({'|'.join(types)}) (\w+);",
        replace_variable, source, flags=re.MULTILINE,
    )

    def replace_path(match):
        base, path = match.groups()
        path = path.replace(".", "__")
        if base == "hwif_in":
            return f"i_{path}"
        if base == "hwif_out":
            return f"o_{path}"
        return f"{base}__{path}"

    source = re.sub(
        r"\b(hwif_in|hwif_out|decoded_reg_strb|field_storage|field_combo)"
        r"\.([\w.]+)",
        replace_path, source,
    )
    for direction, prefix in (("input", "i"), ("output", "o")):
        names = re.findall(rf"\b{direction} wire (?:\[\d+:\d+\] )?(\w+)", source)
        for name in names:
            renamed = "i_srst" if name == "rst" else f"{prefix}_{name.removeprefix('s_')}"
            source = re.sub(rf"\b{name}\b", renamed, source)
    return source.replace(" wire ", " logic ").replace("automatic logic", "logic")


def add_access_errors(source, registers):
    writable = " ||\n                               ".join(
        f"decoded_reg_strb__{reg.inst_name}" for reg in registers
        if any(field.is_sw_writable for field in reg.fields())
    )
    readable = " ||\n                               ".join(
        f"decoded_reg_strb__{reg.inst_name}" for reg in registers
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
    compiler.compile_file(str(REGSPACE_DIR / "cordic_regs.rdl"))
    design = compiler.elaborate()
    with TemporaryDirectory() as output:
        RegblockExporter().export(design, output, cpuif_cls=PassthroughCpuif)
        source = (Path(output) / "cordic_regs.sv").read_text(encoding="utf-8")
        package = (Path(output) / "cordic_regs_pkg.sv").read_text(encoding="utf-8")
    source = flatten_for_quartus(source, package)
    source = add_access_errors(source, list(design.top.registers()))
    header = "// Adapted for Quartus II 9.1 by generate.py.\n\x60timescale 1ns / 1ps\n"
    (CODE_DIR / "cordic_regs.sv").write_text(header + source, encoding="utf-8")


if __name__ == "__main__":
    main()
