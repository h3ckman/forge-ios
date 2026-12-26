// SPDX-License-Identifier: MPL-2.0
import PrinterKit

/// Made-up sessions full of what a recording must never hold (`SessionRecorderTests.secrets`):
/// in the fields the connectors read, beside them, and in fields no version has yet.
extension SessionRecorderTests {
    static let personalOctoPrint: JSONValue = [
        "connector": "octoprint",
        "socket": ["on": [[
            "when": ["auth": "alexander:SECRETSESSION"],
            "push": [
                ["connected": [
                    "version": "2.0.3+alex-pi", "display_version": "2.0.3 (alex-pi)", "apikey": "SECRETKEY",
                    "plugin_hash": "SECRETHASH", "config_hash": "SECRETHASH", "unknown_field": "Alex",
                ]],
                ["unknown_field": ["host": "alex-pi"]],
                ["plugin": ["plugin": "garage", "data": ["token": "SECRETTOKEN"]]],
                ["event": ["type": "ClientAuthed", "payload": ["username": "alexander", "remoteAddress": "192.168.7.42"]]],
                ["event": ["type": "Connected", "payload": ["port": "/dev/ttyUSB0", "baudrate": 115200]]],
                ["event": ["type": "FirmwareData", "payload": ["name": "Marlin 2.1.2 (alex-pi)", "data": ["UUID": "SECRETHASH", "MACHINE_TYPE": "Alex"]]]],
                ["event": ["type": "FileAdded", "payload": ["storage": "local", "path": "alex's rings/ring-holder.gcode", "name": "ring-holder.gcode"]]],
                ["current": [
                    "state": ["text": "Printing", "error": "Could not open /dev/ttyUSB0", "flags": ["operational": true, "printing": true, "unknown_field": true]],
                    "job": [
                        "file": ["name": "ring-holder.gcode", "path": "alex's rings/ring-holder.gcode", "display": "Ring-Holder.gcode", "origin": "local", "size": 1000, "date": 1733700000],
                        "user": "alexander", "estimatedPrintTime": 60,
                    ],
                    "progress": ["completion": 50, "printTime": 30, "printTimeLeft": 30, "printTimeLeftOrigin": "estimate"],
                    "temps": [["time": 1733800000, "tool0": ["actual": 210.4, "target": 210], "bed": ["actual": 60, "target": 60], "garage": ["actual": 12, "target": 0]]],
                    "logs": [
                        "Send: M117 Wi-Fi alex-pi 192.168.7.42", "Recv: echo:SD card ok wedding.gco", "Send: M23 wedding.gco",
                        "Send: N12 G1 X10.5 Y2 E0.1*33", "Recv: ok T:210.4 /210.0 B:60.0 /60.0 @:64 B@:12", "Connecting to port /dev/ttyUSB0",
                    ],
                    "messages": ["echo: alex-pi"],
                ]],
            ],
        ]]],
        "http": [
            ["method": "GET", "path": "/api/version", "body": ["api": "0.1", "server": "2.0.3+alex-pi", "text": "OctoPrint 2.0.3+alex-pi"]],
            ["method": "GET", "path": "/api/connection", "body": [
                "current": ["state": "Printing", "port": "/dev/ttyUSB0", "baudrate": 115200, "printerProfile": "alexs_ender"],
                "options": [
                    "ports": ["/dev/serial/by-id/usb-Klipper_SECRETHASH"], "portPreference": "/dev/ttyUSB0",
                    "printerProfiles": [["id": "_default", "name": "Alex's spare"], ["id": "alexs_ender", "name": "Alex's Ender in the garage"]],
                ],
            ]],
            ["method": "POST", "path": "/api/login", "body": [
                "name": "alexander", "session": "SECRETSESSION", "apikey": "SECRETKEY", "active": true, "groups": ["garage"],
                "_login_mechanism": "apikey", "_credentials_seen": "Alex",
            ]],
            ["method": "GET", "path": "/api/files/local?recursive=true", "body": [
                "files": [[
                    "name": "alex's rings", "path": "alex's rings", "display": "Alex's Rings", "type": "folder", "origin": "local",
                    "refs": ["resource": "http://alex-pi.tail1234.ts.net/api/files/local/alex's rings"],
                    "children": [
                        [
                            "name": "ring-holder.gcode", "path": "alex's rings/ring-holder.gcode", "display": "Ring-Holder.gcode",
                            "type": "machinecode", "origin": "local", "size": 1000, "date": 1733700000, "hash": "SECRETHASH", "user": "alexander",
                            "refs": ["download": "http://alex-pi.tail1234.ts.net/downloads/files/local/ring-holder.gcode"],
                            "prints": ["success": 1, "failure": 0, "last": ["date": 1733790000, "success": true, "printTime": 60, "printerProfile": "alexs_ender"]],
                        ],
                        ["name": "wedding.stl", "path": "alex's rings/wedding.stl", "type": "model", "origin": "local"],
                    ],
                ]],
                "free": 1, "total": 2,
            ]],
            ["method": "GET", "path": "/api/settings", "body": [
                "api": ["key": "SECRETKEY"], "folder": ["uploads": "/home/alexander/.octoprint/uploads"], "appearance": ["name": "Alex's printers"],
                "webcam": [
                    "webcamEnabled": true, "streamUrl": "http://192.168.7.42/cam-secret?action=stream", "snapshotUrl": "http://[fd00:7::42]:8080/cam-secret",
                    "ffmpegPath": "/usr/bin/ffmpeg", "flipV": true,
                    "webcams": [[
                        "name": "garage", "displayName": "Alex's garage", "provider": "garage", "flipH": true,
                        "compat": ["stream": "/cam-secret/?action=stream", "snapshot": "http://192.168.7.42/cam-secret", "streamRatio": "16:9"],
                        "extras": ["stream": "/cam-secret/?action=stream", "unknown_field": "SECRETTOKEN"],
                    ]],
                ],
            ]],
            ["method": "POST", "path": "/api/files/local", "status": 201, "headers": ["Location": "http://alex-pi.tail1234.ts.net/api/files/local/wedding.gcode"], "body": [
                "done": true, "effectivePrint": false, "effectiveSelect": false,
                "files": ["local": [
                    "name": "wedding.gcode", "path": "alex's rings/wedding.gcode", "origin": "local",
                    "refs": ["resource": "http://alex-pi.tail1234.ts.net/api/files/local/wedding.gcode"],
                ]],
            ]],
            ["method": "POST", "path": "/api/files/local/*", "status": 204],
            ["method": "POST", "path": "/api/job", "status": 409, "body": ["error": "Alex's Ender on /dev/ttyUSB0 is not printing"]],
        ],
    ]

    static let personalMoonraker: JSONValue = [
        "connector": "moonraker",
        "socket": [
            "rpc": [
                "server.connection.identify": ["result": ["connection_id": 1730367696, "token": "SECRETTOKEN"]],
                "server.info": ["result": [
                    "klippy_connected": true, "klippy_state": "ready", "components": ["file_manager", "webcam", "history", "garage"],
                    "warnings": ["Can't open /home/alexander/garage.conf"], "moonraker_version": "v0.9.3-120-gabcdef0-alex-pi", "api_version": [1, 5, 0],
                ]],
                "printer.info": ["result": [
                    "state": "ready", "state_message": "Printer alex-pi is ready", "hostname": "alex-pi", "klipper_path": "/home/alexander/klipper",
                    "log_file": "/home/alexander/klippy.log", "software_version": "v0.12.0-272-gabcdef0-dirty-20241210_101010-alex-pi", "cpu_info": "Alex",
                ]],
                "printer.objects.list": ["result": ["objects": [
                    "webhooks", "print_stats", "extruder", "heater_bed", "heater_generic alexs_chamber", "heater_generic garage", "fan", "heater_fan alexs_fan",
                    "exclude_object", "gcode_macro ALEXANDER", "gcode_macro _GARAGE", "mcu garage", "temperature_sensor garage",
                ]]],
                "printer.objects.subscribe": ["result": ["eventtime": 100.5, "status": [
                    "webhooks": ["state": "ready", "state_message": "Printer alex-pi is ready"],
                    "print_stats": ["filename": "alex's rings/wedding.gcode", "state": "printing", "message": "For Alex", "print_duration": 10, "info": ["total_layer": 5, "current_layer": 1]],
                    "virtual_sdcard": ["file_path": "/home/alexander/printer_data/gcodes/wedding.gcode", "progress": 0.1, "is_active": true],
                    "display_status": ["progress": 0.1, "message": "Wi-Fi alex-pi 192.168.7.42"],
                    "toolhead": ["position": [1, 2, 3, 4], "homed_axes": "xyz", "axis_minimum": [0, 0, 0, 0], "axis_maximum": [235, 235, 250, 0], "unknown_field": "Alex"],
                    "extruder": ["temperature": 209.5, "target": 210, "power": 0.5],
                    "heater_bed": ["temperature": 60, "target": 60],
                    "heater_generic alexs_chamber": ["temperature": 30, "target": 0],
                    "heater_generic garage": ["temperature": 12, "target": 0],
                    "fan": ["speed": 1], "heater_fan alexs_fan": ["speed": 0.5],
                    "exclude_object": ["objects": [["name": "WEDDING_1", "center": [1, 2], "polygon": [[1, 2]]]], "excluded_objects": [], "current_object": "WEDDING_1"],
                    "unknown_field": ["user": "alexander"],
                ]]],
                "server.files.list": ["result": [["path": "alex's rings/wedding.gcode", "modified": 1733700000, "size": 1000, "permissions": "rw"]]],
                "server.webcams.list": ["result": ["webcams": [[
                    "name": "garage", "location": "Alex's garage", "stream_url": "http://192.168.7.42/cam-secret", "snapshot_url": "/cam-secret/?action=snapshot",
                    "enabled": true, "service": "garage", "rotation": 0, "uid": "SECRETHASH",
                ]]]],
                "server.history.list": ["result": ["count": 1, "jobs": [[
                    "job_id": "SECRETHASH", "filename": "alex's rings/wedding.gcode", "status": "completed", "start_time": 1733700000, "end_time": 1733703600,
                    "print_duration": 3500, "metadata": ["thumbnails": [["relative_path": "wedding.png"]]], "user": "alexander",
                ]]]],
            ],
            "on": [[
                "when": ["method": "printer.objects.subscribe"],
                "push": [
                    ["jsonrpc": "2.0", "method": "notify_status_update", "params": [["extruder": ["temperature": 210.4], "heater_generic garage": ["temperature": 12.5], "mcu garage": ["mcu_version": "alex-pi"]], 101.5]],
                    ["jsonrpc": "2.0", "method": "notify_gcode_response", "params": ["// Hello Alex, Wi-Fi is up"]],
                    ["jsonrpc": "2.0", "method": "notify_filelist_changed", "params": [["action": "create_file", "item": ["path": "wedding.gcode", "root": "gcodes", "modified": 1, "size": 2]]]],
                    ["jsonrpc": "2.0", "method": "notify_proc_stat_update", "params": [["network": ["wlan0": ["ip": "192.168.7.42"]]]]],
                ],
            ]],
        ],
        "http": [],
    ]
}
