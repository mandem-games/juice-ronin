"""One Play session in the open Studio window: menu -> shop -> hunt, captures to build/s_*.png."""
import json, subprocess, sys, os
D = 'local g=game.Players.LocalPlayer.PlayerGui:WaitForChild("JuiceRonin", 5):WaitForChild("Debug", 5); local H=game:GetService("HttpService")'
def lua(code): return ["execute_luau", {"datamodel_type": "Client", "code": D + "\n" + code}]
steps = [
 ["start_stop_play", {"is_start": True}], ["sleep", 6],
 lua('g:Invoke("data","money",3000); g:Invoke("data","runs",1); g:Invoke("data","stock",{apple=150,cherry=60}); g:Invoke("tree","dmg",3); g:Invoke("tree","star",1); g:Invoke("tree","shuriken",1); g:Invoke("tree","cherry",2); g:Invoke("tree","silver",2); g:Invoke("go","Shop",{}); return "shop"'),
 ["sleep", 3],
 ["user_mouse_input", {"datamodel_type": "Client", "actions": [{"action": "moveTo", "x": 1163, "y": 430}, {"action": "wait", "wait_time_ms": 300}, {"action": "mouseButtonClick", "mouse_button": "left"}]}],
 ["sleep", 2],
 lua('return H:JSONEncode(g:Invoke("frame"))'),
 ["user_mouse_input", {"datamodel_type": "Client", "actions": [{"action": "moveTo", "x": 500, "y": 250}, {"action": "wait", "wait_time_ms": 900}, {"action": "moveTo", "x": 700, "y": 400}, {"action": "wait", "wait_time_ms": 900}, {"action": "moveTo", "x": 900, "y": 300}, {"action": "wait", "wait_time_ms": 900}, {"action": "moveTo", "x": 1100, "y": 450}, {"action": "wait", "wait_time_ms": 900}, {"action": "moveTo", "x": 800, "y": 500}, {"action": "wait", "wait_time_ms": 900}, {"action": "moveTo", "x": 600, "y": 350}, {"action": "wait", "wait_time_ms": 900}, {"action": "moveTo", "x": 1000, "y": 200}, {"action": "wait", "wait_time_ms": 900}, {"action": "moveTo", "x": 1150, "y": 300}, {"action": "wait", "wait_time_ms": 900}]}],
 ["screen_capture", {"capture_id": "hunt"}, "build/s_hunt.png"],
 ["sleep", 6],
 ["screen_capture", {"capture_id": "results"}, "build/s_results.png"],
 lua('return H:JSONEncode(g:Invoke("frame"))'),
 ["get_console_output", {}],
 ["start_stop_play", {"is_start": False}],
]
subprocess.run([sys.executable, "tools/studio_sync.py", json.dumps(steps)], check=True)
