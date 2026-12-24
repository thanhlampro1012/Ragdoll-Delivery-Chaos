#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Dong bo 1 lenh: rebuild .rbxlx, .rbxmx, sourcemap.json va chay verify_project.py + selene."""

import os
import shutil
import subprocess
import sys
import uuid

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def find_tool(name: str) -> str | None:
    found = shutil.which(name)
    if found:
        return found
    home = os.path.expanduser("~")
    ext = ".exe" if os.name == "nt" else ""
    for sub in (".rokit/bin", ".aftman/bin", ".foreman/bin", ".cargo/bin"):
        cand = os.path.join(home, sub, name + ext)
        if os.path.isfile(cand):
            return cand
    return None


def cdata(text: str) -> str:
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def classify_luau(filename: str) -> tuple[str, str]:
    if filename.endswith(".server.luau"):
        return "Script", filename[:-12]
    if filename.endswith(".client.luau"):
        return "LocalScript", filename[:-12]
    return "ModuleScript", filename[:-5]


def rebuild_rbxmx() -> None:
    ref_counter = [0]

    def next_ref() -> str:
        ref_counter[0] += 1
        return f"RBX{ref_counter[0]:05d}"

    lines = [
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
        "\t<External>null</External>",
        "\t<External>nil</External>",
        f'\t<Item class="Folder" referent="{next_ref()}">',
        '\t\t<Properties><string name="Name">RagdollDeliveryChaos_Package</string></Properties>',
    ]

    guide = (
        "-- CACH BUNG GOI MODEL (.rbxmx) VAO PLACE CO SAN (Update 1.2):\n"
        "local pkg = workspace:FindFirstChild('RagdollDeliveryChaos_Package')\n"
        "if pkg then\n"
        "\tpkg.Shared.Parent = game:GetService('ReplicatedStorage')\n"
        "\tpkg.Server.Parent = game:GetService('ServerScriptService')\n"
        "\tpkg.Client.Parent = game:GetService('StarterPlayer'):WaitForChild('StarterPlayerScripts')\n"
        "\tpkg:Destroy()\n"
        "\tprint('[RagdollDeliveryChaos Update 1.2] Cai dat thanh cong! Bam Play (F5) de choi ngay!')\n"
        "end\n"
    )
    guide_guid = "{" + str(uuid.uuid5(uuid.NAMESPACE_DNS, "rdc.guide")).upper() + "}"
    lines += [
        f'\t\t<Item class="Script" referent="{next_ref()}">',
        "\t\t\t<Properties>",
        '\t\t\t\t<string name="Name">HUONG_DAN_BUNG_GOI</string>',
        f'\t\t\t\t<string name="ScriptGuid">{guide_guid}</string>',
        '\t\t\t\t<bool name="Disabled">true</bool>',
        f'\t\t\t\t<ProtectedString name="Source">{cdata(guide)}</ProtectedString>',
        "\t\t\t</Properties>",
        "\t\t</Item>",
    ]

    for folder_name, sub in (("Shared", "shared"), ("Server", "server"), ("Client", "client")):
        lines.append(
            f'\t\t<Item class="Folder" referent="{next_ref()}">'
            f'<Properties><string name="Name">{folder_name}</string></Properties>'
        )
        src_dir = os.path.join(ROOT, "src", sub)
        for fn in sorted(os.listdir(src_dir)):
            if not fn.endswith(".luau"):
                continue
            cls, inst_name = classify_luau(fn)
            source = open(os.path.join(src_dir, fn), "r", encoding="utf-8").read()
            guid = "{" + str(uuid.uuid5(uuid.NAMESPACE_DNS, f"rdc.{sub}.{fn}")).upper() + "}"
            lines += [
                f'\t\t\t<Item class="{cls}" referent="{next_ref()}">',
                "\t\t\t\t<Properties>",
                f'\t\t\t\t\t<string name="Name">{inst_name}</string>',
                f'\t\t\t\t\t<string name="ScriptGuid">{guid}</string>',
                f'\t\t\t\t\t<ProtectedString name="Source">{cdata(source)}</ProtectedString>',
                "\t\t\t\t</Properties>",
                "\t\t\t</Item>",
            ]
        lines.append("\t\t</Item>")

    lines += ["\t</Item>", "</roblox>"]
    out_path = os.path.join(ROOT, "Ragdoll_Delivery_Chaos_Package.rbxmx")
    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("[BUILD] Rebuilt Ragdoll_Delivery_Chaos_Package.rbxmx OK")


def run_step(cmd: list[str], label: str) -> int:
    print(f"[STEP] {label}: {' '.join(cmd)}")
    proc = subprocess.run(cmd, cwd=ROOT)
    return proc.returncode


def main() -> int:
    rojo = find_tool("rojo")
    if not rojo:
        print("[ERROR] Khong tim thay CLI 'rojo' trong PATH hoac ~/.rokit/bin", file=sys.stderr)
        return 1

    if run_step([rojo, "build", "default.project.json", "--output", "Ragdoll_Delivery_Chaos_MVP.rbxlx"], "Rojo Build .rbxlx") != 0:
        return 1
    if run_step([rojo, "sourcemap", "default.project.json", "--output", "sourcemap.json"], "Rojo Sourcemap") != 0:
        return 1

    rebuild_rbxmx()

    if run_step([sys.executable, "-X", "utf8", os.path.join("tools", "verify_project.py")], "Verify Project") != 0:
        return 1

    if run_step([sys.executable, "-X", "utf8", os.path.join("tools", "test_invariants.py")], "Invariant Tests") != 0:
        return 1

    selene = find_tool("selene")
    if selene:
        if run_step([selene, "src"], "Selene Lint") != 0:
            return 1
    else:
        print("[WARN] Khong tim thay CLI 'selene'; bo qua buoc lint.")

    print("[BUILD PACKAGES PASSED] Tat ca goi Studio, sourcemap va kiem dinh deu dong bo 100%!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
