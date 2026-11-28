#!/usr/bin/env python3
"""
Собирает файл места Roblox (.rbxlx) из папки src/ — без Rojo и без Studio.
Результат: build/BureauImpossibleWorlds.rbxlx — его можно открыть в Roblox Studio
двойным щелчком (или File → Open from File).

Раскладка (такая же, как в default.project.json для Rojo):
  src/shared  → ReplicatedStorage.Shared
  src/server  → ServerScriptService.Server
  src/client  → StarterPlayer.StarterPlayerScripts.Client
Суффиксы: *.server.luau = Script, *.client.luau = LocalScript, *.luau = ModuleScript.
"""
import os
import sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
OUT = os.path.join(ROOT, "build", "BureauImpossibleWorlds.rbxlx")

_ref = 0


def ref():
    global _ref
    _ref += 1
    return "RBX%08X" % _ref


def cdata(text):
    # "]]>" нельзя внутри CDATA — разбиваем на два блока
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def item(cls, name, props="", children=""):
    return (
        f'<Item class="{cls}" referent="{ref()}"><Properties>'
        f'<string name="Name">{escape(name)}</string>{props}</Properties>{children}</Item>'
    )


def script_item(path, filename):
    with open(path, encoding="utf-8") as f:
        source = f.read()
    if filename.endswith(".server.luau"):
        cls, name = "Script", filename[: -len(".server.luau")]
    elif filename.endswith(".client.luau"):
        cls, name = "LocalScript", filename[: -len(".client.luau")]
    else:
        cls, name = "ModuleScript", filename[: -len(".luau")]
    props = f'<ProtectedString name="Source">{cdata(source)}</ProtectedString>'
    return item(cls, name, props), name


def folder(path, name):
    children = []
    count = 0
    for entry in sorted(os.listdir(path)):
        full = os.path.join(path, entry)
        if os.path.isdir(full):
            xml, n = folder(full, entry)
            children.append(xml)
            count += n
        elif entry.endswith(".luau"):
            xml, _ = script_item(full, entry)
            children.append(xml)
            count += 1
    return item("Folder", name, "", "".join(children)), count


def main():
    shared, n1 = folder(os.path.join(SRC, "shared"), "Shared")
    server, n2 = folder(os.path.join(SRC, "server"), "Server")
    client, n3 = folder(os.path.join(SRC, "client"), "Client")
    workspace = item(
        "Workspace",
        "Workspace",
        # Streaming выключен ради надёжности: весь мир виден клиенту сразу.
        '<bool name="StreamingEnabled">false</bool>'
        '<bool name="FilteringEnabled">true</bool>',
        "",

    )
    lighting = item("Lighting", "Lighting",
                    '<token name="Technology">4</token>'  # Future
                    '<float name="ClockTime">14</float>'
                    '<float name="Brightness">2</float>')
    rs = item("ReplicatedStorage", "ReplicatedStorage", "", shared)
    sss = item("ServerScriptService", "ServerScriptService", "", server)
    sps = item("StarterPlayerScripts", "StarterPlayerScripts", "", client)
    sp = item("StarterPlayer", "StarterPlayer",
              '<float name="CameraMaxZoomDistance">60</float>', sps)
    body = "".join([workspace, lighting, rs, sss, sp])
    xml = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
        '<External>null</External><External>nil</External>'
        f"{body}</roblox>"
    )
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        f.write(xml)
    print(f"Готово: {OUT}")
    print(f"Скриптов: общих {n1}, серверных {n2}, клиентских {n3}")


if __name__ == "__main__":
    sys.exit(main())
